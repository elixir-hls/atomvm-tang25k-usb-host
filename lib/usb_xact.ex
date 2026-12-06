defmodule EHLS.USBHost.Xact do
  @moduledoc """
  Runs one USB high-speed transaction, in elixir-hls on the ULPI clock: one clocked `transform` whose state
  is the registers of `usb_xact.v`, with its ports; the test bench compares the two cycle by cycle.

    * kind 0 SETUP: token SETUP, DATA0 + payload (`len` bytes from the TX buffer), wait for the handshake;
    * kind 1 OUT: token OUT, DATA0/1 + payload, wait for the handshake;
    * kind 2 IN: token IN, receive DATAx + payload into the RX buffer; CRC16 good -> ACK;
    * kind 3 PING: token PING, wait for the handshake.

  Split transactions (a full / low-speed device behind a high-speed hub, USB 2.0 §8.4.2.2, §11.17-11.21):
  with `split` bit 0 set a SPLIT token goes out first, `[TXCMD 0x48] [SC, hub addr] [S, port] [crc5, ET, E]`
  (CRC5 over the 19 field bits), `split = {nohs[22], et[21:20], e[19], s[18], port[17:11], hub[10:4], sc[1],
  en[0]}`. A start-split (sc 0): SETUP / OUT send their data, IN only the token; the hub answers ACK / NAK
  (nohs = 1, isochronous OUT: no handshake, done after the data). A complete-split (sc 1): SETUP / OUT send
  no data; IN takes the data packet without an ACK (the hub already ACKed the device).

  Software decides the sequence (control transfer stages, retries on NAK, data toggles); everything with a
  deadline is here: CRC5 / CRC16, the handshake within the bus turnaround, the response timeout, and keeping
  the transaction inside one microframe (it starts only between @guard_lo and @guard_hi ULPI clocks after the
  SOF).

  Packets on ULPI: TXCMD = 0x40 | PID[3:0], then the bytes; token `{endp[0], addr}, {crc5, endp[3:1]}`, data
  `payload, crc16 lo, crc16 hi`. CRC16: poly 0x8005 reflected (0xA001), init 0xFFFF, sent inverted, low
  byte first; over payload + received CRC it leaves 0xB001.

  The TX buffer is read synchronously: `buf_tx_raddr` looks ahead on `tx_ack` (combinational, as the
  transmit outputs), the byte comes back in `buf_tx_rbyte` in the next cycle. Result (valid at `done`):
  `pid` = the received PID (0 on timeout), `rx_len` = payload bytes received (IN), `flags` = {pid_err,
  overflow, rx_err, crc_err, abort, timeout}.

  `rst` puts the state machine back to idle and drops the `done` / `buf_rx_we` pulses; the other registers
  keep their values: the state is outside the domain's reset (`reset: false`), the reset an input of the step.
  """
  use EHLS, blocks: [EHLS.USBHost]

  @k_setup 0
  @k_out 1
  @k_in 2

  @s_idle 0
  @s_waitslot 1
  @s_tok 2
  @s_data 3
  @s_waitrx 4
  @s_ack 5
  @s_fin 6
  @s_split 7

  @f_timeout 1
  @f_abort 2
  @f_crc 4
  @f_rxerr 8
  @f_ovf 16
  @f_piderr 32

  # ULPI clocks from the end of our packet to the start of RX
  @timeout 400
  # the earliest start after the SOF (the SOF is on the wire) and the latest (512 B IN + margin)
  @guard_lo 64
  @guard_hi 6000

  # ---- CRCs ----

  # one bit of the CRC5 shift register (x^5 + x^2 + 1)
  defhls crc5_bit(c :: u5, d :: u1) :: u5 do
    fb = bxor((c >>> 4) &&& 1, d)
    shifted = (c <<< 1) &&& 0x1F
    if fb == 1, do: bxor(shifted, 0x05), else: shifted
  end

  # the CRC register as sent: bit-reversed and inverted
  defhls crc5_out(c :: u5) :: u5 do
    reversed =
      ((c &&& 1) <<< 4) ||| (((c >>> 1) &&& 1) <<< 3) ||| (((c >>> 2) &&& 1) <<< 2) |||
        (((c >>> 3) &&& 1) <<< 1) ||| ((c >>> 4) &&& 1)

    bxor(reversed, 0x1F)
  end

  # CRC5 of the 11 token bits, LSB first, from seed c
  defhls crc5_11(c :: u5, d :: u11) :: u5 do
    c = crc5_bit(c, d &&& 1)
    c = crc5_bit(c, (d >>> 1) &&& 1)
    c = crc5_bit(c, (d >>> 2) &&& 1)
    c = crc5_bit(c, (d >>> 3) &&& 1)
    c = crc5_bit(c, (d >>> 4) &&& 1)
    c = crc5_bit(c, (d >>> 5) &&& 1)
    c = crc5_bit(c, (d >>> 6) &&& 1)
    c = crc5_bit(c, (d >>> 7) &&& 1)
    c = crc5_bit(c, (d >>> 8) &&& 1)
    c = crc5_bit(c, (d >>> 9) &&& 1)
    crc5_bit(c, (d >>> 10) &&& 1)
  end

  # CRC5 of the 19 SPLIT token bits: the low 11, then the high 8
  defhls crc5_19(d :: u19) :: u5 do
    c = crc5_11(0x1F, d &&& 0x7FF)
    c = crc5_bit(c, (d >>> 11) &&& 1)
    c = crc5_bit(c, (d >>> 12) &&& 1)
    c = crc5_bit(c, (d >>> 13) &&& 1)
    c = crc5_bit(c, (d >>> 14) &&& 1)
    c = crc5_bit(c, (d >>> 15) &&& 1)
    c = crc5_bit(c, (d >>> 16) &&& 1)
    c = crc5_bit(c, (d >>> 17) &&& 1)
    crc5_out(crc5_bit(c, (d >>> 18) &&& 1))
  end

  defhls crc16_bit(r :: u16) :: u16 do
    if (r &&& 1) == 1, do: bxor(r >>> 1, 0xA001), else: r >>> 1
  end

  # the CRC16 register after one more byte
  defhls crc16_byte(c :: u16, b :: u8) :: u16 do
    r = bxor(c, b)
    r = crc16_bit(r)
    r = crc16_bit(r)
    r = crc16_bit(r)
    r = crc16_bit(r)
    r = crc16_bit(r)
    r = crc16_bit(r)
    r = crc16_bit(r)
    crc16_bit(r)
  end

  # the SPLIT token's 19 field bits {et, e, s, port, sc, hub} from the split fields
  defhls split_bits(sp :: u23) :: u19 do
    (((sp >>> 18) &&& 0xF) <<< 15) ||| (((sp >>> 11) &&& 0x7F) <<< 8) ||| (((sp >>> 1) &&& 1) <<< 7) |||
      ((sp >>> 4) &&& 0x7F)
  end

  defhls token_pid(k :: u2) :: u8 do
    cond do
      k == 0 -> 0x2D
      k == 1 -> 0xE1
      k == 2 -> 0x69
      true -> 0xB4
    end
  end

  # ---- the step ----
  # cmd = {start, kind, addr, endp, data1, len, split}; tx = {tx_ack, tx_done, tx_abort}
  # rx = {rx_active, rx_valid, rx_data, rx_end, rx_err}
  # t = {st, k, a, e, d1, n, sp}: the transaction; x = {tidx, didx, crc, sent_last}: what is sent
  # r = {tmo, rx_seen, rx_n, rx_crc}: what is received; o = {buf_rx_we, buf_rx_waddr, buf_rx_wbyte, done,
  # pid, rx_len, flags, count}: the registered outputs
  defhls xact({rst, cmd, sof_en, uf_timer, tx, rx, rbyte} ::
                {u1, {u1, u2, u7, u4, u1, u10, u23}, u1, u16, {u1, u1, u1}, {u1, u1, u8, u1, u1}, u8},
              {t, x, r, o} ::
                {{u3, u2, u7, u4, u1, u10, u23}, {u2, u10, u16, u1}, {u12, u1, u11, u16},
                 {u1, u9, u8, u1, u8, u10, u6, u16}}) ::
          {{u1, u8, u1, u9, u1, u1, u9, u8, u1, u8, u10, u6, u16},
           {{u3, u2, u7, u4, u1, u10, u23}, {u2, u10, u16, u1}, {u12, u1, u11, u16},
            {u1, u9, u8, u1, u8, u10, u6, u16}}} do
    {start, kind, addr, endp, data1, len, split} = cmd
    {tx_ack, tx_done, tx_abort} = tx
    {rx_active, rx_valid, rx_data, rx_end, rx_err} = rx
    {st, k, a, e, d1, n, sp} = t
    {tidx, didx, crc, sent_last} = x
    {tmo, rx_seen, rx_n, rx_crc} = r
    {we, waddr, wbyte, done, pid, rx_len, flags, count} = o

    sp_en = sp &&& 1
    sp_sc = (sp >>> 1) &&& 1
    sp_nohs = (sp >>> 22) &&& 1
    sp_bits = split_bits(sp)

    # ---- what goes out now, from the registers ----
    in_split = st == @s_split and sent_last == 0
    in_tok = st == @s_tok and sent_last == 0
    in_data = st == @s_data and sent_last == 0
    in_ack = st == @s_ack and sent_last == 0
    tx_valid = if in_split or in_tok or in_data or in_ack, do: 1, else: 0
    crc_out = bxor(crc, 0xFFFF)

    {tx_data, tx_last} =
      cond do
        in_split ->
          cond do
            tidx == 0 -> {0x48, 0}
            tidx == 1 -> {sp_bits &&& 0xFF, 0}
            tidx == 2 -> {(sp_bits >>> 8) &&& 0xFF, 0}
            true -> {(crc5_19(sp_bits) <<< 3) ||| (sp_bits >>> 16), 1}
          end

        in_tok ->
          cond do
            tidx == 0 -> {0x40 ||| (token_pid(k) &&& 0xF), 0}
            tidx == 1 -> {((e &&& 1) <<< 7) ||| a, 0}
            true -> {(crc5_out(crc5_11(0x1F, (e <<< 7) ||| a)) <<< 3) ||| (e >>> 1), if(tidx == 2, do: 1, else: 0)}
          end

        in_data ->
          last = if didx == n + 2, do: 1, else: 0

          cond do
            didx == 0 -> {if(d1 == 1, do: 0x4B, else: 0x43), last}
            didx <= n -> {rbyte, last}
            didx == n + 1 -> {crc_out &&& 0xFF, last}
            true -> {crc_out >>> 8, last}
          end

        in_ack ->
          {0x42, 1}

        true ->
          {0, 0}
      end

    # the payload byte shown in the next cycle (synchronous buffer read, look-ahead on tx_ack)
    didx_next = if in_data and tx_ack == 1, do: (didx + 1) &&& 0x3FF, else: didx
    buf_tx_raddr = (didx_next + 0x1FF) &&& 0x1FF
    busy = if st != @s_idle, do: 1, else: 0

    out = {tx_valid, tx_data, tx_last, buf_tx_raddr, busy, we, waddr, wbyte, done, pid, rx_len, flags, count}

    # ---- the next registers (usb_xact.v's always block, the later assignment winning) ----
    # the pulses drop every cycle
    o0 = {0, waddr, wbyte, 0, pid, rx_len, flags, count}
    slot_ok = sof_en == 0 or (uf_timer >= @guard_lo and uf_timer < @guard_hi)
    pid_ok = rx_n != 0 and pid >>> 4 == bxor(pid &&& 0xF, 0xF)
    is_data = pid == 0xC3 or pid == 0x4B or pid == 0x87 or pid == 0x0F
    r_new = {0, 0, 0, 0xFFFF}
    fin = {@s_fin, k, a, e, d1, n, sp}
    aborted = {0, waddr, wbyte, 0, pid, rx_len, flags ||| @f_abort, count}

    next =
      cond do
        rst == 1 ->
          {{@s_idle, k, a, e, d1, n, sp}, x, r, o0}

        st == @s_idle and start == 1 ->
          n2 = if len > 512, do: 512, else: len
          {{@s_waitslot, kind, addr, endp, data1, n2, split}, x, r, {0, waddr, wbyte, 0, 0, 0, 0, count}}

        st == @s_idle ->
          {t, x, r, o0}

        st == @s_waitslot and slot_ok ->
          {{if(sp_en == 1, do: @s_split, else: @s_tok), k, a, e, d1, n, sp}, {0, didx, crc, 0}, r, o0}

        st == @s_waitslot ->
          {t, x, r, o0}

        st == @s_split or st == @s_tok ->
          last_idx = if st == @s_split, do: 3, else: 2

          {tidx1, sent1} =
            if tx_ack == 1,
              do: {(tidx + 1) &&& 3, if(tidx == last_idx, do: 1, else: sent_last)},
              else: {tidx, sent_last}

          cond do
            tx_abort == 1 ->
              {fin, {tidx1, didx, crc, sent1}, r, aborted}

            tx_done == 1 and st == @s_split ->
              {{@s_tok, k, a, e, d1, n, sp}, {0, didx, crc, 0}, r, o0}

            tx_done == 1 and (k == @k_setup or k == @k_out) and not (sp_en == 1 and sp_sc == 1) ->
              {{@s_data, k, a, e, d1, n, sp}, {tidx1, 0, 0xFFFF, 0}, r, o0}

            tx_done == 1 ->
              {{@s_waitrx, k, a, e, d1, n, sp}, {tidx1, didx, crc, 0}, r_new, o0}

            true ->
              {t, {tidx1, didx, crc, sent1}, r, o0}
          end

        st == @s_data ->
          {didx1, crc1, sent1} =
            if tx_ack == 1 do
              crc1 = if didx >= 1 and didx <= n, do: crc16_byte(crc, rbyte), else: crc
              {(didx + 1) &&& 0x3FF, crc1, if(didx == n + 2, do: 1, else: sent_last)}
            else
              {didx, crc, sent_last}
            end

          cond do
            tx_abort == 1 ->
              {fin, {tidx, didx1, crc1, sent1}, r, aborted}

            tx_done == 1 ->
              # isochronous: no handshake
              st2 = if sp_en == 1 and sp_nohs == 1, do: @s_fin, else: @s_waitrx
              {{st2, k, a, e, d1, n, sp}, {tidx, didx1, crc1, 0}, r_new, o0}

            true ->
              {t, {tidx, didx1, crc1, sent1}, r, o0}
          end

        st == @s_waitrx ->
          # a handshake (SETUP / OUT / PING) or a data packet (IN)
          seen1 = if rx_active == 1 or rx_valid == 1, do: 1, else: rx_seen
          quiet = rx_seen == 0 and rx_active == 0 and rx_valid == 0
          tmo1 = if quiet, do: (tmo + 1) &&& 0xFFF, else: tmo
          timed_out = quiet and tmo == @timeout
          st1 = if timed_out, do: @s_fin, else: @s_waitrx
          flags1 = if timed_out, do: flags ||| @f_timeout, else: flags

          {rx_n1, pid1, rx_crc1, we1, waddr1, wbyte1, flags2} =
            cond do
              rx_valid == 1 and rx_n == 0 ->
                {1, rx_data, rx_crc, 0, waddr, wbyte, flags1}

              rx_valid == 1 and rx_n <= 512 ->
                {(rx_n + 1) &&& 0x7FF, pid, crc16_byte(rx_crc, rx_data), 1, (rx_n + 0x1FF) &&& 0x1FF, rx_data,
                 flags1}

              rx_valid == 1 and rx_n > 514 ->
                {(rx_n + 1) &&& 0x7FF, pid, crc16_byte(rx_crc, rx_data), 0, waddr, wbyte, flags1 ||| @f_ovf}

              rx_valid == 1 ->
                {(rx_n + 1) &&& 0x7FF, pid, crc16_byte(rx_crc, rx_data), 0, waddr, wbyte, flags1}

              true ->
                {rx_n, pid, rx_crc, 0, waddr, wbyte, flags1}
            end

          {st3, sent3, rx_len3, flags3} =
            if rx_end == 1 do
              flags_e = if rx_err == 1, do: flags2 ||| @f_rxerr, else: flags2

              if k == @k_in do
                rx_len_e = if rx_n >= 3, do: (rx_n - 3) &&& 0x3FF, else: 0

                cond do
                  not pid_ok ->
                    {@s_fin, sent_last, rx_len_e, flags_e ||| @f_piderr}

                  is_data and (rx_n < 3 or rx_crc != 0xB001 or rx_err == 1) ->
                    # no ACK: the device will resend
                    {@s_fin, sent_last, rx_len_e, flags_e ||| @f_crc}

                  is_data and not (sp_en == 1 and sp_sc == 1) ->
                    {@s_ack, 0, rx_len_e, flags_e}

                  true ->
                    # (complete-split: no ACK to the hub)
                    {@s_fin, sent_last, rx_len_e, flags_e}
                end
              else
                piderr = not pid_ok or rx_n != 1
                {@s_fin, sent_last, rx_len, if(piderr, do: flags_e ||| @f_piderr, else: flags_e)}
              end
            else
              {st1, sent_last, rx_len, flags2}
            end

          {{st3, k, a, e, d1, n, sp}, {tidx, didx, crc, sent3}, {tmo1, seen1, rx_n1, rx_crc1},
           {we1, waddr1, wbyte1, 0, pid1, rx_len3, flags3, count}}

        st == @s_ack ->
          sent1 = if tx_ack == 1, do: 1, else: sent_last

          cond do
            tx_abort == 1 -> {fin, {tidx, didx, crc, sent1}, r, aborted}
            tx_done == 1 -> {fin, {tidx, didx, crc, sent1}, r, o0}
            true -> {t, {tidx, didx, crc, sent1}, r, o0}
          end

        true ->
          # @s_fin
          {{@s_idle, k, a, e, d1, n, sp}, x, r, {0, waddr, wbyte, 1, pid, rx_len, flags, (count + 1) &&& 0xFFFF}}
      end

    {out, next}
  end

  # ---- the block in the package EHLS.USBHost (lib/hls_usb_host.ex), its ports the package's wires ----

  # the transactions' line of the mux's answers
  defhls line2(w :: u3) :: u1, do: (w >>> 2) &&& 1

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
                 &xact/2, output: :comb, reset: false)
    |> output([:x_valid, :x_data, :x_last, :buf_tx_raddr, :x_busy, :x_rx_we, :rx_waddr, :rx_wbyte,
               :x_done, :x_pid, :x_rx_len, :x_flags, :x_count])
  end
end
