defmodule EHLS.USBHost.Control do
  @moduledoc false
  # The CPU's registers (usbh_*, in :sys) and the host's blocks (the wires, on the ULPI clock), across the clocks:
  #
  #   * a command (reg_cmd, xfer_cmd, reset_cmd): each write an event, its value with the number of the CPU's writes
  #     counted in :sys (16 bits), through a FIFO to the ULPI clock: there a step runs it when nothing of its kind is
  #     under way (one written meanwhile waits, the newest), keeps it to its end and answers {1, number, result}, an
  #     event back to :sys, where the last answer is kept (through the ULPI clock's resets). `done` in :sys: the
  #     answer's number is the last one issued. Each command runs once at most (the language's command pattern,
  #     docs/concepts.md): one under way in the PHY's reset (ctrl), or written while it is held there, may be dropped
  #     and is then never done (the CPU's wait gives up); none runs again.
  #     Commands written while the ULPI clock is stopped run in their order when it is back. The CPU sends one
  #     command of a kind at a time and waits for it to be done (or gives up) before the next: the FIFO holds 4 and
  #     drops the rest, and the number wraps after 65,536 commands without an answer.
  #     xfer_split and xfer_off count as written with xfer_cmd;
  #   * the bus reset (reset_cmd: SE0's time, then the time from the chirp's end to high speed, in us), a step on the
  #     ULPI clock with deadlines the CPU cannot keep: the host's chirp armed, SE0 (Function Control 0x50), the chirp
  #     disarmed before the end, high speed (0x40), then SOF from frame 0 at once (3 ms of idle bus is a suspend).
  #     Its PHY register writes go before the CPU's. reset_stat: done when the last reset_cmd written has finished;
  #   * the SOF: on and off by each write of sof_ctrl (not during a bus reset), on at the end of a bus reset;
  #     sof_frame loaded once for each write, once after the clock's reset, and as 0 at the end of a bus reset;
  #   * a setting (chirp_ctrl, bulk_ctrl; sof_ctrl, a bit): :snapshot, its fields on the wires;
  #   * a status (chirp_stat, sof_stat, the bulk counters, link_dbg, the last RX CMD): packed on the ULPI clock,
  #     :snapshot back to :sys.
  #   * ulpi_freq_value: the ULPI clock's cycles (:snapshot) counted at each second's tick in :sys.
  #
  # The PHY's RESET pin is ctrl, as written; the domain :ulpi of the blocks is reset by it too.
  use EHLS, blocks: [EHLS.USBHost]
  require EHLS.USBHost

  # the number of the CPU's writes of a command register, the new one in the cycle of the write
  defhls issue(go :: u1, n :: u16) :: {u16, u16} do
    n2 = (n + go) &&& 0xFFFF
    {n2, n2}
  end

  # xfer_split and xfer_off as they were when xfer_cmd was written (written after it, they are for the next
  # transaction): {split[22:0], off[31:23]}
  defhls latch_split({go, split, off} :: {u1, u23, u9}, kept :: u32) :: {u32, u32} do
    k2 = if go == 1, do: (off <<< 23) ||| split, else: kept
    {k2, k2}
  end

  # in :sys, the last answer from the ULPI clock (an event {valid, n, result}; valid 0 from that clock's reset), kept
  # through its resets: {n, result}
  defhls reg_answered({occ, ans} :: {u1, u25}, kept :: u24) :: {u24, u24} do
    k2 = if occ == 1 and ans >>> 24 == 1, do: ans &&& 0xFFFFFF, else: kept
    {k2, k2}
  end

  defhls xfer_answered({occ, ans} :: {u1, u41}, kept :: u40) :: {u40, u40} do
    k2 = if occ == 1 and ans >>> 40 == 1, do: ans &&& 0xFFFFFFFFFF, else: kept
    {k2, k2}
  end

  defhls reset_answered({occ, ans} :: {u1, u17}, kept :: u16) :: {u16, u16} do
    k2 = if occ == 1 and ans >>> 16 == 1, do: ans &&& 0xFFFF, else: kept
    {k2, k2}
  end

  # a register access of the PHY: a command {occurs, {cmd, n}} runs when no access is under way (one that comes
  # meanwhile waits, the newest); its fields kept to its end, answered there with {1, n, rdata}. A write the bus reset
  # asks for ({seq_req, addr, wdata}, held until seq_done) goes first; it is answered by seq_done, and not taken
  # again until seq_req has fallen; the CPU's accesses wait while a bus reset is under way (resetting), so that none
  # changes Function Control in its SE0. Outputs, registered: {reg_req, reg_we, reg_addr, reg_wdata, answer,
  # seq_done}
  defhls reg_engine({{occ, {cmd, n}}, done, rdata, seq_req, seq_addr, seq_wdata, resetting} ::
                      {{u1, {u32, u16}}, u1, u8, u1, u6, u8, u1},
                    {busy, owner, seq_hold, pend, pcmd, pn, cur, link, answer} ::
                      {u1, u1, u1, u1, u32, u16, u16, u15, u25}) ::
           {{u1, u1, u6, u8, u25, u1}, {u1, u1, u1, u1, u32, u16, u16, u15, u25}} do
    start_seq = if busy == 0 and seq_req == 1 and seq_hold == 0, do: 1, else: 0
    {c, cn} = if occ == 1, do: {cmd, n}, else: {pcmd, pn}
    start_cpu = if busy == 0 and start_seq == 0 and resetting == 0 and (occ == 1 or pend == 1), do: 1, else: 0
    start = start_seq ||| start_cpu
    idle = if done == 1, do: 0, else: busy
    busy2 = if start == 1, do: 1, else: idle
    owner2 = if start == 1, do: start_seq, else: owner
    seq_done = if done == 1 and owner == 1, do: 1, else: 0
    hold1 = if seq_req == 0, do: 0, else: seq_hold
    seq_hold2 = if seq_done == 1, do: 1, else: hold1
    pend2 = if start_cpu == 1, do: 0, else: pend ||| occ
    cur2 = if start_cpu == 1, do: cn, else: cur

    # the link's fields {we, addr, wdata}, kept from the start
    link2 =
      if start_seq == 1 do
        (1 <<< 14) ||| (seq_addr <<< 8) ||| seq_wdata
      else
        if start_cpu == 1, do: (((c >>> 8) &&& 1) <<< 14) ||| ((c &&& 0x3F) <<< 8) ||| ((c >>> 16) &&& 0xFF), else: link
      end

    answer2 = if done == 1 and owner == 0, do: (1 <<< 24) ||| (cur <<< 8) ||| rdata, else: answer

    {{start, link2 >>> 14, (link2 >>> 8) &&& 0x3F, link2 &&& 0xFF, answer2, seq_done},
     {busy2, owner2, seq_hold2, pend2, c, cn, cur2, link2, answer2}}
  end

  defhls reg_link({req, we, addr, wdata, _answer, _seq_done} :: {u1, u1, u6, u8, u25, u1}) :: {u1, u1, u6, u8},
         do: {req, we, addr, wdata}

  defhls reg_answer({_req, _we, _addr, _wdata, answer, _seq_done} :: {u1, u1, u6, u8, u25, u1}) :: u25, do: answer

  defhls reg_seq_done({_req, _we, _addr, _wdata, _answer, seq_done} :: {u1, u1, u6, u8, u25, u1}) :: u1, do: seq_done

  # reg_stat: rdata[7:0], done[8], the last RX CMD[23:16]
  defhls reg_status({issued, answered, rxcmd} :: {u16, u24, u8}) :: u32 do
    done = if answered >>> 8 == issued, do: 1, else: 0
    (answered &&& 0xFF) ||| (done <<< 8) ||| (rxcmd <<< 16)
  end

  # the CPU's transaction (xfer_cmd: kind[1:0], data1[2], endp[7:4], addr[14:8], len[25:16]; xfer_split and
  # xfer_off as they were then, in split): {occurs, {cmd, split, n}} runs as a register access does, kept from its
  # start; answered at the arbiter's cpu_done with {1, n, rx_len, flags, pid}. Outputs, registered: {cpu_start,
  # kind, addr, endp, data1, len, split, off, answer}
  defhls xfer_engine({{occ, {cmd, split, n}}, done, pid, flags, rx_len} :: {{u1, {u32, u32, u16}}, u1, u8, u6, u10},
                     {busy, pend, pcmd, psplit, pn, cur, kept, kept_split, answer} ::
                       {u1, u1, u32, u32, u16, u16, u32, u32, u41}) ::
           {{u1, u2, u7, u4, u1, u10, u23, u9, u41}, {u1, u1, u32, u32, u16, u16, u32, u32, u41}} do
    {nc, ns, nn} = if occ == 1, do: {cmd, split, n}, else: {pcmd, psplit, pn}
    start = if busy == 0 and (occ == 1 or pend == 1), do: 1, else: 0
    idle = if done == 1, do: 0, else: busy
    busy2 = if start == 1, do: 1, else: idle
    pend2 = if start == 1, do: 0, else: pend ||| occ
    {cur2, c, s} = if start == 1, do: {nn, nc, ns}, else: {cur, kept, kept_split}

    answer2 =
      if done == 1,
        do: (1 <<< 40) ||| (cur <<< 24) ||| (rx_len <<< 14) ||| (flags <<< 8) ||| pid,
        else: answer

    {{start, c &&& 3, (c >>> 8) &&& 0x7F, (c >>> 4) &&& 0xF, (c >>> 2) &&& 1, (c >>> 16) &&& 0x3FF, s &&& 0x7FFFFF,
      s >>> 23, answer2},
     {busy2, pend2, nc, ns, nn, cur2, c, s, answer2}}
  end

  defhls xfer_cmd({start, kind, addr, endp, data1, len, split, off, _answer} ::
                    {u1, u2, u7, u4, u1, u10, u23, u9, u41}) :: {u1, u2, u7, u4, u1, u10, u23, u9},
         do: {start, kind, addr, endp, data1, len, split, off}

  defhls xfer_answer({_start, _kind, _addr, _endp, _data1, _len, _split, _off, answer} ::
                       {u1, u2, u7, u4, u1, u10, u23, u9, u41}) :: u41,
         do: answer

  # xfer_stat: done[0], pid[15:8], flags[21:16], rx_len[31:22]
  defhls xfer_status({issued, answered} :: {u16, u40}) :: u32 do
    done = if answered >>> 24 == issued, do: 1, else: 0
    done ||| ((answered &&& 0xFF) <<< 8) ||| (((answered >>> 8) &&& 0x3F) <<< 16) |||
      (((answered >>> 14) &&& 0x3FF) <<< 22)
  end

  # the bus reset, the chirp's arming, the SOF on and off, its frame number, on the ULPI clock. Inputs: chirp_ctrl's
  # fields; {frame, n} of sof_frame; a write of sof_ctrl {occurs, {on, n}}, taken when no bus reset is under way; a
  # write of reset_cmd {occurs, {cmd, n}} (SE0's time [15:0], the time after the chirp [31:16], in us), run when no
  # bus reset is under way (one written meanwhile waits, the newest), answered at its end with {1, n}; seq_done of
  # the register access; f_valid, an SOF offered to the link or being sent. The phases: 0 idle, 1 SE0 asked for
  # (chirp armed) once no SOF is offered or sent (SOF is off from the start), 2 SE0 (chirp armed), 3 the chirp
  # disarmed, 4 high speed asked for; at its end SOF on and frame 0 loaded (SOF was off throughout). A frame the CPU
  # writes is loaded when no SOF is offered or sent (its bytes are the frame register's); one written during a bus
  # reset is replaced by its frame 0. Outputs: {chirp_arm, min_pairs, seg_len, sof_en, frame_load, frame_init,
  # seq_req, seq_addr, seq_wdata, resetting, answer}
  defhls bus_step({{arm, pairs, seg}, {frame, fnum}, {sof_occ, {sof_on, _sn}}, {rocc, {rcmd, rn}}, seq_done,
                   f_valid} ::
                    {{u1, u3, u16}, {u11, u16}, {u1, {u1, u16}}, {u1, {u32, u16}}, u1, u1},
                  {fsynced, flast, sof, phase, timer, tail, rpend, rpcmd, rpn, cur, answer} ::
                    {u1, u16, u1, u3, u24, u24, u1, u32, u16, u16, u17}) ::
           {{u1, u3, u16, u1, u1, u11, u1, u6, u8, u1, u17}, {u1, u16, u1, u3, u24, u24, u1, u32, u16, u16, u17}} do
    hs_done = if phase == 4 and seq_done == 1, do: 1, else: 0
    cpu_load = if (fsynced == 0 or fnum != flast) and f_valid == 0 and phase == 0, do: 1, else: 0
    {c, cn} = if rocc == 1, do: {rcmd, rn}, else: {rpcmd, rpn}
    begin = if phase == 0 and (rocc == 1 or rpend == 1), do: 1, else: 0
    # us to ULPI clocks (60 MHz)
    se0 = ((c &&& 0xFFFF) <<< 6) - ((c &&& 0xFFFF) <<< 2)
    hs_wait = ((c >>> 16) <<< 6) - ((c >>> 16) <<< 2)
    se0_go = if phase == 1 and f_valid == 0, do: 1, else: 0

    {phase2, timer2, tail2} =
      case phase do
        0 -> if begin == 1, do: {1, se0, hs_wait}, else: {0, timer, tail}
        1 -> if seq_done == 1, do: {2, timer, tail}, else: {1, timer, tail}
        2 -> if timer == 0, do: {3, tail, tail}, else: {2, timer - 1, tail}
        3 -> if timer == 0, do: {4, 0, tail}, else: {3, timer - 1, tail}
        _ -> if seq_done == 1, do: {0, 0, tail}, else: {4, 0, tail}
      end

    rpend2 = if begin == 1, do: 0, else: rpend ||| rocc
    cur2 = if begin == 1, do: cn, else: cur
    sof1 = if sof_occ == 1 and phase == 0, do: sof_on, else: sof
    sof2 = if begin == 1, do: 0, else: (if hs_done == 1, do: 1, else: sof1)
    answer2 = if hs_done == 1, do: (1 <<< 16) ||| cur, else: answer
    seq_arm = if phase == 1 or phase == 2, do: 1, else: 0
    seq_req = if se0_go == 1 or phase == 4, do: 1, else: 0
    seq_wdata = if phase == 4, do: 0x40, else: 0x50
    load = cpu_load ||| hs_done
    init = if hs_done == 1, do: 0, else: frame
    {fsynced2, flast2} = if cpu_load == 1 or hs_done == 1, do: {1, fnum}, else: {fsynced, flast}
    resetting = if begin == 1 or phase2 != 0, do: 1, else: 0

    {{arm ||| seq_arm, pairs, seg, sof2, load, init, seq_req, 0x04, seq_wdata, resetting, answer2},
     {fsynced2, flast2, sof2, phase2, timer2, tail2, rpend2, c, cn, cur2, answer2}}
  end

  defhls bus_outputs({arm, pairs, seg, sof, load, init, req, addr, wdata, resetting, _answer} ::
                       {u1, u3, u16, u1, u1, u11, u1, u6, u8, u1, u17}) ::
           {u1, u3, u16, u1, u1, u11, u1, u6, u8, u1},
         do: {arm, pairs, seg, sof, load, init, req, addr, wdata, resetting}

  defhls bus_answer({_arm, _pairs, _seg, _sof, _load, _init, _req, _addr, _wdata, _resetting, answer} ::
                      {u1, u3, u16, u1, u1, u11, u1, u6, u8, u1, u17}) :: u17,
         do: answer

  # reset_stat: done[0], the last reset_cmd written has finished
  defhls reset_status({issued, answered} :: {u16, u16}) :: u32, do: if(issued == answered, do: 1, else: 0)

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

  # the USB3300's RESET pin (the soft PHY's reset comes from its link)
  EHLS.USBHost.on_phy "ulpi" do
    definstance phy_reset, on: :fpga do
      input(:ctrl) |> output(:rst)
    end
  end

  definstance register_access, on: :fpga do
    clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

    issued = input(:reg_go) |> to_clocked(:sys) |> transform(0, &issue/2, output: :comb)

    access =
      {{input(:reg_cmd), issued}
       |> to_clocked(:sys)
       |> to_event(on: :change)
       |> cdc(:ulpi, mode: :fifo, buffer: 4, overflow: :drop)
       |> to_clocked(:ulpi, initial: 0),
       input(:reg_done, clock: :ulpi), input(:reg_rdata, clock: :ulpi), input(:seq_req, clock: :ulpi),
       input(:seq_addr, clock: :ulpi), input(:seq_wdata, clock: :ulpi), input(:resetting, clock: :ulpi)}
      |> to_clocked(:ulpi)
      |> transform({0, 0, 0, 0, 0, 0, 0, 0, 0}, &reg_engine/2)

    access |> reg_link() |> output([:reg_req, :reg_we, :reg_addr, :reg_wdata])
    access |> reg_seq_done() |> output(:seq_done)

    answered =
      access
      |> reg_answer()
      |> to_event(on: :change)
      |> cdc(:sys, mode: :fifo, buffer: 4, overflow: :drop)
      |> to_clocked(:sys, initial: 0)
      |> transform(0, &reg_answered/2, output: :comb)

    rxcmd = input(:rxcmd, clock: :ulpi) |> to_clocked(:ulpi) |> cdc(:sys, mode: :snapshot)
    {issued, answered, rxcmd} |> to_clocked(:sys) |> reg_status() |> output(:reg_stat)
  end

  definstance transaction, on: :fpga do
    clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

    issued = input(:xfer_go) |> to_clocked(:sys) |> transform(0, &issue/2, output: :comb)
    split =
      {input(:xfer_go), input(:xfer_split), input(:xfer_off)}
      |> to_clocked(:sys)
      |> transform(0, &latch_split/2, output: :comb)

    xfer =
      {{input(:xfer_cmd), split, issued}
       |> to_clocked(:sys)
       |> to_event(on: :change)
       |> cdc(:ulpi, mode: :fifo, buffer: 4, overflow: :drop)
       |> to_clocked(:ulpi, initial: 0),
       input(:cpu_done, clock: :ulpi), input(:x_pid, clock: :ulpi), input(:x_flags, clock: :ulpi),
       input(:x_rx_len, clock: :ulpi)}
      |> to_clocked(:ulpi)
      |> transform({0, 0, 0, 0, 0, 0, 0, 0, 0}, &xfer_engine/2)

    xfer |> xfer_cmd()
    |> output([:cpu_start, :cpu_kind, :cpu_addr, :cpu_endp, :cpu_data1, :cpu_len, :cpu_split, :cpu_off])

    answered =
      xfer
      |> xfer_answer()
      |> to_event(on: :change)
      |> cdc(:sys, mode: :fifo, buffer: 4, overflow: :drop)
      |> to_clocked(:sys, initial: 0)
      |> transform(0, &xfer_answered/2, output: :comb)

    {issued, answered} |> to_clocked(:sys) |> xfer_status() |> output(:xfer_stat)
  end

  definstance settings, on: :fpga do
    clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

    input(:bulk_ctrl) |> to_clocked(:sys) |> cdc(:ulpi, mode: :snapshot) |> bulk_fields()
    |> output([:bulk_en, :bulk_init_toggle, :bulk_endp, :bulk_addr, :bulk_nak_gap])
  end

  definstance bus_reset, on: :fpga do
    clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

    frames = input(:sof_go) |> to_clocked(:sys) |> transform(0, &issue/2, output: :comb)
    sofs = input(:sof_ctrl_go) |> to_clocked(:sys) |> transform(0, &issue/2, output: :comb)
    resets = input(:reset_go) |> to_clocked(:sys) |> transform(0, &issue/2, output: :comb)

    bus =
      {input(:chirp_ctrl) |> to_clocked(:sys) |> cdc(:ulpi, mode: :snapshot) |> chirp_fields(),
       {input(:sof_frame), frames} |> to_clocked(:sys) |> cdc(:ulpi, mode: :snapshot),
       {input(:sof_ctrl), sofs}
       |> to_clocked(:sys)
       |> to_event(on: :change)
       |> cdc(:ulpi, mode: :fifo, buffer: 4, overflow: :drop)
       |> to_clocked(:ulpi, initial: 0),
       {input(:reset_cmd), resets}
       |> to_clocked(:sys)
       |> to_event(on: :change)
       |> cdc(:ulpi, mode: :fifo, buffer: 4, overflow: :drop)
       |> to_clocked(:ulpi, initial: 0),
       input(:seq_done, clock: :ulpi), input(:f_valid, clock: :ulpi)}
      |> to_clocked(:ulpi)
      |> transform({0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}, &bus_step/2)

    bus |> bus_outputs()
    |> output([:chirp_arm, :chirp_min_pairs, :chirp_seg_len, :sof_en, :frame_load, :frame_init, :seq_req, :seq_addr,
               :seq_wdata, :resetting])

    answered =
      bus
      |> bus_answer()
      |> to_event(on: :change)
      |> cdc(:sys, mode: :fifo, buffer: 4, overflow: :drop)
      |> to_clocked(:sys, initial: 0)
      |> transform(0, &reset_answered/2, output: :comb)

    {resets, answered} |> to_clocked(:sys) |> reset_status() |> output(:reset_stat)
  end

  # the ULPI clock's cycles, counted from power-on (outside the domain's reset: the count goes on through it)
  # the microframe count: 7500 ULPI clocks (125 us) each, whether SOF runs or not
  # (32 bits: a turn is 6 days, past any pause of the CPU between two looks)
  defhls uframe_count(_tick :: u1, {cyc, n} :: {u13, u32}) :: {u32, {u13, u32}} do
    if cyc == 7499, do: {(n + 1) &&& 0xFFFFFFFF, {0, (n + 1) &&& 0xFFFFFFFF}}, else: {n, {cyc + 1, n}}
  end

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

    (1 :: u1) |> to_clocked(:ulpi) |> transform({0, 0}, &uframe_count/2, reset: false)
    |> cdc(:sys, mode: :snapshot) |> output(:uframe)
  end
end
