defmodule USBDeviceModel do
  @moduledoc false
  # A device's endpoint 0 as the transaction engine sees it, for the tests of EHLS.USBHost.Ctrl: it answers one
  # transaction {kind, addr, data1, len, off, split} with {pid, flags, rx_len, data}, and keeps its state.
  #
  # Options (faults): :desc the IN data stage's bytes (as many as wLength asks, up to its size); :mps0; :naks the
  # NAKs before each IN or OUT data packet; :lose_ack a list of IN data packets (0, 1, ...) whose ACK from the host
  # is lost (the device sends the packet again); :repeat_forever every IN data packet sent again (the host's ACK
  # always lost); :stall_in the IN data packet answered STALL (always); :errors the transactions (counted from 0,
  # any kind) answered with a timeout; :nak_forever; :nyet_out OUT data packets answered NYET; :status_data the
  # bytes of the status IN of an OUT (a DATA1 with data, not a ZLP); :hub {hub, port}: behind that hub's TT (a
  # start-split taken, :nyets complete-splits NYET, then the answer), :tt_err complete-splits answered ERR
  # (counted from 0).

  @ack 0xD2
  @nak 0x5A
  @stall 0x1E
  @nyet 0x96
  @data0 0xC3
  @data1 0x4B
  @err 0x3C

  def new(opts) do
    %{
      opts: Map.new(opts),
      n: 0,
      setup: nil,
      in_pos: 0,
      in_pkt: 0,
      toggle: 1,
      naks_left: Keyword.get(opts, :naks, 0),
      out: <<>>,
      out_pkt: 0,
      pending: nil,
      nyets_left: 0,
      cs: 0,
      log: []
    }
  end

  # tx: the host's TX buffer (a binary of 512); returns {answer, rx_bytes, dev}
  def answer(dev, {kind, _addr, data1, len, off, split} = x, tx) do
    dev = %{dev | log: [x | dev.log]}
    hub = dev.opts[:hub]

    cond do
      hub != nil and split == 0 ->
        raise "a transaction to a device behind a hub without split: #{inspect(x)}"

      hub == nil and split != 0 ->
        raise "a split transaction to a high-speed device: #{inspect(x)}"

      hub != nil ->
        {h, p} = hub
        sc = Bitwise.band(Bitwise.bsr(split, 1), 1)
        unless Bitwise.band(Bitwise.bsr(split, 4), 0x7F) == h and Bitwise.band(Bitwise.bsr(split, 11), 0x7F) == p,
          do: raise("split to the wrong hub or port: #{inspect(x)}")

        if sc == 0 do
          # the start-split: the TT keeps it (with its OUT data)
          data = slice(tx, off, len)
          {{@ack, 0, 0}, <<>>, %{dev | pending: {kind, data1, data}, nyets_left: dev.opts[:nyets] || 0}}
        else
          cs = dev.cs
          dev = %{dev | cs: cs + 1}

          cond do
            dev.pending == nil ->
              raise "a complete-split without a start-split"

            cs in (dev.opts[:tt_err] || []) ->
              {{@err, 0, 0}, <<>>, %{dev | pending: nil}}

            dev.nyets_left > 0 ->
              {{@nyet, 0, 0}, <<>>, %{dev | nyets_left: dev.nyets_left - 1}}

            true ->
              {pk, pd1, pdata} = dev.pending
              {ans, rx, dev} = device(%{dev | pending: nil}, pk, pd1, pdata)
              {ans, rx, dev}
          end
        end

      true ->
        device(dev, kind, data1, slice(tx, off, len))
    end
  end

  defp slice(tx, off, len) do
    for i <- 0..(len - 1)//1, into: <<>>, do: <<:binary.at(tx, rem(off + i, 512))>>
  end

  defp device(dev, kind, data1, data) do
    n = dev.n
    dev = %{dev | n: n + 1}

    cond do
      n in (dev.opts[:errors] || []) ->
        {{0, 0x01, 0}, <<>>, dev}

      kind == 0 ->
        <<rt, _req, _value::16, _index::16, wlength::little-16>> = data
        {{@ack, 0, 0}, <<>>,
         %{dev | setup: {rt, wlength}, in_pos: 0, in_pkt: 0, toggle: 1, out: <<>>, out_pkt: 0,
           naks_left: dev.opts[:naks] || 0}}

      kind == 2 ->
        {rt, wlength} = dev.setup

        if Bitwise.band(rt, 0x80) != 0 and dev.in_pos < wlength and not status_in?(dev) do
          data_in(dev)
        else
          # the status stage of an OUT: a ZLP DATA1 (or :status_data)
          sd = dev.opts[:status_data] || <<>>
          {{@data1, 0, byte_size(sd)}, sd, dev}
        end

      kind == 1 ->
        {rt, _wlength} = dev.setup

        if Bitwise.band(rt, 0x80) != 0 do
          # the status stage of an IN: a ZLP DATA1
          if byte_size(data) != 0 or data1 != 1, do: raise("the status stage of an IN not a ZLP DATA1")
          {{@ack, 0, 0}, <<>>, dev}
        else
          data_out(dev, data1, data)
        end

      kind == 3 ->
        {{@ack, 0, 0}, <<>>, dev}
    end
  end

  defp status_in?(_dev), do: false

  defp data_in(dev) do
    {_rt, wlength} = dev.setup
    desc = dev.opts[:desc] || <<>>
    mps = dev.opts[:mps0] || 64
    avail = min(wlength, byte_size(desc))

    cond do
      dev.opts[:nak_forever] ->
        {{@nak, 0, 0}, <<>>, dev}

      dev.naks_left > 0 ->
        {{@nak, 0, 0}, <<>>, %{dev | naks_left: dev.naks_left - 1}}

      dev.opts[:stall_in] == dev.in_pkt ->
        {{@stall, 0, 0}, <<>>, dev}

      true ->
        n = min(mps, avail - dev.in_pos)
        bytes = binary_part(desc, dev.in_pos, max(n, 0))
        pid = if dev.toggle == 1, do: @data1, else: @data0
        lost = dev.in_pkt in (dev.opts[:lose_ack] || [])

        dev =
          cond do
            # the host's ACK always lost: the same packet each time
            dev.opts[:repeat_forever] ->
              dev

            # the host's ACK lost: the same packet next time
            lost ->
              %{dev | opts: Map.update!(dev.opts, :lose_ack, &List.delete(&1, dev.in_pkt))}

            true ->
              %{dev | in_pos: dev.in_pos + max(n, 0), in_pkt: dev.in_pkt + 1, toggle: 1 - dev.toggle,
                naks_left: dev.opts[:naks] || 0}
          end

        {{pid, 0, byte_size(bytes)}, bytes, dev}
    end
  end

  defp data_out(dev, data1, data) do
    cond do
      dev.naks_left > 0 ->
        {{@nak, 0, 0}, <<>>, %{dev | naks_left: dev.naks_left - 1}}

      true ->
        if data1 != dev.toggle, do: raise("OUT data with the wrong toggle")
        pid = if dev.out_pkt in (dev.opts[:nyet_out] || []), do: @nyet, else: @ack

        {{pid, 0, 0}, <<>>,
         %{dev | out: dev.out <> data, out_pkt: dev.out_pkt + 1, toggle: 1 - dev.toggle,
           naks_left: dev.opts[:naks] || 0}}
    end
  end
end
