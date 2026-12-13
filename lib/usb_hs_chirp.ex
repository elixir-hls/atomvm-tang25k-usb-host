defmodule EHLS.USBHost.HSChirp do
  @moduledoc """
  The host side of the USB 2.0 high-speed detection handshake (§7.1.7.5) in elixir-hls, on the ULPI clock:
  one clocked `transform` whose state is the registers of the hand-written `usb_hs_chirp.v` it
  replaces (at the tag v0.2.0), with its ports.

  While the host drives reset (SE0) a high-speed device answers with chirp K (1-7 ms). The host must start
  its own K-J chirp sequence within 100 us after the device's chirp ends, and keep alternating K/J (each
  40-60 us) until 100-500 us before the end of reset; software polling is too coarse for the 100 us window,
  so the firing is done here.

    * `arm`: level from software. While 1, a device chirp K that lasted at least @k_min cycles and then
      ended fires the host chirp. Software drops it about 400 us before the end of reset; the chirp then
      stops after the current K-J pair;
    * `linestate`: LineState of the last RX CMD; K = 0b10. A single K is not trusted (the RX CMD
      LineState is wrong about once in 1449 samples, measured): it must last @k_min cycles (31 us);
    * `seg_len`: one K or J phase in bytes = ULPI clocks (the PHY holds NXT during the chirp), 3000 = 50 us;
    * `min_pairs`: at least this many K-J pairs are sent even if `arm` drops earlier.

  The chirp is a packet on the link's transmit port: TXCMD 0x40 (NOPID), then 0x00 (K) or 0xFF (J) bytes,
  ended by STP. The PHY must be in chirp mode (OpMode 10), where 0x00 = K and 0xFF = J on the line.

  `rst` clears the state machine, the K run and `k_seen`; the other registers (`fires`, `aborted`, the
  phase counters) keep their values: the state is outside the domain's reset (`reset: false`), the reset an
  input of the step.
  """
  use EHLS, blocks: [EHLS.USBHost]

  @idle 0
  @cmd 1
  @kj 2
  @wait 3
  # 31 us at 60 MHz
  @k_min 1860

  # s = {st, k_run, seg_cnt, phase_j, pairs, arm_d, fires, k_seen, aborted}
  defhls chirp({rst, arm, linestate, seg_len, min_pairs, tx_ack, tx_done, tx_abort} ::
                 {u1, u1, u2, u16, u3, u1, u1, u1},
               {st, k_run, seg_cnt, phase_j, pairs, arm_d, fires, k_seen, aborted} ::
                 {u2, u16, u16, u1, u3, u1, u8, u1, u1}) ::
          {{u1, u8, u1, u8, u1, u1, u1},
           {u2, u16, u16, u1, u3, u1, u8, u1, u1}} do
    seg_end = ((seg_cnt + 1) &&& 0xFFFF) == seg_len
    # pairs saturates at 7; the sum must not wrap (it did in hardware once, and the chirp never ended)
    last_pair = pairs + 1 >= min_pairs and arm == 0

    tx_valid = if st == @cmd or st == @kj, do: 1, else: 0

    tx_data =
      cond do
        st == @cmd -> 0x40
        phase_j == 1 -> 0xFF
        true -> 0
      end

    tx_last = if st == @kj and phase_j == 1 and seg_end and last_pair, do: 1, else: 0
    busy = if st != @idle, do: 1, else: 0
    out = {tx_valid, tx_data, tx_last, fires, k_seen, aborted, busy}

    next =
      if rst == 1 do
        {@idle, 0, seg_cnt, phase_j, pairs, arm, fires, 0, aborted}
      else
        # arm 0 -> 1 clears the flags; the state machine below may set them again
        {k_seen0, aborted0} = if arm == 1 and arm_d == 0, do: {0, 0}, else: {k_seen, aborted}

        cond do
          st == @idle and linestate == 2 ->
            k_run2 = if k_run != 0xFFFF, do: k_run + 1, else: k_run
            k_seen2 = if k_run >= @k_min, do: 1, else: k_seen0
            {@idle, k_run2, seg_cnt, phase_j, pairs, arm, fires, k_seen2, aborted0}

          st == @idle and arm == 1 and k_run >= @k_min ->
            # the device chirp K ended (the line left K after a long K): fire
            {@cmd, 0, 0, 0, 0, arm, (fires + 1) &&& 0xFF, k_seen0, aborted0}

          st == @idle ->
            {@idle, 0, seg_cnt, phase_j, pairs, arm, fires, k_seen0, aborted0}

          st == @cmd ->
            # the TXCMD taken, the data bytes follow
            {if(tx_ack == 1, do: @kj, else: @cmd), k_run, seg_cnt, phase_j, pairs, arm, fires, k_seen0, aborted0}

          st == @kj and tx_abort == 1 ->
            {@idle, k_run, seg_cnt, phase_j, pairs, arm, fires, k_seen0, 1}

          st == @kj and tx_ack == 1 and seg_end ->
            pairs2 = if phase_j == 1 and pairs != 7, do: pairs + 1, else: pairs
            st2 = if phase_j == 1 and last_pair, do: @wait, else: @kj
            {st2, k_run, 0, 1 - phase_j, pairs2, arm, fires, k_seen0, aborted0}

          st == @kj and tx_ack == 1 ->
            {@kj, k_run, (seg_cnt + 1) &&& 0xFFFF, phase_j, pairs, arm, fires, k_seen0, aborted0}

          st == @kj ->
            {@kj, k_run, seg_cnt, phase_j, pairs, arm, fires, k_seen0, aborted0}

          true ->
            # @wait: STP sent
            st2 = if tx_done == 1 or tx_abort == 1, do: @idle, else: @wait
            {st2, k_run, seg_cnt, phase_j, pairs, arm, fires, k_seen0, aborted0}
        end
      end

    {out, next}
  end

  # ---- the block in the package EHLS.USBHost (lib/hls_usb_host.ex), its ports the package's wires ----

  # the chirp's line of the mux's answers; the line state, the low bits of the last RX CMD
  defhls line0(w :: u3) :: u1, do: w &&& 1
  defhls linestate(rxcmd :: u8) :: u2, do: rxcmd &&& 3

  definstance hs_chirp, on: :fpga do
    clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

    {reset(:ulpi), input(:chirp_arm, clock: :ulpi), input(:rxcmd, clock: :ulpi) |> linestate(),
     input(:chirp_seg_len, clock: :ulpi), input(:chirp_min_pairs, clock: :ulpi),
     input(:s_ack, clock: :ulpi) |> line0(), input(:s_done, clock: :ulpi) |> line0(),
     input(:s_abort, clock: :ulpi) |> line0()}
    |> to_clocked(:ulpi)
    |> transform({0, 0, 0, 0, 0, 0, 0, 0, 0}, &chirp/2, output: :comb, reset: false)
    |> output([:c_valid, :c_data, :c_last, :chirp_fires, :chirp_k_seen, :chirp_aborted, :chirp_busy])
  end
end
