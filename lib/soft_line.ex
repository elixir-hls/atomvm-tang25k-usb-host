# SPDX-License-Identifier: BSL-1.0
# Copyright Kenta Ida 2026.
# Distributed under the Boost Software License, Version 1.0.
#    (See gateware/rtl/softphy/LICENSE_1_0.txt or copy at https://www.boost.org/LICENSE_1_0.txt)
# After UsbPhy (usb_phy.sv, usb_phy_rx.sv, usb_phy_tx.sv of ciniml/fpga_samples, as in this package at v0.3.0).
defmodule EHLS.USBHost.SoftLine do
  @moduledoc """
  The soft PHY's line coding (`phy: "soft"`), on the PHY's 60 MHz clock: the UTMI of `EHLS.USBHost.UTMILink` on one
  side, 8 line samples per clock (480 Msps) on the other, `EHLS.USBHost.SoftFront` in between and the pins. After the
  author's UsbPhy (`usb_phy.sv`, `usb_phy_rx.sv`, `usb_phy_tx.sv` of ciniml/fpga_samples, the smaller transmitter of
  pmod-usb-host; at the tag v0.3.0), cycle for cycle. HS (480 Mbps), FS (12 Mbps) and LS (1.5 Mbps).

  Receive. HS: 8 line bits a clock (none on a clock the front end had none), J / K from the differential receiver,
  SE0 from the comparators. FS / LS: one sample a clock, through a two-sample glitch filter, and a bit taken in the
  middle of each bit time (a counter restarted at every transition: 5 clocks a bit FS, 40 LS). The bits then go
  through `rx_bit/2`, one at a time: NRZI (a bit is 1 when the level did not change), the SYNC (6 zeros and a one
  HS, 3 FS / LS: hubs may shorten a SYNC), stuffed zeros removed after six ones, bytes LSB first, and the end of the
  packet: SE0 FS / LS, the intentional stuff error HS (a stuff error elsewhere, or an SE0 not on a byte boundary, is
  RxError). After a HS packet and after our own transmission the next 2 words are ignored (the line rings down to
  SE0 for 10-20 ns after a driver turns off), and a HS packet that brings no bits for 24 clocks is abandoned with
  RxError.

  Transmit: TxValid starts a packet: the SYNC (8 bits FS / LS, 32 HS), then a byte whenever TxReady, each NRZI
  coded with a stuffed zero after six ones (`tx_byte/3`, 8..10 line bits), queued and sent 8 a clock HS or one
  every 5 / 40 clocks FS / LS; TxValid low queues the EOP (HS: 0 and seven ones without stuffing, FS / LS: SE0 SE0 J).
  OpMode RAW sends the bytes as line levels (the chirp), OpMode non-driving never drives. A packet starts only
  once the inter-packet gap after a received one is over.
  """
  use EHLS, blocks: [EHLS.USBHost]
  require EHLS.USBHost

  # transmitter states
  @idle 0
  @sync 1
  @data 2
  @raw 3
  @drain 4

  defhls(bit(x :: u8, i :: u3) :: u1, do: x >>> i &&& 1)

  # ---- receive: the line view ----
  # input {rst, tx_oe, xcvr, termsel, dp, dn, dd, dd_valid}; state {s_prev, ls_filt, phase, fe_j, fe_se0, fe_n,
  # fe_hs, linestate}: the bits for the decoder (fe_n of them, fe_j their levels, 1 = J) and LineState
  defhls rx_line(
           {rst, tx_oe, xcvr, termsel, dp, dn, dd, dd_valid} :: {u1, u1, u2, u1, u8, u8, u8, u1},
           {s_prev, ls_filt, phase, fe_j, fe_se0, _fe_n, _fe_hs, linestate} ::
             {u2, u2, u6, u8, u8, u4, u1, u2}
         ) ::
           {u2, u2, u6, u8, u8, u4, u1, u2} do
    hs = if xcvr == 0 and termsel == 0, do: 1, else: 0
    ls = xcvr == 2
    s_raw = (dn &&& 1) <<< 1 ||| (dp &&& 1)

    cond do
      rst == 1 ->
        {1, 1, 0, 0, 0, 0, 0, 1}

      tx_oe == 1 ->
        {s_raw, ls_filt, 0, fe_j, fe_se0, 0, hs, linestate}

      hs == 1 ->
        line = if dp == 0 and dn == 0, do: 0, else: bit(dn, 7) <<< 1 ||| bit(dp, 7)

        {s_raw, ls_filt, 0, dd, bxor(dp ||| dn, 0xFF), if(dd_valid == 1, do: 8, else: 0), hs,
         line}

      true ->
        # FS / LS: a bit in the middle of each bit time, the counter restarted at every transition
        {div, mid} = if ls, do: {39, 20}, else: {4, 2}
        phase1 = if s_raw != s_prev or phase == div, do: 0, else: phase + 1
        filt = if s_raw == s_prev, do: s_raw, else: ls_filt
        j = if ls, do: ls_filt >>> 1, else: ls_filt &&& 1

        if phase == mid do
          {s_raw, filt, phase1, (fe_j &&& 0xFE) ||| j,
           (fe_se0 &&& 0xFE) ||| if(ls_filt == 0, do: 1, else: 0), 1, hs, ls_filt}
        else
          {s_raw, filt, phase1, fe_j, fe_se0, 0, hs, ls_filt}
        end
    end
  end

  # ---- receive: one line bit ----
  # st = {active, prev_j, ones, zero_run, bitcnt, sh, err_wait, blank, done, valid, error, data}; done: the packet
  # ended earlier in this word (its other bits are not looked at)
  defhls rx_bit(
           {j, se0, hs} :: {u1, u1, u1},
           st :: {u1, u1, u3, u3, u3, u8, u1, u3, u1, u1, u1, u8}
         ) ::
           {u1, u1, u3, u3, u3, u8, u1, u3, u1, u1, u1, u8} do
    {active, prev_j, ones, zero_run, bitcnt, sh, err_wait, blank, done, valid, error, data} = st
    b = if j == prev_j, do: 1, else: 0

    cond do
      done == 1 ->
        st

      # SE0: the FS / LS EOP, or an error inside a HS packet (those end with the stuff error before the SE0)
      se0 == 1 and active == 1 ->
        err = if bitcnt != 0 or hs == 1, do: 1, else: 0
        {0, 1, 0, 0, bitcnt, sh, 0, if(hs == 1, do: 2, else: blank), hs, valid, err, data}

      se0 == 1 ->
        {active, 1, 0, 0, bitcnt, sh, 0, blank, done, valid, error, data}

      # six ones: a stuffed zero expected; a one is the HS EOP (after 7 bits of the last byte) or an error
      active == 1 and ones == 6 and b == 1 and hs == 1 ->
        {0, j, 0, zero_run, bitcnt, sh, err_wait, 2, 1, valid, if(bitcnt != 7, do: 1, else: 0),
         data}

      active == 1 and ones == 6 and b == 1 ->
        {0, j, 0, zero_run, bitcnt, sh, 1, blank, done, valid, 1, data}

      active == 1 and ones == 6 ->
        {active, j, 0, zero_run, bitcnt, sh, err_wait, blank, done, valid, error, data}

      # a data bit, a byte after 8
      active == 1 ->
        sh1 = b <<< 7 ||| sh >>> 1
        ones1 = if b == 1, do: ones + 1, else: 0

        if bitcnt == 7,
          do: {active, j, ones1, zero_run, 0, sh1, err_wait, blank, done, 1, error, sh1},
          else:
            {active, j, ones1, zero_run, bitcnt + 1, sh1, err_wait, blank, done, valid, error,
             data}

      # (after an FS / LS error: nothing until the next SE0)
      err_wait == 1 ->
        {active, j, ones, zero_run, bitcnt, sh, err_wait, blank, done, valid, error, data}

      # the SYNC: zeros (KJ...) then a one; its last one counts for the stuffing
      b == 1 and zero_run >= if(hs == 1, do: 6, else: 3) ->
        {1, j, 1, 0, 0, 0, err_wait, blank, done, valid, error, data}

      b == 1 ->
        {active, j, ones, 0, bitcnt, sh, err_wait, blank, done, valid, error, data}

      true ->
        {active, j, ones, if(zero_run != 7, do: zero_run + 1, else: zero_run), bitcnt, sh,
         err_wait, blank, done, valid, error, data}
    end
  end

  # ---- receive: a clock's bits, and the decoder's registers ----
  # input {rst, tx_oe, hs, fe_j, fe_se0, fe_n, fe_hs}; state {active, prev_j, ones, zero_run, bitcnt, sh, err_wait,
  # blank, stall, valid, error, data}
  defhls rx_decode(
           {rst, tx_oe, hs, fe_j, fe_se0, fe_n, fe_hs} :: {u1, u1, u1, u8, u8, u4, u1},
           {active, prev_j, ones, zero_run, bitcnt, sh, err_wait, blank, stall, _valid, _error,
            data} ::
             {u1, u1, u3, u3, u3, u8, u1, u3, u6, u1, u1, u8}
         ) ::
           {u1, u1, u3, u3, u3, u8, u1, u3, u6, u1, u1, u8} do
    # HS: a whole word ignored while blanking, the NRZI reference kept
    st0 =
      if fe_n != 0 and blank != 0,
        do: {active, bit(fe_j, 7), ones, 0, bitcnt, sh, err_wait, blank - 1, 1, 0, 0, data},
        else: {active, prev_j, ones, zero_run, bitcnt, sh, err_wait, blank, 0, 0, 0, data}

    # (SE0 is one level per word: that of bit 0)
    {a, pj, o, z, bc, s, ew, bl, _done, v, e, d} =
      Enum.reduce(0..7, st0, fn i, st ->
        if i < fe_n, do: rx_bit({bit(fe_j, i), fe_se0 &&& 1, fe_hs}, st), else: st
      end)

    cond do
      rst == 1 ->
        {0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}

      tx_oe == 1 ->
        {0, 1, 0, 0, 0, sh, 0, if(hs == 1, do: 2, else: 0), 0, 0, 0, data}

      # a HS packet without bits for 24 clocks: abandoned
      fe_hs == 1 and a == 1 and fe_n == 0 and stall == 23 ->
        {0, pj, o, z, bc, s, ew, 2, 0, v, 1, d}

      fe_hs == 1 and a == 1 and fe_n == 0 ->
        {a, pj, o, z, bc, s, ew, bl, stall + 1, v, e, d}

      true ->
        {a, pj, o, z, bc, s, ew, bl, 0, v, e, d}
    end
  end

  # ---- transmit: one byte as 8..10 NRZI line levels, a stuffed zero after six ones ----
  # one data bit into {levels (bit 0 first), their count, the last level, the ones since the last zero}
  defhls tx_bit(d :: u1, {ev, en, lv, n} :: {u10, u4, u1, u3}) :: {u10, u4, u1, u3} do
    flip = 1 - lv

    cond do
      d == 0 -> {ev ||| flip <<< en, en + 1, flip, 0}
      # the sixth one: a zero after it
      n == 5 -> {ev ||| lv <<< en ||| flip <<< (en + 1), en + 2, flip, 0}
      true -> {ev ||| lv <<< en, en + 1, lv, n + 1}
    end
  end

  defhls tx_byte(d :: u8, last :: u1, ones :: u3) :: {u10, u4, u1, u3} do
    Enum.reduce(0..7, {0, 0, last, ones}, fn i, acc -> tx_bit(bit(d, i), acc) end)
  end

  # input {rst, txvalid, data, xcvr, opmode, allowed}; state {v_r, d_r, state, bl, cnt, phase, last, ones, sync_idx,
  # eop_done, cur_lv, cur_se, oe, se_v, se_pos}: the byte taken from the link, the queued line levels (bl, cnt of
  # them, bit 0 next), the word on the line (cur_lv, cur_se: FS / LS SE0), the FS EOP's SE0 position in the queue
  defhls transmitter(
           {rst, txvalid, data, xcvr, opmode, allowed} :: {u1, u1, u8, u2, u2, u1},
           {v_r, d_r, state, bl, cnt, phase, last, ones, sync_idx, eop_done, cur_lv, cur_se, oe,
            se_v, se_pos} ::
             {u1, u8, u3, u18, u6, u6, u1, u3, u2, u1, u8, u1, u1, u1, u6}
         ) ::
           {u1, u8, u3, u18, u6, u6, u1, u3, u2, u1, u8, u1, u1, u1, u6} do
    hs = xcvr == 0
    div = if xcvr == 2, do: 39, else: 4
    txready = (state == @data or state == @raw) and cnt <= if(hs, do: 15, else: 7)
    take = v_r == 0 or txready
    {v_r1, d_r1} = if take, do: {txvalid, data}, else: {v_r, d_r}

    # the line: HS 8 levels a clock (the last one repeated past the queue's end), FS / LS one every div + 1 clocks
    {lv1, se1, bl1, cnt1, oe1, state1, phase1, se_v1, se_pos1} =
      cond do
        state == @idle ->
          {cur_lv, cur_se, bl, cnt, oe, state, phase, se_v, se_pos}

        hs and cnt >= 8 ->
          {bl &&& 0xFF, 0, bl >>> 8, cnt - 8, 1, state, phase, se_v, se_pos}

        hs and cnt != 0 ->
          # (cnt 1..7 here)
          mask = (1 <<< (cnt &&& 7)) - 1

          {(bl &&& mask) ||| if(last == 1, do: bxor(0xFF, mask), else: 0), 0, 0, 0, 1, state,
           phase, se_v, se_pos}

        hs and eop_done == 1 ->
          {cur_lv, cur_se, bl, cnt, 0, @idle, phase, se_v, se_pos}

        hs ->
          {if(last == 1, do: 0xFF, else: 0), 0, bl, cnt, oe, state, phase, se_v, se_pos}

        phase != div ->
          {cur_lv, cur_se, bl, cnt, oe, state, phase + 1, se_v, se_pos}

        cnt != 0 ->
          se = if se_v == 1 and (se_pos == 0 or se_pos == 63), do: 1, else: 0

          {if((bl &&& 1) == 1, do: 0xFF, else: 0), se, bl >>> 1, cnt - 1, 1, state, 0,
           if(se_v == 1 and se_pos == 63, do: 0, else: se_v),
           if(se_v == 1, do: se_pos + 63 &&& 63, else: se_pos)}

        eop_done == 1 ->
          {cur_lv, cur_se, bl, cnt, 0, @idle, 0, se_v, se_pos}

        true ->
          {cur_lv, cur_se, bl, cnt, oe, state, 0, se_v, se_pos}
      end

    # what enters the queue: {state, levels, count, last, ones, sync_idx, eop_done, se_v, se_pos}
    {state2, av, an, last2, ones2, sync2, eop2, se_v2, se_pos2} =
      cond do
        state == @idle ->
          next =
            cond do
              v_r == 1 and allowed == 1 and opmode == 2 -> @raw
              v_r == 1 and allowed == 1 and opmode != 1 -> @sync
              true -> state1
            end

          {next, 0, 0, 1, 0, 0, 0, 0, se_pos1}

        state == @sync and cnt1 <= 8 ->
          sync_last = not hs or sync_idx == 3

          {if(sync_last, do: @data, else: state1),
           if(sync_last, do: 0b00101010, else: 0b10101010), 8, 0, 1, sync_idx + 1 &&& 3, eop_done,
           se_v1, se_pos1}

        state == @data and v_r == 1 and txready ->
          {ev, en, e_last, e_ones} = tx_byte(d_r, last, ones)
          {state1, ev, en, e_last, e_ones, sync_idx, eop_done, se_v1, se_pos1}

        # the EOP
        state == @data and v_r == 0 and cnt1 <= 8 and hs ->
          {@drain, if(last == 1, do: 0, else: 0xFF), 8, 1 - last, ones, sync_idx, 1, se_v1,
           se_pos1}

        state == @data and v_r == 0 and cnt1 <= 8 ->
          {@drain, 0b100, 3, 1, ones, sync_idx, 1, 1, cnt1}

        state == @raw and v_r == 1 and txready ->
          {state1, d_r, 8, bit(d_r, 7), ones, sync_idx, eop_done, se_v1, se_pos1}

        state == @raw and v_r == 0 ->
          {@drain, 0, 0, last, ones, sync_idx, 1, se_v1, se_pos1}

        true ->
          {state1, 0, 0, last, ones, sync_idx, eop_done, se_v1, se_pos1}
      end

    {bl2, cnt2, phase2, oe2} =
      if state == @idle, do: {0, 0, div, 0}, else: {bl1, cnt1, phase1, oe1}

    if rst == 1 do
      {0, 0, @idle, 0, 0, 0, 1, 0, 0, 0, 0xFF, 0, 0, 0, 0}
    else
      {v_r1, d_r1, state2, (bl2 ||| av <<< (cnt2 &&& 31)) &&& 0x3FFFF, cnt2 + an, phase2, last2,
       ones2, sync2, eop2, lv1, se1, oe2, se_v2, se_pos2}
    end
  end

  # ---- the PHY ----
  # input {rst, {txvalid, data_out, opmode, xcvr, termsel}, {dp, dn, dd, dd_valid}}
  # output {txready, data_in, rxactive, rxvalid, rxerror, linestate, tx_dp, tx_dn, tx_oe, term_en}
  # state {gap, line, decoder, transmitter}
  defhls phy(
           {rst, {txvalid, data_out, opmode, xcvr, termsel}, {dp, dn, dd, dd_valid}} ::
             {u1, {u1, u8, u2, u2, u1}, {u8, u8, u8, u1}},
           {gap, line, rx, tx} ::
             {u9, {u2, u2, u6, u8, u8, u4, u1, u2},
              {u1, u1, u3, u3, u3, u8, u1, u3, u6, u1, u1, u8},
              {u1, u8, u3, u18, u6, u6, u1, u3, u2, u1, u8, u1, u1, u1, u6}}
         ) ::
           {{u1, u8, u1, u1, u1, u2, u8, u8, u1, u1},
            {u9, {u2, u2, u6, u8, u8, u4, u1, u2},
             {u1, u1, u3, u3, u3, u8, u1, u3, u6, u1, u1, u8},
             {u1, u8, u3, u18, u6, u6, u1, u3, u2, u1, u8, u1, u1, u1, u6}}} do
    {_s_prev, _ls_filt, _phase, fe_j, fe_se0, fe_n, fe_hs, linestate} = line
    {rxactive, _pj, _ones, _zr, _bc, _sh, _ew, _blank, _stall, rxvalid, rxerror, rxdata} = rx
    {v_r, _d, state, _bl, cnt, _ph, _last, _ones, _si, _eop, cur_lv, cur_se, tx_oe, _sv, _sp} = tx
    hs_rx = if xcvr == 0 and termsel == 0, do: 1, else: 0

    # the inter-packet gap after a received packet: 8 bit times HS, 2 FS / LS (and the EOP's J)
    guard =
      cond do
        xcvr == 0 -> 1
        xcvr == 2 -> 201
        true -> 26
      end

    allowed = if rxactive == 0 and gap >= guard, do: 1, else: 0

    gap1 =
      cond do
        rst == 1 -> 0x1FF
        rxactive == 1 -> 0
        gap != 0x1FF -> gap + 1
        true -> gap
      end

    txready =
      if v_r == 0 or ((state == @data or state == @raw) and cnt <= if(xcvr == 0, do: 15, else: 7)),
        do: 1,
        else: 0

    # the line levels: J = D+ high (LS: D- high), SE0 both low
    {tx_dp, tx_dn} =
      cond do
        cur_se == 1 -> {0, 0}
        xcvr == 2 -> {bxor(cur_lv, 0xFF), cur_lv}
        true -> {cur_lv, bxor(cur_lv, 0xFF)}
      end

    {{txready, rxdata, rxactive, rxvalid, rxerror, linestate, tx_dp, tx_dn, tx_oe, 1 - termsel},
     {gap1, rx_line({rst, tx_oe, xcvr, termsel, dp, dn, dd, dd_valid}, line),
      rx_decode({rst, tx_oe, hs_rx, fe_j, fe_se0, fe_n, fe_hs}, rx),
      transmitter({rst, txvalid, data_out, xcvr, opmode, allowed}, tx)}}
  end

  # ---- the circuit, in the package EHLS.USBHost with phy: "soft" ----

  EHLS.USBHost.on_phy "soft" do
    definstance softphy_line, on: :fpga do
      clock_domain(:ulpi, clock: :ulpi_clk)
      clock_domain(:pclk, clock: :usbphy_pclk)

      {input(:usbphy_rst, clock: :ulpi),
       {input(:utmi_txvalid, clock: :ulpi), input(:utmi_data_out, clock: :ulpi),
        input(:utmi_opmode, clock: :ulpi), input(:utmi_xcvrselect, clock: :ulpi),
        input(:utmi_termselect, clock: :ulpi)},
       {input(:usbphy_m_dp, clock: :pclk) |> cdc(:ulpi, mode: :related),
        input(:usbphy_m_dn, clock: :pclk) |> cdc(:ulpi, mode: :related),
        input(:usbphy_m_dd, clock: :pclk) |> cdc(:ulpi, mode: :related),
        input(:usbphy_m_dd_valid, clock: :pclk) |> cdc(:ulpi, mode: :related)}}
      |> to_clocked(:ulpi)
      |> transform(
        {0x1FF, {1, 1, 0, 0, 0, 0, 0, 1}, {0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0},
         {0, 0, @idle, 0, 0, 0, 1, 0, 0, 0, 0xFF, 0, 0, 0, 0}},
        &phy/2, output: :comb, reset: false)
      |> output([
        :utmi_txready,
        :utmi_data_in,
        :utmi_rxactive,
        :utmi_rxvalid,
        :utmi_rxerror,
        :utmi_linestate,
        :usbphy_tx_dp,
        :usbphy_tx_dn,
        :usbphy_tx_oe,
        :usbphy_term_en
      ])
    end
  end
end
