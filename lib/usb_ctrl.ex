defmodule EHLS.USBHost.Ctrl do
  @moduledoc """
  A control transfer on endpoint 0 as one step, `ctrl_step(input, state) :: {action, state}`: the
  retries and stages around the transaction engine, one event at a time (EHLS.USBHost.Driver runs it).

  The input is `{event, route}`. The event is `{ev, dir, addr, len, pid, flags, rx_len}`:

    * `ev` 1, a request: `dir` 1 IN (device to host) or 0 OUT, `addr`, `len` the data stage's bytes. The SETUP
      packet is in `tx_buf` at 0 and an OUT's data after it, at 8 (so `len` <= 504); an IN's data is gathered in
      `rx_buf` from 0;
    * `ev` 2, the engine's answer to the transaction asked for last: `pid`, `flags` (XF_*), `rx_len`;
    * `ev` 3, microframes passed: `len` of them (at least 1; 1 at each SOF, more from a CPU that looks now and
      then). The NAK limit (500 ms) is counted in them; a complete-split waiting for the next microframe goes out
      at this event.

  The route is the address's, a level the driver sets: `{mps0, hub, port, ls}` (`mps0` 0 = 64; `hub` 0 = no
  split: else a full- or low-speed device behind that high-speed hub's port, each transaction a start-split and
  complete-splits until the hub has the answer).

  The action is `{act, xact, reply}`: `act` 0 none, 1 the transaction `xact` = `{kind, addr, data1, len, off,
  split}` for the engine (kind 0 SETUP, 1 OUT, 2 IN, 3 PING; `off` its place in the buffers, `split` the
  xfer_split bits), 2 the transfer's end, `reply` = `{status, count, stage, last_pid, last_flags, naks, errors}`
  (status 0 done with `count` bytes, 1 errors (-EIO), 2 NAKs past the limit (-EAGAIN), 3 STALL (-EPIPE), 4 an
  unexpected answer (-EPROTO); the rest as `struct usb_ctrl_stats`, of the last try).

  As the C: each packet is asked again on NAK until 500 ms have passed since it was first asked, and after up
  to 3 errors in a row (timeout, CRC, receive or PID error, abort); a repeated IN packet (its DATA PID not the
  toggle's: our ACK was lost) is asked again, counted with the errors (3 in a row, without restarting the NAK
  limit; past them the packet failed as after errors); the status IN of an OUT is done on a zero-length DATA1
  only (anything else -EPROTO); an OUT answered NYET is followed by PINGs until ACK; a STALL in the
  data stage of an IN after some data ends it; after a STALL or errors the whole transfer is tried again, three
  times in all.
  """
  use EHLS, blocks: [EHLS.USBHost]

  @pid_ack 0xD2
  @pid_nak 0x5A
  @pid_stall 0x1E
  @pid_nyet 0x96
  @pid_data0 0xC3
  @pid_data1 0x4B
  @pid_err 0x3C

  # XF_TIMEOUT
  @xf_timeout 0x01
  # the flags retried as errors: all but XF_OVF
  @xf_errors 0x2F
  # 500 ms of microframes
  @nak_ticks 4000
  # complete-splits answered NYET before giving up, one a microframe (100 ms)
  @cs_tries 800
  @err_retries 3
  @ctrl_tries 3

  @st_eio 1
  @st_eagain 2
  @st_epipe 3
  @st_eproto 4

  # the transaction of the stage (1 SETUP, 2 data, 3 status, 4 PING), a complete-split when sc
  defhls xact_of({stage, dir, addr, len, done_n, toggle, sc, mps, hub, port, ls} ::
                   {u3, u1, u7, u16, u16, u1, u1, u7, u7, u7, u1}) :: {u2, u7, u1, u10, u9, u23} do
    left = len - done_n
    n = if left < mps, do: left, else: mps

    {kind, data1, xl, off} =
      case stage do
        1 -> {0, 0, 8, 0}
        2 -> if dir == 1, do: {2, toggle, 0, done_n}, else: {1, toggle, n, 8 + done_n}
        3 -> if dir == 1, do: {1, 1, 0, 0}, else: {2, 1, 0, 0}
        _ -> {3, 0, 0, 0}
      end

    xl2 = if sc == 1, do: 0, else: xl
    split = if hub == 0, do: 0, else: 1 ||| (sc <<< 1) ||| (hub <<< 4) ||| (port <<< 11) ||| (ls <<< 18)
    {kind, addr, data1, xl2, off &&& 0x1FF, split}
  end

  # state: {stage, dir, addr, len, done_n, toggle, deadline, errs, tries, sphase, cs_left, naks, errors, last_pid,
  # last_flags}; stage 0 idle; sphase 0 a start-split (or no split) asked, 1 a complete-split asked, 2 one waiting
  # for the next microframe
  defhls ctrl_step({{ev, rdir, raddr, rlen, pid, flags, rx_len}, {mps0, hub, port, ls}} ::
                     {{u2, u1, u7, u16, u8, u6, u10}, {u7, u7, u7, u1}},
                   {stage, dir, addr, len, done_n, toggle, deadline, errs, tries, sphase, cs_left, naks, errors,
                    last_pid, last_flags} ::
                     {u3, u1, u7, u16, u16, u1, u12, u3, u2, u2, u10, u16, u8, u8, u6}) ::
           {{u2, {u2, u7, u1, u10, u9, u23}, {u3, u16, u2, u8, u6, u16, u8}},
            {u3, u1, u7, u16, u16, u1, u12, u3, u2, u2, u10, u16, u8, u8, u6}} do
    mps = if mps0 == 0, do: 64, else: mps0
    split = if hub == 0, do: 0, else: 1

    # the answer of a transaction asked for
    answer = if ev == 2 and stage != 0 and sphase != 2, do: 1, else: 0
    # split: a start-split taken by the hub, a complete-split answered NYET
    ss_ack = if answer == 1 and split == 1 and sphase == 0 and flags == 0 and pid == @pid_ack, do: 1, else: 0
    cs_nyet = if answer == 1 and split == 1 and sphase == 1 and flags == 0 and pid == @pid_nyet, do: 1, else: 0
    cs_out = if cs_nyet == 1 and cs_left <= 1, do: 1, else: 0
    # the transaction's result (an ERR from the hub's TT, or complete-splits without end: a timeout)
    result = if answer == 1 and ss_ack == 0 and (cs_nyet == 0 or cs_out == 1), do: 1, else: 0
    rflags = if (sphase == 1 and pid == @pid_err) or cs_out == 1, do: flags ||| @xf_timeout, else: flags

    # the result as xact_retry has it: 1 again (the same packet), 2 failed, 3 taken; err its status
    is_err = if (rflags &&& @xf_errors) != 0, do: 1, else: 0
    errs2 = if result == 1 and is_err == 1, do: errs + 1, else: errs

    {retry, err1} =
      cond do
        result == 0 -> {0, 0}
        is_err == 1 -> if errs + 1 > @err_retries, do: {2, @st_eio}, else: {1, 0}
        pid == @pid_nak -> if deadline == 0, do: {2, @st_eagain}, else: {1, 0}
        pid == @pid_stall -> {2, @st_epipe}
        true -> {3, 0}
      end

    # a STALL in an IN's data stage after some data: its end (no ZLP after a full last packet)
    stall_end = if retry == 2 and err1 == @st_epipe and stage == 2 and dir == 1 and done_n > 0, do: 1, else: 0

    # taken: the stage's next {outcome, stage, done_n, toggle}; outcome 1 the same packet again (a new try), 2 the
    # next packet, 3 failed (err2), 4 done
    left = len - done_n
    n_out = if left < mps, do: left, else: mps
    expect = if toggle == 1, do: @pid_data1, else: @pid_data0
    rx_take = if rx_len < left, do: rx_len, else: left
    got2 = done_n + rx_take
    sent2 = done_n + n_out

    {outcome, stage2, done2, toggle2, err2} =
      cond do
        stall_end == 1 -> {2, 3, done_n, toggle, 0}
        retry != 3 -> {0, stage, done_n, toggle, err1}
        stage == 1 ->
          if pid == @pid_ack,
            do: {2, if(len == 0, do: 3, else: 2), 0, 1, 0},
            else: {3, stage, done_n, toggle, @st_eproto}

        stage == 2 and dir == 1 ->
          cond do
            # a repeat (our ACK lost), counted with the errors
            pid != expect and errs + 1 > @err_retries -> {3, stage, done_n, toggle, @st_eio}
            pid != expect -> {1, 2, done_n, toggle, 0}
            rx_len < mps or got2 >= len -> {2, 3, got2, bxor(toggle, 1), 0}
            true -> {2, 2, got2, bxor(toggle, 1), 0}
          end

        stage == 2 ->
          cond do
            pid != @pid_ack and pid != @pid_nyet -> {3, stage, done_n, toggle, @st_eproto}
            pid == @pid_nyet -> {2, 4, sent2, bxor(toggle, 1), 0}
            sent2 >= len -> {2, 3, sent2, bxor(toggle, 1), 0}
            true -> {2, 2, sent2, bxor(toggle, 1), 0}
          end

        stage == 4 ->
          cond do
            pid != @pid_ack -> {1, 4, done_n, toggle, 0}
            done_n >= len -> {2, 3, done_n, toggle, 0}
            true -> {2, 2, done_n, toggle, 0}
          end

        true ->
          ok = if dir == 1, do: pid == @pid_ack or pid == @pid_nyet, else: pid == @pid_data1 and rx_len == 0
          if ok, do: {4, 0, done_n, toggle, 0}, else: {3, stage, done_n, toggle, @st_eproto}
      end

    # failed: after a STALL or errors the whole transfer again, CTRL_TRIES in all
    # a repeat asks the same packet again without restarting its NAK limit and error count
    repeat = if outcome == 1 and stage == 2 and dir == 1, do: 1, else: 0
    failed = if (retry == 2 and stall_end == 0) or outcome == 3, do: 1, else: 0
    status = if retry == 2 and stall_end == 0, do: err1, else: err2
    again = if failed == 1 and (status == @st_eio or status == @st_epipe) and tries + 1 < @ctrl_tries, do: 1, else: 0
    give_up = if failed == 1 and again == 0, do: 1, else: 0

    naks2 = if result == 1 and is_err == 0 and pid == @pid_nak, do: (naks + 1) &&& 0xFFFF, else: naks
    errors2 = if result == 1 and is_err == 1, do: (errors + 1) &&& 0xFF, else: errors
    lp2 = if result == 1, do: pid, else: last_pid
    lf2 = if result == 1, do: rflags, else: last_flags
    deadline_t = if ev == 3, do: (if rlen >= deadline, do: 0, else: deadline - rlen), else: deadline
    cs_left2 = if cs_nyet == 1, do: cs_left - 1, else: cs_left

    # the next transaction: a request's SETUP, a try again of the transfer, the next packet, the same packet
    # (NAK, an error, a repeat), a complete-split (after a start-split's ACK, or at the microframe after a NYET)
    cs_tick = if ev == 3 and stage != 0 and sphase == 2, do: 1, else: 0

    {new_try, s_stage, s_dir, s_addr, s_len, s_done, s_toggle, s_tries} =
      cond do
        ev == 1 -> {1, 1, rdir, raddr, rlen, 0, 1, 0}
        again == 1 -> {1, 1, dir, addr, len, 0, 1, tries + 1}
        true -> {0, stage2, dir, addr, len, done2, toggle2, tries}
      end

    {act, sc, fresh} =
      cond do
        new_try == 1 -> {1, 0, 1}
        give_up == 1 or outcome == 4 -> {2, 0, 0}
        ss_ack == 1 or cs_tick == 1 -> {1, 1, 0}
        repeat == 1 -> {1, 0, 0}
        outcome == 1 or outcome == 2 -> {1, 0, 1}
        retry == 1 -> {1, 0, 0}
        true -> {0, 0, 0}
      end

    final_stage = if act == 2, do: 0, else: s_stage
    sphase2 =
      cond do
        act == 1 -> sc
        cs_nyet == 1 and cs_out == 0 -> 2
        true -> sphase
      end

    xact = xact_of({s_stage, s_dir, s_addr, s_len, s_done, s_toggle, sc, mps, hub, port, ls})
    reply_status = if outcome == 4, do: 0, else: status
    reply_stage = if stage == 4, do: 2, else: stage
    reply = {reply_status, s_done, reply_stage, lp2, lf2, naks2, errors2}

    # a new try clears the stats (as ctrl_*_once); a new packet restarts its NAK limit and error count
    errs_r = if repeat == 1, do: errs + 1, else: errs2
    {deadline3, errs3, cs3} = if fresh == 1, do: {@nak_ticks, 0, @cs_tries}, else: {deadline_t, errs_r, cs_left2}
    cs4 = if ss_ack == 1, do: @cs_tries, else: cs3
    {naks3, errors3, lp3, lf3} = if new_try == 1, do: {0, 0, 0, 0}, else: {naks2, errors2, lp2, lf2}

    {{act, xact, reply},
     {final_stage, s_dir, s_addr, s_len, s_done, s_toggle, deadline3, errs3, s_tries, sphase2, cs4, naks3, errors3,
      lp3, lf3}}
  end

  # ---- the whole transfer: the driver's waiting around ctrl_step ----
  #
  # ctrl_transfer(req, hw) runs a whole control transfer in the caller (on the board C, in the driver's C): the request
  # {dir, addr, len, mps0, hub, port, ls}, then a sample {xfer_stat, uframe, now} each round. xfer_loop takes them as
  # the driver's loop did:
  #
  #   * the first sample: uframe's base, the request through ctrl_step;
  #   * a transaction out: xfer_stat done (its done bit is the answer to the last xfer_cmd written): the microframes
  #     since the last sample with them (at most 0xFFFF; no action from them), then the answer; not done after 16
  #     samples and the time past the command's + 2 ms: -ETIMEDOUT (status 5) with the stage (4 as 2) and last PID;
  #   * waiting for a microframe (after a NYET): uframe moved: its microframes; else the time past the wait's start
  #     + 2 ms (no ULPI clock): -ETIMEDOUT as above.
  #
  # state: {ctrl_step's, route {mps0, hub, port, ls}, request {dir, addr, len}, phase, last uframe, deadline, samples
  # not done}; phase 0 idle, 1 asked, 2 a transaction out, 3 waiting for a microframe, 4 over

  defhls req_event({dir, addr, len, mps0, hub, port, ls} :: {u1, u7, u16, u7, u7, u7, u1}) ::
           {u1, {u1, u7, u16, u7, u7, u7, u1}, {u32, u32, u32}},
         do: {0, {dir, addr, len, mps0, hub, port, ls}, {0, 0, 0}}

  # the status and the microframe count read first, the time after them (as run/5 looked at the clock after a read)
  defhls sample_event({stat, uf, now} :: {u32, u32, u32}) :: {u1, {u1, u7, u16, u7, u7, u7, u1}, {u32, u32, u32}},
    do: {1, {0, 0, 0, 0, 0, 0, 0}, {now, stat, uf}}

  defhls xfer_loop({kind, {rdir, raddr, rlen, rmps0, rhub, rport, rls}, {now, stat, uf}} ::
                     {u1, {u1, u7, u16, u7, u7, u7, u1}, {u32, u32, u32}},
                   {{c0, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12, c13, c14}, {mps0, hub, port, ls},
                    {dir, addr, len}, phase, last, deadline, reads} ::
                     {{u3, u1, u7, u16, u16, u1, u12, u3, u2, u2, u10, u16, u8, u8, u6}, {u7, u7, u7, u1},
                      {u1, u7, u16}, u3, u32, u32, u5}) ::
           {{u2, {u2, u7, u1, u10, u9, u23}, {u3, u16, u2, u8, u6, u16, u8}},
            {{u3, u1, u7, u16, u16, u1, u12, u3, u2, u2, u10, u16, u8, u8, u6}, {u7, u7, u7, u1},
             {u1, u7, u16}, u3, u32, u32, u5}} do
    cst = {c0, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12, c13, c14}
    n0 = (uf - last) &&& 0xFFFFFFFF
    n = if n0 > 0xFFFF, do: 0xFFFF, else: n0
    late = if now != deadline and ((now - deadline) &&& 0xFFFFFFFF) < 0x80000000, do: 1, else: 0
    done = stat &&& 1
    out = if kind == 1 and phase == 2 and done == 1, do: 1, else: 0
    asked = if kind == 1 and phase == 1, do: 1, else: 0
    ticked = if kind == 1 and phase == 3 and n > 0, do: 1, else: 0

    # the microframes while a transaction ran, before its answer
    {_, cst1} =
      if out == 1 and n > 0,
        do: ctrl_step({{3, 0, 0, n, 0, 0, 0}, {mps0, hub, port, ls}}, cst),
        else: {{0, {0, 0, 0, 0, 0, 0}, {0, 0, 0, 0, 0, 0, 0}}, cst}

    answer = {2, 0, 0, 0, (stat >>> 8) &&& 0xFF, (stat >>> 16) &&& 0x3F, (stat >>> 22) &&& 0x3FF}

    {main, ev} =
      cond do
        asked == 1 -> {1, {1, dir, addr, len, 0, 0, 0}}
        out == 1 -> {1, answer}
        ticked == 1 -> {1, {3, 0, 0, n, 0, 0, 0}}
        true -> {0, {0, 0, 0, 0, 0, 0, 0}}
      end

    {{act, xact, reply}, cst2} =
      if main == 1,
        do: ctrl_step({ev, {mps0, hub, port, ls}}, cst1),
        else: {{0, {0, 0, 0, 0, 0, 0}, {0, 0, 0, 0, 0, 0, 0}}, cst1}

    timeout =
      if kind == 1 and
           ((phase == 2 and done == 0 and reads > 16 and late == 1) or (phase == 3 and n == 0 and late == 1)),
         do: 1,
         else: 0

    tstage = if c0 == 4, do: 2, else: c0

    action =
      cond do
        timeout == 1 -> {2, {0, 0, 0, 0, 0, 0}, {5, 0, tstage, c13, 0, 0, 0}}
        main == 1 and act != 0 -> {act, xact, reply}
        true -> {0, {0, 0, 0, 0, 0, 0}, {0, 0, 0, 0, 0, 0, 0}}
      end

    {phase2, deadline2, reads2} =
      cond do
        kind == 0 -> {1, deadline, 0}
        timeout == 1 -> {4, deadline, reads}
        # the engine's 2 ms from the first sample after the command (written after this round), as run/5 after its write
        main == 1 and act == 1 -> {2, deadline, 0}
        main == 1 and act == 0 -> {3, (now + 2) &&& 0xFFFFFFFF, 0}
        main == 1 -> {4, deadline, reads}
        phase == 2 and done == 0 and reads == 0 -> {2, (now + 2) &&& 0xFFFFFFFF, 1}
        phase == 2 and done == 0 -> {2, deadline, if(reads == 31, do: 31, else: reads + 1)}
        true -> {phase, deadline, reads}
      end

    last2 = if asked == 1 or out == 1 or ticked == 1, do: uf, else: last
    {route2, req2} =
      if kind == 0, do: {{rmps0, rhub, rport, rls}, {rdir, raddr, rlen}}, else: {{mps0, hub, port, ls}, {dir, addr, len}}

    {action, {cst2, route2, req2, phase2, last2, deadline2, reads2}}
  end

  # the transaction into xfer_split, xfer_off, xfer_cmd (kind[1:0], data1[2], addr[14:8], len[25:16]), in that order
  defhls xact_regs({_act, {kind, addr, data1, len, off, split}, _reply} ::
                     {u2, {u2, u7, u1, u10, u9, u23}, {u3, u16, u2, u8, u6, u16, u8}}) :: {u23, u9, u32},
    do: {split, off, kind ||| (data1 <<< 2) ||| (addr <<< 8) ||| (len <<< 16)}

  @loop_init {{0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}, {0, 0, 0, 0}, {0, 0, 0}, 0, 0, 0, 0}

  @doc """
  A control transfer, `ctrl_transfer({dir, addr, len, mps0, hub, port, ls}, hw)`: the SETUP packet (and an OUT's
  data) in `tx_buf` before, an IN's data in `rx_buf` after; answers ctrl_step's reply `{status, count, stage,
  last_pid, last_flags, naks, errors}`, status 5 a timeout (no answer of the engine, or no microframe, for 2 ms).
  `hw` reads and writes the package's registers (`EHLS.USBHost.HW`, or a test's model).

  Each round takes a sample through `xfer_loop` (the first round the request before it), writes the round's
  transactions into `xfer_split`, `xfer_off`, `xfer_cmd` and ends at the first reply. Plain recursion and matches
  only, so that in the driver's C the whole loop stays C.
  """
  def ctrl_transfer(req, hw) do
    {first, st} = xfer_loop(req_event(req), @loop_init)
    {second, st} = xfer_loop(sample_event(sample(hw)), st)
    write_xact(first, hw)
    write_xact(second, hw)

    case {first, second} do
      {{2, _, reply}, _} -> reply
      {_, {2, _, reply}} -> reply
      _ -> transfer_rounds(st, hw)
    end
  end

  defp transfer_rounds(st, hw) do
    {action, st} = xfer_loop(sample_event(sample(hw)), st)
    write_xact(action, hw)

    case action do
      {2, _, reply} -> reply
      _ -> transfer_rounds(st, hw)
    end
  end

  # xfer_stat and uframe read first, the time after them
  defp sample(hw) do
    stat = hw.read(:xfer_stat)
    uf = hw.read(:uframe)
    {stat, uf, hw.now_ms() &&& 0xFFFFFFFF}
  end

  defp write_xact({1, _, _} = action, hw) do
    {split, off, cmd} = xact_regs(action)
    hw.write(:xfer_split, split)
    hw.write(:xfer_off, off)
    hw.write(:xfer_cmd, cmd)
  end

  defp write_xact(_action, _hw), do: :ok
end
