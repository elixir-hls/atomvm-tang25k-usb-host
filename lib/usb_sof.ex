defmodule EHLS.USBHost.SOF do
  @moduledoc """
  The high-speed SOF generator in elixir-hls (one SOF per 125 us microframe), on the ULPI clock: one clocked
  `transform` whose state is the generator's registers. The ports of `usb_sof.v`; the test bench compares
  the two cycle by cycle.

  SOF token on ULPI: TXCMD 0x45 (TX CMD 01 + PID 0101), then two bytes, `frame[7:0]` and
  `{crc5, frame[10:8]}` (the PHY makes the PID byte from the TXCMD). The frame number counts USB frames: it
  advances every 8 microframes (USB 2.0 §8.4.3.1). CRC5 = x^5 + x^2 + 1 over the 11 frame bits, LSB first,
  seed 11111, sent inverted (§8.3.5.1).

    * `en`: level. The first SOF goes out right away on 0 -> 1 (after reset the host must start SOFs
      immediately, or a HS device suspends after 3 ms of idle);
    * `frame_load`: pulse, sets the frame number to `frame_init` (and the microframe to 0);
    * `uframe_cyc`: the microframe in ULPI clocks (7500 = 125 us at 60 MHz);
    * `sof_pulse`: one cycle when an SOF has been requested (for the transaction scheduler).

  `en` low stops new SOFs; one already offered to the link or being sent is finished first (a TXCMD on the bus
  must end with its packet). `rst` clears what is being sent and the microframe timer; the frame number and the
  counters keep their values: the state is outside the domain's reset (`reset: false`), the reset is an
  input of the step.
  """
  use EHLS, blocks: [EHLS.USBHost]

  # one bit of the CRC5 shift register (x^5 + x^2 + 1)
  defhls crc_bit(c :: u5, d :: u1) :: u5 do
    fb = bxor((c >>> 4) &&& 1, d)
    shifted = (c <<< 1) &&& 0x1F
    if fb == 1, do: bxor(shifted, 0x05), else: shifted
  end

  # the CRC5 of the 11 frame bits, LSB first, sent bit-reversed and inverted
  defhls crc5(frame :: u11) :: u5 do
    c = crc_bit(0x1F, frame &&& 1)
    c = crc_bit(c, (frame >>> 1) &&& 1)
    c = crc_bit(c, (frame >>> 2) &&& 1)
    c = crc_bit(c, (frame >>> 3) &&& 1)
    c = crc_bit(c, (frame >>> 4) &&& 1)
    c = crc_bit(c, (frame >>> 5) &&& 1)
    c = crc_bit(c, (frame >>> 6) &&& 1)
    c = crc_bit(c, (frame >>> 7) &&& 1)
    c = crc_bit(c, (frame >>> 8) &&& 1)
    c = crc_bit(c, (frame >>> 9) &&& 1)
    c = crc_bit(c, (frame >>> 10) &&& 1)

    reversed =
      ((c &&& 1) <<< 4) ||| (((c >>> 1) &&& 1) <<< 3) ||| (((c >>> 2) &&& 1) <<< 2) |||
        (((c >>> 3) &&& 1) <<< 1) ||| ((c >>> 4) &&& 1)

    bxor(reversed, 0x1F)
  end

  # s = {frame, uframe, sof_pulse, uf_timer, sent, missed, pend, active, idx, en_d}
  defhls sof({rst, en, frame_load, frame_init, uframe_cyc, tx_ack, tx_done, tx_abort} ::
               {u1, u1, u1, u11, u16, u1, u1, u1},
             {frame, uframe, sof_pulse, uf_timer, sent, missed, pend, active, idx, en_d} ::
               {u11, u3, u1, u16, u16, u16, u1, u1, u2, u1}) ::
          {{u1, u8, u1, u11, u3, u1, u16, u16, u16},
           {u11, u3, u1, u16, u16, u16, u1, u1, u2, u1}} do
    # what goes out now, from the registers
    tx_valid = pend ||| active

    tx_data =
      cond do
        idx == 0 -> 0x45
        idx == 1 -> frame &&& 0xFF
        true -> (crc5(frame) <<< 3) ||| (frame >>> 8)
      end

    tx_last = if idx == 2, do: 1, else: 0
    out = {tx_valid, tx_data, tx_last, frame, uframe, sof_pulse, uf_timer, sent, missed}

    # the next registers (usb_sof.v's always block, the later assignment winning)
    {loaded_frame, loaded_uframe} = if frame_load == 1, do: {frame_init, 0}, else: {frame, uframe}

    next =
      # en low: no new SOF, but one offered to the link (pend) or being sent (active) is finished (a TXCMD on the
      # bus must end with its packet)
      if rst == 1 or (en == 0 and pend == 0 and active == 0) do
        {loaded_frame, loaded_uframe, 0, 0, sent, missed, 0, 0, 0, en}
      else
        # the microframe timer; the first SOF right after enable
        boundary = en == 1 and (en_d == 0 or ((uf_timer + 1) &&& 0xFFFF) == uframe_cyc)

        {frame2, uframe2, pulse2, timer2, missed2, pend2} =
          if boundary do
            {f, u} =
              # a load on this edge wins over the advance
              if en_d == 1 and frame_load == 0 do
                {if(uframe == 7, do: (frame + 1) &&& 0x7FF, else: loaded_frame), (uframe + 1) &&& 7}
              else
                {loaded_frame, loaded_uframe}
              end

            if pend == 1 or active == 1,
              do: {f, u, 0, 0, (missed + 1) &&& 0xFFFF, pend},
              else: {f, u, 1, 0, missed, 1}
          else
            {loaded_frame, loaded_uframe, 0, (uf_timer + 1) &&& 0xFFFF, missed, pend}
          end

        {pend3, active3, idx3} = if tx_ack == 1, do: {0, 1, (idx + 1) &&& 3}, else: {pend2, active, idx}

        {pend4, active4, idx4, sent4} =
          if active == 1 and (tx_done == 1 or tx_abort == 1) do
            if tx_done == 1, do: {pend3, 0, 0, (sent + 1) &&& 0xFFFF}, else: {en, 0, 0, sent}
          else
            {pend3, active3, idx3, sent}
          end

        {frame2, uframe2, pulse2, timer2, sent4, missed2, pend4, active4, idx4, en}
      end

    {out, next}
  end

  # ---- the block in the package EHLS.USBHost (lib/hls_usb_host.ex), its ports the package's wires ----

  # the SOF generator's line of the mux's answers
  defhls line1(w :: u3) :: u1, do: (w >>> 1) &&& 1

  definstance sof, on: :fpga do
    clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

    # a microframe, 125 us, is 7500 ULPI clocks
    {reset(:ulpi), input(:sof_en, clock: :ulpi), input(:frame_load, clock: :ulpi),
     input(:frame_init, clock: :ulpi), 7500 :: u16,
     input(:s_ack, clock: :ulpi) |> line1(), input(:s_done, clock: :ulpi) |> line1(),
     input(:s_abort, clock: :ulpi) |> line1()}
    |> to_clocked(:ulpi)
    |> transform({0, 0, 0, 0, 0, 0, 0, 0, 0, 0}, &sof/2, output: :comb, reset: false)
    |> output([:f_valid, :f_data, :f_last, :sof_frame_u, :sof_uframe, :sof_pulse, :uf_timer, :sof_sent,
               :sof_missed])
  end
end
