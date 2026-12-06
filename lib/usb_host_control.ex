defmodule EHLS.USBHost.Control do
  @moduledoc false
  # The CPU's registers (usbh_*, in :sys) and the host's blocks (the wires, on the ULPI clock), across the clocks:
  #
  #   * a command (reg_cmd, xfer_cmd, sof_frame): its value, with the number of the CPU's writes counted in :sys,
  #     crosses as a snapshot, the newest one; a step on the ULPI clock starts it when its number is new and nothing
  #     of its kind is under way, keeps it to its end and answers with that number and its result, an event back
  #     (usbh.py's handshake: a command written meanwhile runs after it, the newest of them). `done` in :sys: the
  #     answer's number is the last one issued. The first number after a reset only sets where the step starts
  #     from: a command written while the ULPI clock is in reset is not run (the C waits for the PHY after its
  #     reset, and gives up on an access after a time); one written while it is stopped runs when it is back;
  #   * a setting (chirp_ctrl, bulk_ctrl; sof_ctrl, a bit): :snapshot, its fields on the wires;
  #   * a status (chirp_stat, sof_stat, the bulk counters, link_dbg, the last RX CMD): packed on the ULPI clock,
  #     :snapshot back to :sys.
  #   * ulpi_freq_value: the ULPI clock's cycles (:snapshot) counted at each second's tick in :sys.
  #
  # The PHY's RESET pin is ctrl, as written; the domain :ulpi of the blocks is reset by it too.
  use EHLS, blocks: [EHLS.USBHost]

  # the number of the CPU's writes of a command register, the new one in the cycle of the write
  defhls issue(go :: u1, n :: u8) :: {u8, u8} do
    n2 = (n + go) &&& 0xFF
    {n2, n2}
  end

  # a register access of the PHY: the newest command {cmd, n} starts when n is new and no access is under way (the
  # first n after a reset is where it starts from), its fields kept to its end, answered there with {n, rdata}.
  # Outputs, registered: {reg_req, reg_we, reg_addr, reg_wdata, answer}
  defhls reg_engine({{cmd, n}, done, rdata} :: {{u32, u8}, u1, u8},
                    {synced, last, busy, cur, kept, answer} :: {u1, u8, u1, u8, u32, u32}) ::
           {{u1, u1, u6, u8, u32}, {u1, u8, u1, u8, u32, u32}} do
    start = if synced == 1 and n != last and busy == 0, do: 1, else: 0
    last2 = if synced == 0 or start == 1, do: n, else: last
    idle = if done == 1, do: 0, else: busy
    busy2 = if start == 1, do: 1, else: idle
    {cur2, c} = if start == 1, do: {n, cmd}, else: {cur, kept}
    answer2 = if done == 1, do: (cur <<< 24) ||| rdata, else: answer
    {{start, (c >>> 8) &&& 1, c &&& 0x3F, (c >>> 16) &&& 0xFF, answer2}, {1, last2, busy2, cur2, c, answer2}}
  end

  defhls reg_link({req, we, addr, wdata, _answer} :: {u1, u1, u6, u8, u32}) :: {u1, u1, u6, u8},
         do: {req, we, addr, wdata}

  defhls reg_answer({_req, _we, _addr, _wdata, answer} :: {u1, u1, u6, u8, u32}) :: u32, do: answer

  # reg_stat: rdata[7:0], done[8], the last RX CMD[23:16]
  defhls reg_status({issued, answer, rxcmd} :: {u8, u32, u8}) :: u32 do
    done = if answer >>> 24 == issued, do: 1, else: 0
    (answer &&& 0xFF) ||| (done <<< 8) ||| (rxcmd <<< 16)
  end

  # the CPU's transaction (xfer_cmd: kind[1:0], data1[2], endp[7:4], addr[14:8], len[25:16]; xfer_split, written
  # before it): the newest {cmd, split, n} starts as a register access does, kept from its start; answered at the
  # arbiter's cpu_done with {n, rx_len, flags, pid}. Outputs, registered: {cpu_start, kind, addr, endp, data1, len,
  # split, answer}
  defhls xfer_engine({{cmd, split, n}, done, pid, flags, rx_len} :: {{u32, u23, u8}, u1, u8, u6, u10},
                     {synced, last, busy, cur, kept, kept_split, answer} :: {u1, u8, u1, u8, u32, u23, u32}) ::
           {{u1, u2, u7, u4, u1, u10, u23, u32}, {u1, u8, u1, u8, u32, u23, u32}} do
    start = if synced == 1 and n != last and busy == 0, do: 1, else: 0
    last2 = if synced == 0 or start == 1, do: n, else: last
    idle = if done == 1, do: 0, else: busy
    busy2 = if start == 1, do: 1, else: idle
    {cur2, c, s} = if start == 1, do: {n, cmd, split}, else: {cur, kept, kept_split}
    answer2 = if done == 1, do: (cur <<< 24) ||| (rx_len <<< 14) ||| (flags <<< 8) ||| pid, else: answer

    {{start, c &&& 3, (c >>> 8) &&& 0x7F, (c >>> 4) &&& 0xF, (c >>> 2) &&& 1, (c >>> 16) &&& 0x3FF, s, answer2},
     {1, last2, busy2, cur2, c, s, answer2}}
  end

  defhls xfer_cmd({start, kind, addr, endp, data1, len, split, _answer} ::
                    {u1, u2, u7, u4, u1, u10, u23, u32}) :: {u1, u2, u7, u4, u1, u10, u23},
         do: {start, kind, addr, endp, data1, len, split}

  defhls xfer_answer({_start, _kind, _addr, _endp, _data1, _len, _split, answer} ::
                       {u1, u2, u7, u4, u1, u10, u23, u32}) :: u32,
         do: answer

  # xfer_stat: done[0], pid[15:8], flags[21:16], rx_len[31:22]
  defhls xfer_status({issued, answer} :: {u8, u32}) :: u32 do
    done = if answer >>> 24 == issued, do: 1, else: 0
    done ||| ((answer &&& 0xFF) <<< 8) ||| (((answer >>> 8) &&& 0x3F) <<< 16) ||| (((answer >>> 14) &&& 0x3FF) <<< 22)
  end

  # the SOF generator's frame number: loaded once for each new {frame, n} (the first n after a reset is where it
  # starts from)
  defhls frame_engine({frame, n} :: {u11, u8}, {synced, last} :: {u1, u8}) :: {{u1, u11}, {u1, u8}} do
    load = if synced == 1 and n != last, do: 1, else: 0
    {{load, frame}, {1, n}}
  end

  # chirp_ctrl: arm[0], min_pairs[6:4], seg_len[31:16]
  defhls chirp_fields(w :: u32) :: {u1, u3, u16}, do: {w &&& 1, (w >>> 4) &&& 7, (w >>> 16) &&& 0xFFFF}

  # bulk_ctrl: en[0], init_toggle[1], endp[7:4], addr[14:8], nak_gap[31:16]
  defhls bulk_fields(w :: u32) :: {u1, u1, u4, u7, u16},
         do: {w &&& 1, (w >>> 1) &&& 1, (w >>> 4) &&& 0xF, (w >>> 8) &&& 0x7F, (w >>> 16) &&& 0xFFFF}

  # chirp_stat: fires[7:0], k_seen[8], aborted[9], busy[10], the line state[13:12]
  defhls chirp_status({fires, k_seen, aborted, busy, rxcmd} :: {u8, u1, u1, u1, u8}) :: u32,
         do: fires ||| (k_seen <<< 8) ||| (aborted <<< 9) ||| (busy <<< 10) ||| ((rxcmd &&& 3) <<< 12)

  # sof_stat: frame[10:0], sent[31:16]
  defhls sof_status({frame, sent} :: {u11, u16}) :: u32, do: frame ||| (sent <<< 16)

  # bulk_err: errs[15:0], dups[31:16]
  defhls bulk_err({errs, dups} :: {u16, u16}) :: u32, do: errs ||| (dups <<< 16)

  definstance phy_reset, on: :fpga do
    input(:ctrl) |> output(:rst)
  end

  definstance register_access, on: :fpga do
    clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

    issued = input(:reg_go) |> to_clocked(:sys) |> transform(0, &issue/2, output: :comb)

    access =
      {{input(:reg_cmd), issued} |> to_clocked(:sys) |> cdc(:ulpi, mode: :snapshot),
       input(:reg_done, clock: :ulpi), input(:reg_rdata, clock: :ulpi)}
      |> to_clocked(:ulpi)
      |> transform({0, 0, 0, 0, 0, 0}, &reg_engine/2)

    access |> reg_link() |> output([:reg_req, :reg_we, :reg_addr, :reg_wdata])

    answer =
      access |> reg_answer() |> to_event(on: :change) |> cdc(:sys, mode: :fifo, buffer: 4, overflow: :drop)
      |> to_value(initial: 0)

    rxcmd = input(:rxcmd, clock: :ulpi) |> to_clocked(:ulpi) |> cdc(:sys, mode: :snapshot)
    {issued, answer, rxcmd} |> reg_status() |> output(:reg_stat)
  end

  definstance transaction, on: :fpga do
    clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

    issued = input(:xfer_go) |> to_clocked(:sys) |> transform(0, &issue/2, output: :comb)

    xfer =
      {{input(:xfer_cmd), input(:xfer_split), issued} |> to_clocked(:sys) |> cdc(:ulpi, mode: :snapshot),
       input(:cpu_done, clock: :ulpi), input(:x_pid, clock: :ulpi), input(:x_flags, clock: :ulpi),
       input(:x_rx_len, clock: :ulpi)}
      |> to_clocked(:ulpi)
      |> transform({0, 0, 0, 0, 0, 0, 0}, &xfer_engine/2)

    xfer |> xfer_cmd() |> output([:cpu_start, :cpu_kind, :cpu_addr, :cpu_endp, :cpu_data1, :cpu_len, :cpu_split])

    answer =
      xfer |> xfer_answer() |> to_event(on: :change) |> cdc(:sys, mode: :fifo, buffer: 4, overflow: :drop)
      |> to_value(initial: 0)

    {issued, answer} |> xfer_status() |> output(:xfer_stat)
  end

  definstance settings, on: :fpga do
    clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

    loads = input(:sof_go) |> to_clocked(:sys) |> transform(0, &issue/2, output: :comb)

    {input(:sof_frame), loads}
    |> to_clocked(:sys)
    |> cdc(:ulpi, mode: :snapshot)
    |> transform({0, 0}, &frame_engine/2)
    |> output([:frame_load, :frame_init])

    input(:sof_ctrl) |> to_clocked(:sys) |> cdc(:ulpi, mode: :bit) |> output(:sof_en)

    input(:chirp_ctrl) |> to_clocked(:sys) |> cdc(:ulpi, mode: :snapshot) |> chirp_fields()
    |> output([:chirp_arm, :chirp_min_pairs, :chirp_seg_len])

    input(:bulk_ctrl) |> to_clocked(:sys) |> cdc(:ulpi, mode: :snapshot) |> bulk_fields()
    |> output([:bulk_en, :bulk_init_toggle, :bulk_endp, :bulk_addr, :bulk_nak_gap])
  end

  # the ULPI clock's cycles, counted from power-on (outside the domain's reset: the count goes on through it)
  defhls ulpi_cycles(_tick :: u1, n :: u32) :: {u32, u32} do
    n2 = (n + 1) &&& 0xFFFFFFFF
    {n2, n2}
  end

  # the ULPI clock's frequency in Hz: at each second's tick, the cycles counted since the last one. The count's
  # snapshots stop while the PHY is in reset (ctrl), so the two ticks after one, and after the SoC's reset, only take
  # the count as where the next second starts (settle), the last frequency kept meanwhile
  defhls frequency({{tick, _second}, cycles, ctrl} :: {{u1, u32}, u32, u1}, {last, hz, settle} :: {u32, u32, u2}) ::
           {u32, {u32, u32, u2}} do
    settle1 = if ctrl == 1, do: 2, else: settle

    {last2, hz2, settle2} =
      if tick == 1 do
        if settle1 == 0, do: {cycles, (cycles - last) &&& 0xFFFFFFFF, 0}, else: {cycles, hz, settle1 - 1}
      else
        {last, hz, settle1}
      end

    {hz2, {last2, hz2, settle2}}
  end

  # ulpi_freq_value: proves the PHY's CLKOUT reaches the pin (0 while it does not)
  definstance ulpi_freq, on: :fpga do
    clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

    cycles =
      (1 :: u1) |> to_clocked(:ulpi) |> transform(0, &ulpi_cycles/2, reset: false) |> cdc(:sys, mode: :snapshot)

    {ticks(1) |> to_clocked(:sys, type: :u32, initial: 0), cycles, input(:ctrl)}
    |> to_clocked(:sys)
    |> transform({0, 0, 2}, &frequency/2, initial: 0)
    |> output(:ulpi_freq_value)
  end

  definstance status, on: :fpga do
    clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

    {input(:chirp_fires, clock: :ulpi), input(:chirp_k_seen, clock: :ulpi), input(:chirp_aborted, clock: :ulpi),
     input(:chirp_busy, clock: :ulpi), input(:rxcmd, clock: :ulpi)}
    |> to_clocked(:ulpi) |> chirp_status() |> cdc(:sys, mode: :snapshot) |> output(:chirp_stat)

    {input(:sof_frame_u, clock: :ulpi), input(:sof_sent, clock: :ulpi)}
    |> to_clocked(:ulpi) |> sof_status() |> cdc(:sys, mode: :snapshot) |> output(:sof_stat)

    input(:bulk_pkts_u, clock: :ulpi) |> to_clocked(:ulpi) |> cdc(:sys, mode: :snapshot) |> output(:bulk_pkts)
    input(:bulk_naks_u, clock: :ulpi) |> to_clocked(:ulpi) |> cdc(:sys, mode: :snapshot) |> output(:bulk_naks)

    {input(:bulk_errs_u, clock: :ulpi), input(:bulk_dups_u, clock: :ulpi)}
    |> to_clocked(:ulpi) |> bulk_err() |> cdc(:sys, mode: :snapshot) |> output(:bulk_err)

    input(:link_dbg_u, clock: :ulpi) |> to_clocked(:ulpi) |> cdc(:sys, mode: :snapshot) |> output(:link_dbg)
  end
end
