defmodule EHLS.USBHost.Host do
  @moduledoc false
  # The host's blocks, joined by the package's wires on the ULPI clock: each block's step (lib/usb_host/<block>.ex,
  # compared cycle by cycle with the hand-written RTL in test/sim/run.sh) placed as in its comparison, its ports the
  # wires. The domain :ulpi is reset by the CPU's ctrl (the PHY's reset) and the SoC's reset, released on the ULPI
  # clock (the PHY stops that clock while it is in reset); the steps that keep part of their state through a reset
  # clear the rest on reset(:ulpi), as the hand-written blocks did on theirs.
  use EHLS, blocks: [EHLS.USBHost]

  # the mux's three sources (chirp, SOF, transactions) side by side, and each source's line of its answers
  defhls pack1({c, f, x} :: {u1, u1, u1}) :: u3, do: c ||| (f <<< 1) ||| (x <<< 2)
  defhls pack8({c, f, x} :: {u8, u8, u8}) :: u24, do: c ||| (f <<< 8) ||| (x <<< 16)
  defhls line0(w :: u3) :: u1, do: w &&& 1
  defhls line1(w :: u3) :: u1, do: (w >>> 1) &&& 1
  defhls line2(w :: u3) :: u1, do: (w >>> 2) &&& 1

  # the line state, the low bits of the last RX CMD
  defhls linestate(rxcmd :: u8) :: u2, do: rxcmd &&& 3

  # the bulk IN engine's byte to the source, and when it offers one
  defhls iq_byte({_xreq, _valid, data, _pkts, _naks, _errs, _dups, _toggle} ::
                   {u1, u1, u8, u32, u32, u16, u16, u1}) :: u8,
         do: data

  defhls iq_valid({_xreq, valid, _data, _pkts, _naks, _errs, _dups, _toggle} ::
                    {u1, u1, u8, u32, u32, u16, u16, u1}) :: u1,
         do: valid

  definstance ulpi_link, on: :fpga do
    clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

    dir = input(:dir, clock: :ulpi)
    nxt = input(:nxt, clock: :ulpi)
    data = input(:data, clock: :ulpi)
    # the pad registers, outside the reset (the PHY drives the bus at power-on: DIR high)
    dir_q = dir |> reg(:ulpi, initial: 1, reset: false)
    pads_q = {data |> reg(:ulpi, initial: 0, reset: false), dir_q, nxt |> reg(:ulpi, initial: 0, reset: false),
              dir_q |> reg(:ulpi, initial: 1, reset: false)}

    {{dir, nxt, data}, pads_q,
     {input(:reg_req, clock: :ulpi), input(:reg_we, clock: :ulpi), input(:reg_addr, clock: :ulpi),
      input(:reg_wdata, clock: :ulpi)},
     {input(:tx_valid, clock: :ulpi), input(:tx_data, clock: :ulpi), input(:tx_last, clock: :ulpi)},
     reset(:ulpi)}
    |> to_clocked(:ulpi)
    |> transform({0, 0, 0, 0}, &EHLS.USBHost.ULPILink.link/2, output: :comb)
    |> output([:data, :data_oe, :stp, :reg_done, :reg_rdata, :tx_ack, :tx_done, :tx_abort,
               :rxcmd, :rx_active, :rx_data, :rx_valid, :rx_end, :rx_err, :link_dbg_u])
  end

  definstance tx_mux, on: :fpga do
    clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

    {{input(:c_valid, clock: :ulpi), input(:f_valid, clock: :ulpi), input(:x_valid, clock: :ulpi)} |> pack1(),
     {input(:c_data, clock: :ulpi), input(:f_data, clock: :ulpi), input(:x_data, clock: :ulpi)} |> pack8(),
     {input(:c_last, clock: :ulpi), input(:f_last, clock: :ulpi), input(:x_last, clock: :ulpi)} |> pack1(),
     input(:tx_ack, clock: :ulpi), input(:tx_done, clock: :ulpi), input(:tx_abort, clock: :ulpi)}
    |> to_clocked(:ulpi)
    |> transform(3, &EHLS.USBHost.TxMux.mux/2, output: :comb)
    |> output([:tx_valid, :tx_data, :tx_last, :s_ack, :s_done, :s_abort])
  end

  definstance hs_chirp, on: :fpga do
    clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

    {reset(:ulpi), input(:chirp_arm, clock: :ulpi), input(:rxcmd, clock: :ulpi) |> linestate(),
     input(:chirp_seg_len, clock: :ulpi), input(:chirp_min_pairs, clock: :ulpi),
     input(:s_ack, clock: :ulpi) |> line0(), input(:s_done, clock: :ulpi) |> line0(),
     input(:s_abort, clock: :ulpi) |> line0()}
    |> to_clocked(:ulpi)
    |> transform({0, 0, 0, 0, 0, 0, 0, 0, 0}, &EHLS.USBHost.HSChirp.chirp/2, output: :comb, reset: false)
    |> output([:c_valid, :c_data, :c_last, :chirp_fires, :chirp_k_seen, :chirp_aborted, :chirp_busy])
  end

  definstance sof, on: :fpga do
    clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

    # a microframe, 125 us, is 7500 ULPI clocks
    {reset(:ulpi), input(:sof_en, clock: :ulpi), input(:frame_load, clock: :ulpi),
     input(:frame_init, clock: :ulpi), 7500 :: u16,
     input(:s_ack, clock: :ulpi) |> line1(), input(:s_done, clock: :ulpi) |> line1(),
     input(:s_abort, clock: :ulpi) |> line1()}
    |> to_clocked(:ulpi)
    |> transform({0, 0, 0, 0, 0, 0, 0, 0, 0, 0}, &EHLS.USBHost.SOF.sof/2, output: :comb, reset: false)
    |> output([:f_valid, :f_data, :f_last, :sof_frame_u, :sof_uframe, :sof_pulse, :uf_timer, :sof_sent,
               :sof_missed])
  end

  definstance xact_arb, on: :fpga do
    clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

    # (the isochronous OUT port, the FM radio's USB speaker, is not used)
    {reset(:ulpi),
     {input(:cpu_start, clock: :ulpi), input(:cpu_kind, clock: :ulpi), input(:cpu_addr, clock: :ulpi),
      input(:cpu_endp, clock: :ulpi), input(:cpu_data1, clock: :ulpi), input(:cpu_len, clock: :ulpi),
      input(:cpu_split, clock: :ulpi)},
     {0, 0, 0, 0, 0} :: {u1, u7, u4, u10, u23},
     {input(:bulk_req, clock: :ulpi), input(:bulk_addr, clock: :ulpi), input(:bulk_endp, clock: :ulpi)},
     {input(:x_busy, clock: :ulpi), input(:x_done, clock: :ulpi), input(:x_rx_we, clock: :ulpi)}}
    |> to_clocked(:ulpi)
    |> transform({0, 0, 0, 0, 0, 0, 0, 0}, &EHLS.USBHost.XactArb.arb/2, output: :comb, reset: false)
    |> output([:xa_start, :xa_kind, :xa_addr, :xa_endp, :xa_data1, :xa_len, :xa_split, :bulk_go, :iso_go,
               :iso_done, :x_from_iso, :cpu_done, :bulk_done, :cpu_rx_we, :bulk_rx_we])
  end

  definstance xact, on: :fpga do
    clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

    {reset(:ulpi),
     {input(:xa_start, clock: :ulpi), input(:xa_kind, clock: :ulpi), input(:xa_addr, clock: :ulpi),
      input(:xa_endp, clock: :ulpi), input(:xa_data1, clock: :ulpi), input(:xa_len, clock: :ulpi),
      input(:xa_split, clock: :ulpi)},
     input(:sof_en, clock: :ulpi), input(:uf_timer, clock: :ulpi),
     {input(:s_ack, clock: :ulpi) |> line2(), input(:s_done, clock: :ulpi) |> line2(),
      input(:s_abort, clock: :ulpi) |> line2()},
     {input(:rx_active, clock: :ulpi), input(:rx_valid, clock: :ulpi), input(:rx_data, clock: :ulpi),
      input(:rx_end, clock: :ulpi), input(:rx_err, clock: :ulpi)},
     input(:buf_tx_rbyte, clock: :ulpi)}
    |> to_clocked(:ulpi)
    |> transform({{0, 0, 0, 0, 0, 0, 0}, {0, 0, 0xFFFF, 0}, {0, 0, 0, 0xFFFF}, {0, 0, 0, 0, 0, 0, 0, 0}},
                 &EHLS.USBHost.Xact.xact/2, output: :comb, reset: false)
    |> output([:x_valid, :x_data, :x_last, :buf_tx_raddr, :x_busy, :x_rx_we, :rx_waddr, :rx_wbyte,
               :x_done, :x_pid, :x_rx_len, :x_flags, :x_count])
  end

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
                   &EHLS.USBHost.BulkIn.step/2, output: :comb, reset: false, memory: [:bank])

    offer |> output([:bulk_req, :m_valid, :m_data, :bulk_pkts_u, :bulk_naks_u, :bulk_errs_u, :bulk_dups_u,
                     :bulk_toggle])
    offer |> iq_byte() |> output(:usb_bulk_in, when: offer |> iq_valid())
  end

  definstance bufs, on: :fpga do
    # (no reset: the memories and the read address keep what they hold, as the hand-written buffers)
    clock_domain(:ulpi_mem, clock: :ulpi_clk)

    {input(:buf_tx_raddr, clock: :ulpi_mem), input(:cpu_rx_we, clock: :ulpi_mem), input(:rx_waddr, clock: :ulpi_mem),
     input(:rx_wbyte, clock: :ulpi_mem)}
    |> to_clocked(:ulpi_mem)
    |> transform({0, Tuple.duplicate(0, 512), Tuple.duplicate(0, 512)}, &EHLS.USBHost.Bufs.step/2,
         output: :comb, memory: [tx: :tx_buf, rx: :rx_buf])
    |> output(:buf_tx_rbyte)
  end
end
