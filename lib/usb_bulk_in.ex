defmodule EHLS.USBHost.BulkIn do
  @moduledoc """
  Continuous bulk IN (the RTL-SDR's IQ endpoint) in elixir-hls on the ULPI clock: the ports of
  the hand-written `usb_bulk_in.v` it replaces (at the tag v0.2.0).

  While `en`, it asks the transaction arbiter for IN transactions (`xreq`). Each answer is sorted: DATAx with
  the expected toggle commits the packet (its bank goes to the reader, the toggle flips, the other bank takes
  the next packet), DATAx with the other toggle is a repeat (counted in `dups`), NAK is counted and asked
  again after `nak_gap` clocks, anything else is counted in `errs`. Payload bytes arrive on the RX write port
  into one of two 512-byte banks, a `tuple(u8, 1024)` of the state placed in block RAM (`memory: [:bank]`).
  A new IN is asked for only when the bank to fill is free. The reader sends the committed packets as a byte
  stream (valid/ready), one byte per two clocks: `rq` holds the word read at the reader's address `raddr`
  (`{rbank, ridx}`, a field of the state as a memory read is), as the registered read of the hand-written
  module does.

  `rst` clears the transaction and reader state; the counters, the toggle, the packet lengths and the hold
  keep their values, and the banks are written in reset too (`reset: false`, the reset an input of the step).
  """
  use EHLS, blocks: [EHLS.USBHost]

  @data0 0xC3
  @data1 0x4B
  @nak 0x5A

  # i = {rst, en, init_toggle, addr, endp, nak_gap, xgo, xdone, xpid, xflags, xlen, rx_we, rx_waddr, rx_wbyte,
  #      m_ready}
  # s = {raddr, rq, wbank, full, blen0, blen1, inflight, en_d, hold, rbank, ridx, rd_pend, m_valid, m_data,
  #      pkts, naks, errs, dups, toggle, bank}
  defhls step(i :: {u1, u1, u1, u7, u4, u16, u1, u1, u8, u6, u10, u1, u9, u8, u1},
              s :: {u10, u8, u1, u2, u10, u10, u1, u1, u16, u1, u10, u1, u1, u8, u32, u32, u16, u16, u1,
                    tuple(u8, 1024)}) ::
          {{u1, u1, u8, u32, u32, u16, u16, u1},
           {u10, u8, u1, u2, u10, u10, u1, u1, u16, u1, u10, u1, u1, u8, u32, u32, u16, u16, u1,
            tuple(u8, 1024)}} do
    {rst, en, init_toggle, _addr, _endp, nak_gap, xgo, xdone, xpid, xflags, xlen, rx_we, rx_waddr, rx_wbyte,
     m_ready} = i

    {raddr, rq, wbank, full, blen0, blen1, inflight, en_d, hold, rbank, ridx, rd_pend, m_valid, m_data,
     pkts, naks, errs, dups, toggle, bank} = s

    full_w = if wbank == 1, do: full >>> 1, else: full &&& 1
    full_r = if rbank == 1, do: full >>> 1, else: full &&& 1
    xreq = if en == 1 and inflight == 0 and full_w == 0 and hold == 0, do: 1, else: 0

    # the RX bytes into the bank being filled; the reader's word, read every clock
    bank2 = if rx_we == 1, do: put_elem(bank, (wbank <<< 9) ||| rx_waddr, rx_wbyte), else: bank
    word = elem(bank, raddr)

    rlen = if rbank == 1, do: blen1, else: blen0
    data = xflags == 0 and (xpid == @data0 or xpid == @data1)
    odd = if xpid == @data1, do: 1, else: 0
    answer = xdone == 1 and inflight == 1
    commit = answer and data and odd == toggle
    release = full_r == 1 and rd_pend == 0 and m_valid == 0 and ridx == rlen

    out = {xreq, m_valid, m_data, pkts, naks, errs, dups, toggle}

    next =
      if rst == 1 do
        {0, word, 0, 0, blen0, blen1, 0, en, hold, 0, 0, 0, 0, m_data, pkts, naks, errs, dups, toggle, bank2}
      else
        toggle1 = if en == 1 and en_d == 0, do: init_toggle, else: toggle
        hold1 = if hold != 0, do: hold - 1, else: hold
        inflight1 = if xgo == 1, do: 1, else: inflight

        {inflight2, pkts2, toggle2, blen0_2, blen1_2, wbank2, dups2, naks2, hold2, errs2} =
          cond do
            commit and xlen != 0 ->
              {0, pkts + 1, bxor(toggle, 1), if(wbank == 0, do: xlen, else: blen0),
               if(wbank == 1, do: xlen, else: blen1), bxor(wbank, 1), dups, naks, hold1, errs}

            commit ->
              {0, pkts + 1, bxor(toggle, 1), blen0, blen1, wbank, dups, naks, hold1, errs}

            answer and data ->
              {0, pkts, toggle1, blen0, blen1, wbank, dups + 1, naks, hold1, errs}

            answer and xflags == 0 and xpid == @nak ->
              {0, pkts, toggle1, blen0, blen1, wbank, dups, naks + 1, nak_gap, errs}

            answer ->
              {0, pkts, toggle1, blen0, blen1, wbank, dups, naks, hold1, errs + 1}

            true ->
              {inflight1, pkts, toggle1, blen0, blen1, wbank, dups, naks, hold1, errs}
          end

        # the reader: a byte asked for (rd_pend) is rq at the next clock
        m_valid1 = if m_valid == 1 and m_ready == 1, do: 0, else: m_valid

        {m_valid2, m_data2, rd_pend2, ridx1} =
          cond do
            rd_pend == 1 -> {1, rq, 0, ridx + 1}
            full_r == 1 and ridx != rlen and (m_valid == 0 or m_ready == 1) -> {m_valid1, m_data, 1, ridx}
            true -> {m_valid1, m_data, 0, ridx}
          end

        # full: set by a commit, cleared when the reader is done
        set = if commit and xlen != 0, do: (if wbank == 1, do: 2, else: 1), else: 0
        clear = if release, do: (if rbank == 1, do: 2, else: 1), else: 0
        full2 = (full ||| set) &&& (3 - clear)

        {rbank2, ridx2} = if release, do: {bxor(rbank, 1), 0}, else: {rbank, ridx1}

        {(rbank2 <<< 9) ||| (ridx2 &&& 511), word, wbank2, full2, blen0_2, blen1_2, inflight2, en, hold2,
         rbank2, ridx2, rd_pend2, m_valid2, m_data2, pkts2, naks2, errs2, dups2, toggle2, bank2}
      end

    {out, next}
  end

  # ---- the block in the package EHLS.USBHost (lib/hls_usb_host.ex), its ports the package's wires ----

  # the engine's byte to the source usb_bulk_in, and when it offers one
  defhls iq_byte({_xreq, _valid, data, _pkts, _naks, _errs, _dups, _toggle} ::
                   {u1, u1, u8, u32, u32, u16, u16, u1}) :: u8,
         do: data

  defhls iq_valid({_xreq, valid, _data, _pkts, _naks, _errs, _dups, _toggle} ::
                    {u1, u1, u8, u32, u32, u16, u16, u1}) :: u1,
         do: valid

  definstance bulk_in, on: :fpga do
    clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

    offer =
      {reset(:ulpi), input(:bulk_en, clock: :ulpi), input(:bulk_init_toggle, clock: :ulpi),
       input(:bulk_addr, clock: :ulpi), input(:bulk_endp, clock: :ulpi), input(:bulk_nak_gap, clock: :ulpi),
       input(:bulk_go, clock: :ulpi), input(:bulk_done, clock: :ulpi), input(:x_pid, clock: :ulpi),
       input(:x_flags, clock: :ulpi), input(:x_rx_len, clock: :ulpi), input(:bulk_rx_we, clock: :ulpi),
       input(:rx_waddr, clock: :ulpi), input(:rx_wbyte, clock: :ulpi), input(:iq_ready, clock: :ulpi)}
      |> to_clocked(:ulpi)
      |> transform({0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, Tuple.duplicate(0, 1024)},
                   &step/2, output: :comb, reset: false, memory: [:bank])

    offer |> output([:bulk_req, :m_valid, :m_data, :bulk_pkts_u, :bulk_naks_u, :bulk_errs_u, :bulk_dups_u,
                     :bulk_toggle])
    offer |> iq_byte() |> output(:usb_bulk_in, when: offer |> iq_valid())
  end
end
