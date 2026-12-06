defmodule FakeUSB do
  @moduledoc false
  # The package's registers and buffers (EHLS.USBHost.HW's functions) on a model of the bus, for the tests of
  # EHLS.USBHost.Driver: a USB 2.0 hub at the root (or a device alone), devices on its ports. Each device's endpoint
  # 0 answers transactions as one does: SETUP, the data stage, the status (SET_ADDRESS takes effect after it). A
  # port reset makes its device answer at address 0. Time: sleep_ms moves it, and so does each read of sof_stat
  # (one microframe a read); SOF counts while running.
  #
  # FakeUSB.start(root) with root = {:hub, ports} (ports: %{1 => device, ...}) or a device; a device is
  # %{speed: :high | :full | :low, desc: <<18 bytes>>, cfg: <<the configuration descriptor>>}.
  import Bitwise

  @ack 0xD2
  @stall 0x1E
  @data0 0xC3
  @data1 0x4B

  def start(root) do
    {devices, hub} =
      case root do
        {:hub, ports} ->
          # ports 1..the highest given, the others empty
          n = ports |> Map.keys() |> Enum.max()
          hub = %{addr: 0, ports: Map.new(1..n, &{&1, %{dev: ports[&1], powered: false, reset: false, change: 0}})}
          {%{root: endpoint(hub_desc(), hub_cfg())}, hub}

        dev ->
          {%{root: endpoint(dev.desc, dev.cfg)}, nil}
      end

    state = %{
      regs: %{reg_stat: 0, xfer_stat: 0, reset_stat: 1, chirp_stat: 0, sof_stat: 0, bulk_ctrl: 0},
      phy: %{0x04 => 0x41, 0x0A => 0x06, 0x15 => 0x01},
      tx: :binary.copy(<<0>>, 512),
      rx: :binary.copy(<<0>>, 512),
      sof: false,
      sent: 0,
      ms: 0,
      reg_n: 0,
      xfer_n: 0,
      reset_n: 0,
      split: 0,
      off: 0,
      # endpoint 0 of each device: by name (root, {:port, p}), and the address it answers at
      eps: Map.new(devices, fn {k, ep} -> {k, ep} end),
      addrs: %{0 => :root},
      hub: hub,
      log: [],
      # switches a test sets (Agent.update): every transaction NAKed; the engine finishing `hang` more
      # transactions, then none
      nak: false,
      hang: nil,
      # the next `nyet` complete-splits answered NYET, 3 microframes passing with each
      nyet: 0,
      # the ULPI clock stopped: the microframe count stands at frozen_at
      frozen: false,
      frozen_at: 0,
      # a script of {outcome, microframes passing before the answer} for the answers (a start-split's aside):
      # :ok as the device answers, :nak, :err (a timeout), :nyet (a complete-split's, its time passing while the
      # CPU waits for the next microframe: at the second read of the time after; else as :ok); then as usual.
      # answers: {pid, flags, time, a start-split's} of each answer, newest first
      script: [],
      answers: [],
      # {reads, jump}: the jump passes at that many reads of the time from now (a CPU looking late)
      late: nil
    }

    {:ok, pid} = Agent.start_link(fn -> state end)
    Process.put(:fake_usb, pid)
    pid
  end

  def endpoint(desc, cfg),
    do: %{desc: desc, cfg: cfg, setup: nil, data: <<>>, pos: 0, toggle: 1, out: <<>>, new_addr: nil, config: 0,
          short: false}

  def hub_desc, do: <<18, 1, 0, 2, 9, 0, 1, 64, 0x40, 0x1A, 0x01, 0x01, 0, 1, 0, 0, 0, 1>>
  def hub_cfg, do: <<9, 2, 25, 0, 1, 1, 0, 0xE0, 50>> <> :binary.copy(<<0>>, 16)

  def log(pid), do: Agent.get(pid, &Enum.reverse(&1.log))

  # ---- EHLS.USBHost.HW's functions (the Agent of the process that started it, given to the driver) ----

  defmacro __using__(_) do
    quote do
      def read(reg), do: FakeUSB.read(pid(), reg)
      def write(reg, value), do: FakeUSB.write(pid(), reg, value)
      def tx_write(offset, data), do: FakeUSB.tx_write(pid(), offset, data)
      def rx_read(offset, count), do: FakeUSB.rx_read(pid(), offset, count)
      def sleep_ms(ms), do: FakeUSB.sleep_ms(pid(), ms)
      def now_ms, do: FakeUSB.now_ms(pid())
      defp pid, do: :persistent_term.get(__MODULE__)
    end
  end

  def read(pid, :sof_stat), do: Agent.get_and_update(pid, fn s -> s = s |> tick(1) |> late(); {s.sent <<< 16, s} end)

  # the microframe count on the ULPI clock: the fake's time, standing still while `frozen` (no ULPI clock)
  def read(pid, :uframe) do
    Agent.get_and_update(pid, fn s ->
      s = s |> tick(1) |> late()

      {(if s.frozen, do: s.frozen_at, else: s.ms) &&& 0xFFFFFFFF, s}
    end)
  end
  def read(pid, reg), do: Agent.get(pid, &Map.get(&1.regs, reg, 0))

  # a read of the time: a late look's jump passes at its turn
  defp late(%{late: {1, jump}} = s), do: %{tick(s, jump) | late: nil}
  defp late(%{late: {k, jump}} = s), do: %{s | late: {k - 1, jump}}
  defp late(s), do: s

  def write(pid, reg, value), do: Agent.update(pid, &do_write(&1, reg, value))

  def tx_write(pid, offset, data) do
    # as EHLS.USBHost.HW: whole words, the last padded with zeros
    0 = rem(offset, 4)
    pad = rem(4 - rem(byte_size(data), 4), 4)
    Agent.update(pid, fn s -> %{s | tx: put(s.tx, offset, <<data::binary, 0::size(pad * 8)>>)} end)
  end

  def rx_read(pid, offset, count) do
    0 = rem(offset, 4)
    Agent.get(pid, &binary_part(&1.rx, offset, count))
  end

  def sleep_ms(pid, ms), do: Agent.update(pid, &tick(&1, 8 * ms))
  def now_ms(pid), do: Agent.get_and_update(pid, fn s -> s = s |> tick(1) |> late(); {div(s.ms, 8), s} end)

  defp tick(s, uframes), do: %{s | ms: s.ms + uframes, sent: if(s.sof, do: (s.sent + uframes) &&& 0xFFFF, else: s.sent)}

  defp put(buf, off, data), do: binary_part(buf, 0, off) <> data <> binary_part(buf, off + byte_size(data), 512 - off - byte_size(data))

  defp do_write(s, :ctrl, 1), do: %{s | sof: false}
  defp do_write(s, :ctrl, 0), do: s
  defp do_write(s, :sof_ctrl, v), do: %{s | sof: v == 1}
  defp do_write(s, :chirp_ctrl, _), do: s
  defp do_write(s, :xfer_split, v), do: %{s | split: v}
  defp do_write(s, :xfer_off, v), do: %{s | off: v}
  defp do_write(s, :bulk_ctrl, v), do: put_in(s.regs.bulk_ctrl, v)

  defp do_write(s, :reg_cmd, v) do
    addr = v &&& 0x3F
    we = v >>> 8 &&& 1
    data = v >>> 16 &&& 0xFF
    n = s.reg_n + 1
    s = if we == 1, do: put_in(s.phy[addr], data), else: s
    rdata = Map.get(s.phy, addr, 0)
    %{s | reg_n: n, regs: %{s.regs | reg_stat: rdata ||| 0x100}}
  end

  defp do_write(s, :reset_cmd, _v) do
    # the circuit's bus reset: a chirp when a device is there, then HS and SOF from frame 0
    fires = (s.regs.chirp_stat &&& 0xFF) + 1 &&& 0xFF
    s = %{s | phy: Map.put(s.phy, 0x04, 0x40), sof: true, regs: %{s.regs | chirp_stat: fires ||| 0x100, reset_stat: 1}}
    tick(s, 15 * 8)
  end

  defp do_write(%{hang: 0} = s, :xfer_cmd, _v), do: %{s | regs: %{s.regs | xfer_stat: 0}}
  defp do_write(%{hang: n} = s, :xfer_cmd, v) when is_integer(n), do: do_write(%{s | hang: nil}, :xfer_cmd, v) |> Map.put(:hang, n - 1)

  defp do_write(s, :xfer_cmd, v) do
    kind = v &&& 3
    data1 = v >>> 2 &&& 1
    addr = v >>> 8 &&& 0x7F
    len = v >>> 16 &&& 0x3FF
    out = for i <- 0..(len - 1)//1, into: <<>>, do: <<:binary.at(s.tx, rem(s.off + i, 512))>>
    s = %{s | log: [{kind, addr, data1, len, s.off, s.split} | s.log]}
    {{pid, flags, bytes}, s} = scripted(s, kind, addr, data1, out)
    ss = s.split != 0 and (s.split &&& 2) == 0
    s = %{s | answers: [{pid, flags, s.ms, ss} | s.answers]}
    rx = Enum.reduce(Enum.with_index(:binary.bin_to_list(bytes)), s.rx, fn {b, i}, rx ->
      put_byte(rx, rem(s.off + i, 512), b)
    end)

    %{s | rx: rx, regs: %{s.regs | xfer_stat: 1 ||| pid <<< 8 ||| flags <<< 16 ||| byte_size(bytes) <<< 22}}
    |> tick(1)
  end

  defp put_byte(buf, i, b), do: binary_part(buf, 0, i) <> <<b>> <> binary_part(buf, i + 1, 511 - i)

  # ---- the bus ----

  defp scripted(%{script: [{outcome, jump} | rest]} = s, kind, addr, data1, out)
       when s.split == 0 or (s.split &&& 2) != 0 do
    s = %{s | script: rest}

    case outcome do
      :nak -> {{0x5A, 0, <<>>}, tick(s, jump)}
      :err -> {{0, 1, <<>>}, tick(s, jump)}
      :nyet when s.split != 0 -> {{0x96, 0, <<>>}, %{s | late: {2, jump}}}
      _ -> transaction(tick(s, jump), kind, addr, data1, out)
    end
  end

  defp scripted(s, kind, addr, data1, out), do: transaction(s, kind, addr, data1, out)

  defp transaction(%{nak: true} = s, _kind, _addr, _data1, _out), do: {{0x5A, 0, <<>>}, s}

  defp transaction(s, kind, addr, data1, out) do
    case Map.get(s.addrs, addr) do
      nil ->
        # nobody at that address: a timeout
        {{0, 1, <<>>}, s}

      name ->
        cond do
          s.split != 0 and Bitwise.band(s.split, 2) == 0 ->
            # a start-split: the hub's TT takes it; the complete-split gets the answer
            {{@ack, 0, <<>>}, %{s | eps: Map.update!(s.eps, name, &Map.put(&1, :pending, {kind, data1, out}))}}

          s.split != 0 and s.nyet > 0 ->
            # a complete-split too early: NYET, and time passes
            {{0x96, 0, <<>>}, tick(%{s | nyet: s.nyet - 1}, 3)}

          true ->
            {kind, data1, out} =
              if s.split != 0, do: Map.fetch!(s.eps[name], :pending), else: {kind, data1, out}

            {answer, ep, s} = ep0(s, name, s.eps[name], kind, data1, out)
            {answer, %{s | eps: Map.put(s.eps, name, ep)}}
        end
    end
  end

  # a device's endpoint 0
  defp ep0(s, _name, ep, 0, _d1, <<bm, req, value::little-16, index::little-16, wlength::little-16>>) do
    {data, ep, s} = request(s, ep, bm, req, value, index, wlength)
    {{@ack, 0, <<>>}, %{ep | setup: {bm, req, value, wlength}, data: data, pos: 0, toggle: 1, short: false}, s}
  end

  defp ep0(s, name, ep, 2, _d1, _) do
    {bm, _req, _value, _wlength} = ep.setup

    cond do
      ep.data == :stall ->
        {{@stall, 0, <<>>}, ep, s}

      Bitwise.band(bm, 0x80) != 0 and ep.short ->
        # the data stage ended with a short packet: an IN more is NAKed
        {{0x5A, 0, <<>>}, ep, s}

      Bitwise.band(bm, 0x80) != 0 ->
        mps = :binary.at(ep.desc, 7)
        n = min(mps, byte_size(ep.data) - ep.pos)
        bytes = binary_part(ep.data, ep.pos, max(n, 0))
        pid = if ep.toggle == 1, do: @data1, else: @data0
        {{pid, 0, bytes}, %{ep | pos: ep.pos + max(n, 0), toggle: 1 - ep.toggle, short: n < mps}, s}

      true ->
        # the status stage of an OUT: a ZLP DATA1; SET_ADDRESS takes effect now
        s = if ep.new_addr, do: move(s, name, ep.new_addr), else: s
        {{@data1, 0, <<>>}, %{ep | new_addr: nil}, s}
    end
  end

  defp ep0(s, _name, ep, 1, _d1, out) do
    {bm, _, _, _} = ep.setup
    if Bitwise.band(bm, 0x80) != 0, do: {{@ack, 0, <<>>}, ep, s}, else: {{@ack, 0, <<>>}, %{ep | out: ep.out <> out}, s}
  end

  defp ep0(s, _name, ep, 3, _d1, _), do: {{@ack, 0, <<>>}, ep, s}

  defp move(s, name, addr) do
    addrs = s.addrs |> Enum.reject(fn {_, n} -> n == name end) |> Map.new() |> Map.put(addr, name)
    %{s | addrs: addrs}
  end

  # standard requests, and the hub's
  defp request(s, ep, 0x80, 6, value, _index, wlength) do
    data =
      case value >>> 8 do
        1 -> ep.desc
        2 -> ep.cfg
        _ -> :stall
      end

    {cut(data, wlength), ep, s}
  end

  defp request(s, ep, 0x00, 5, value, _, _), do: {<<>>, %{ep | new_addr: value}, s}
  defp request(s, ep, 0x00, 9, value, _, _), do: {<<>>, %{ep | config: value}, s}

  defp request(s, ep, 0xA0, 6, 0x2900, _, wlength) do
    n = map_size(s.hub.ports)
    {cut(<<9, 0x29, n, 0, 0, 50, 0, 0, 0xFF>>, wlength), ep, s}
  end

  defp request(s, ep, 0x23, 3, feature, port, _) do
    s =
      update_in(s.hub.ports[port], fn p ->
        case feature do
          8 -> %{p | powered: true}
          # a port reset: done at once, its device at address 0
          4 -> %{p | reset: true, change: p.change ||| 0x10}
          _ -> p
        end
      end)

    s =
      if feature == 4 and s.hub.ports[port].dev != nil do
        d = s.hub.ports[port].dev
        %{s | eps: Map.put(s.eps, {:port, port}, endpoint(d.desc, d.cfg))} |> move({:port, port}, 0)
      else
        s
      end

    {<<>>, ep, s}
  end

  defp request(s, ep, 0x23, 1, feature, port, _) do
    s = update_in(s.hub.ports[port], fn p -> %{p | change: p.change &&& bnot(1 <<< (feature - 16))} end)
    {<<>>, ep, s}
  end

  defp request(s, ep, 0xA3, 0, _, port, wlength) do
    p = s.hub.ports[port]
    connected = if p.dev != nil and p.powered, do: 1, else: 0
    enabled = if p.reset and p.dev != nil, do: 2, else: 0

    speed =
      case p.dev do
        %{speed: :high} -> 0x400
        %{speed: :low} -> 0x200
        _ -> 0
      end

    st = connected ||| enabled ||| if(enabled != 0, do: speed, else: 0) ||| 0x100
    {cut(<<st::little-16, p.change ||| connected::little-16>>, wlength), ep, s}
  end

  # a vendor OUT request (the RTL-SDR's register writes): taken
  defp request(s, ep, 0x40, _req, _value, _index, _wlength), do: {<<>>, ep, s}
  defp request(s, ep, _bm, _req, _value, _index, _wlength), do: {:stall, ep, s}

  defp cut(:stall, _), do: :stall
  defp cut(data, wlength), do: binary_part(data, 0, min(byte_size(data), wlength))
end

defmodule FakeHW do
  @moduledoc false
  # EHLS.USBHost.HW's functions on the FakeUSB in :persistent_term (FakeHW), for the driver's tests
  use FakeUSB
end
