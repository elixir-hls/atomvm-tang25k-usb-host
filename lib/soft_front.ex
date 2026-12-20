# SPDX-License-Identifier: BSL-1.0 AND Apache-2.0
# After usb_phy_gowin_sl.v (Copyright Kenta Ida 2026, Boost Software License 1.0: see
# gateware/rtl/softphy/LICENSE_1_0.txt or https://www.boost.org/LICENSE_1_0.txt) and this package's usb_cdr.v
# (Apache-2.0).
defmodule EHLS.USBHost.SoftFront do
  @moduledoc """
  The soft PHY's front end (`phy: "soft"`), on the PHY's 120 MHz pclk: what lies between the deserialisers of
  `softphy_io.v` (16 samples per pclk, 4 per HS bit) and `EHLS.USBHost.SoftLine` (8 line bits per 60 MHz clock).
  After the hand-written `usb_phy_gowin_sl.v` and `usb_cdr.v` (ciniml/fpga_samples, pmod-usb-host; at the tag
  v0.3.0), cycle for cycle.

  Receive, a step each:

    * `squelch/2`: the line is squelched while neither comparator saw a level (two words) or while we transmit
      (from the driver enable on, for 14 words after it); squelched words are replaced by the last level seen, and
      the start of a burst (`reacq`, 12 words after the squelch opened) and a long idle (`sq_long`, 25 words) are
      marked;
    * `cdr/2`: the clock / data recovery. It acquires the data sample from the transitions summed over the start of
      a burst, the sample with the fewest transitions next to it, then tracks: transitions just before or after the
      sample move a score, at +/-4 the sample moves by one. The words are delayed 9 clocks so that the phase found
      in a burst's first words applies to them. 3..5 bits a word;
    * `gearbox/2`: bytes of those bits; it and the word buffer are held cleared while the line is idle (from 25
      idle words until a word with transitions), so a packet starts with no stale bits;
    * `se0_filter/2`: the FS / LS view, one line sample per word (sample 0), and SE0 (both comparators low) by
      majority over 24 samples, 50 ns;
    * `word_buffer/2`: 4 bytes between pclk and clk60, read in the pclk cycle before a clk60 edge (`ph` 0), then
      the view UsbPhy takes: HS bytes, or the FS / LS level, chosen by XcvrSelect / TermSelect.

  Transmit, `serializer/2`: UsbPhy's 8 line bits per clk60 as two nibbles to the serialiser, the last level held
  while the driver is off, the driver enabled one word early and released one word late, and SE0 made by the
  termination pins (the dx pair drives J or K only).

  The crossings to and from clk60 are `cdc(..., mode: :related)`: every clk60 edge is a pclk edge, and the two
  dividers may leave reset up to 2.1 ns apart (one 480 MHz period), so no crossing relies on a hold on the edge they
  share. What clk60 reads changes only at the end of a `ph = 0` cycle, a whole pclk period before the clk60 edge that
  takes it (the XcvrSelect / TermSelect of the view mux in front of it change only with the mode, as in the
  hand-written PHY); of the transmit word crossed into pclk only what the crossing took between two clk60 edges is
  used (`serializer/2`).
  """
  use EHLS, blocks: [EHLS.USBHost]
  require EHLS.USBHost

  # ---- squelch and hold ----
  # state {cmp_r, cmp_r2, samples_d, samples_d2, drv_sh, hold, sq_sh}
  defhls squelch(
           {samples, cdp, cdn, w_oe} :: {u16, u16, u16, u1},
           {cmp_r, cmp_r2, d1, d2, drv_sh, hold, sq_sh} :: {u1, u1, u16, u16, u14, u1, u24}
         ) ::
           {{u16, u1, u1, u1}, {u1, u1, u16, u16, u14, u1, u24}} do
    # squelched: no comparator level in the last two words, or our own transmission
    sq = if (cmp_r == 0 and cmp_r2 == 0) or drv_sh != 0 or w_oe == 1, do: 1, else: 0

    samples_m =
      cond do
        sq == 0 -> d2
        hold == 1 -> 0xFFFF
        true -> 0
      end

    reacq = if sq_sh >>> 12 != 0, do: 1, else: 0
    sq_long = if sq == 1 and sq_sh == 0xFFFFFF, do: 1, else: 0
    cmp = if cdp != 0 or cdn != 0, do: 1, else: 0

    {{samples_m, sq, reacq, sq_long},
     {cmp, cmp_r, samples, d1, (drv_sh <<< 1 ||| w_oe) &&& 0x3FFF,
      if(sq == 0, do: d2 >>> 15, else: hold), (sq_sh <<< 1 ||| sq) &&& 0xFFFFFF}}
  end

  # ---- the CDR ----
  # the transitions in a word per sample class (sample index mod 4), the word's first against the last one before
  defhls transitions(samples :: u16, prev_last :: u1) :: {u3, u3, u3, u3} do
    tr = bxor(samples, (samples <<< 1 ||| prev_last) &&& 0xFFFF)
    {class_count(tr, 0), class_count(tr, 1), class_count(tr, 2), class_count(tr, 3)}
  end

  defhls class_count(tr :: u16, c :: u2) :: u3 do
    (tr >>> c &&& 1) + (tr >>> (c + 4) &&& 1) + (tr >>> (c + 8) &&& 1) + (tr >>> (c + 12) &&& 1)
  end

  defhls at4({a, b, c, d} :: {u6, u6, u6, u6}, i :: u2) :: u6 do
    case i do
      0 -> a
      1 -> b
      2 -> c
      _ -> d
    end
  end

  # acquisition: transitions per class summed over the start of a burst (cleared while squelched, stopped once a
  # class reaches 24), the cost of data sample d the transitions next to it (classes d and d + 1), the best the
  # cheapest; `seen`: a class with 4 transitions or more
  defhls acquire(
           {rst, sq_r, reacq_r, {n0, n1, n2, n3}} :: {u1, u1, u1, {u3, u3, u3, u3}},
           {{s0, s1, s2, s3}, {c0, c1, c2, c3}, _best, _best_ok, win0, _win} ::
             {{u5, u5, u5, u5}, {u6, u6, u6, u6}, u2, u1, u1, u1}
         ) ::
           {{u5, u5, u5, u5}, {u6, u6, u6, u6}, u2, u1, u1, u1} do
    full = s0 >= 24 or s1 >= 24 or s2 >= 24 or s3 >= 24

    sums =
      cond do
        rst == 1 or sq_r == 1 -> {0, 0, 0, 0}
        reacq_r == 1 and not full -> {s0 + n0, s1 + n1, s2 + n2, s3 + n3}
        true -> {s0, s1, s2, s3}
      end

    {a01, m01} = if c1 < c0, do: {1, c1}, else: {0, c0}
    {a23, m23} = if c3 < c2, do: {1, c3}, else: {0, c2}
    best = if m23 < m01, do: 2 + a23, else: a01
    seen = if s0 >= 4 or s1 >= 4 or s2 >= 4 or s3 >= 4, do: 1, else: 0

    {sums, {s0 + s1, s1 + s2, s2 + s3, s3 + s0}, best, seen,
     if(reacq_r == 1 and sq_r == 0, do: 1, else: 0), win0}
  end

  # tracking: the data sample d (dsel) moves by one when the transitions just before it (class d) or just after it
  # (class d + 1) outweigh the others by 4; pstep: 0 none, 1 later, 2 earlier, 3 a jump to the acquired one
  defhls track(
           {rst, win, best, best_ok, sq_r, cnt} :: {u1, u1, u2, u1, u1, {u3, u3, u3, u3}},
           {dsel, score} :: {u2, s8}
         ) :: {u2, s8, u2} do
    cond do
      rst == 1 ->
        {0, 0, 0}

      win == 1 ->
        if best_ok == 1 and best != dsel, do: {best, 0, 3}, else: {dsel, 0, 0}

      sq_r == 0 ->
        score_n = score + at4(cnt, dsel) - at4(cnt, dsel + 1 &&& 3)

        cond do
          score_n >= 4 -> {dsel + 1 &&& 3, 0, 1}
          score_n <= -4 -> {dsel + 3 &&& 3, 0, 2}
          true -> {dsel, score_n, 0}
        end

      true ->
        {dsel, score, 0}
    end
  end

  # the bits of a delayed word: every 4th sample from the pointer posu (sx[p] = sample p - 1, sx[0] the previous
  # word's last), 5 bits from posu 0, 4 from 1..4, 3 from 5
  defhls pick(sx :: u17, posu :: u3) :: {u5, u4} do
    case posu do
      0 -> {every4(sx, 0) ||| (sx >>> 16 &&& 1) <<< 4, 5}
      p when p <= 4 -> {every4(sx, p), 4}
      _ -> {every4(sx, 5) &&& 7, 3}
    end
  end

  # samples p, p + 4, p + 8, p + 12 of sx as 4 bits
  defhls every4(sx :: u17, p :: u3) :: u4 do
    (sx >>> p &&& 1) ||| (sx >>> (p + 4) &&& 1) <<< 1 ||| (sx >>> (p + 8) &&& 1) <<< 2 |||
      (sx >>> (p + 12) &&& 1) <<< 3
  end

  # the pointer for the next word: posu + 4 * nbits - 16, then the tracking's step; a jump to class d takes the
  # pointer form nearest the natural continuation (classes 0 and 3 have two)
  defhls next_posu({rst, pstep, dsel} :: {u1, u2, u2}, posu :: u3) :: u3 do
    natural =
      case posu do
        0 -> 4
        5 -> 1
        p -> p
      end

    cond do
      rst == 1 -> 1
      pstep == 1 -> natural + 1 &&& 7
      pstep == 2 -> natural + 7 &&& 7
      pstep == 3 and dsel == 3 and natural <= 2 -> 0
      pstep == 3 and dsel == 0 and natural >= 3 -> 5
      pstep == 3 -> dsel + 1
      true -> natural
    end
  end

  # input {rst, samples_m, sq, reacq}; output {bits, nbits}
  # state {{prev_last, cnt, sq_r, reacq_r}, acquisition, {dsel, score, pstep}, {delay, posu, prev_tail, bits, nbits}}
  defhls cdr(
           {rst, samples, sq, reacq} :: {u1, u16, u1, u1},
           {{prev_last, cnt, sq_r, reacq_r}, acq, {dsel, score, pstep},
            {delay, posu, prev_tail, bits, nbits}} ::
             {{u1, {u3, u3, u3, u3}, u1, u1},
              {{u5, u5, u5, u5}, {u6, u6, u6, u6}, u2, u1, u1, u1}, {u2, s8, u2},
              {{u16, u16, u16, u16, u16, u16, u16, u16, u16}, u3, u1, u5, u4}}
         ) ::
           {{u5, u4},
            {{u1, {u3, u3, u3, u3}, u1, u1}, {{u5, u5, u5, u5}, {u6, u6, u6, u6}, u2, u1, u1, u1},
             {u2, s8, u2}, {{u16, u16, u16, u16, u16, u16, u16, u16, u16}, u3, u1, u5, u4}}} do
    {_sums, _cost, best, best_ok, _win0, win} = acq
    {d0, d1, d2, d3, d4, d5, d6, d7, d8} = delay
    {bits1, nbits1} = pick(d8 <<< 1 ||| prev_tail, posu)

    {{bits, nbits},
     {{samples >>> 15, transitions(samples, prev_last), sq, reacq},
      acquire({rst, sq_r, reacq_r, cnt}, acq),
      track({rst, win, best, best_ok, sq_r, cnt}, {dsel, score}),
      {{samples, d0, d1, d2, d3, d4, d5, d6, d7}, next_posu({rst, pstep, dsel}, posu), d8 >>> 15,
       bits1, nbits1}}}
  end

  # ---- the activity window and the gearbox ----
  # input {rst, samples_m, sq_long, bits, nbits}; output {act, valid, word}; state {act, acc, count, valid, word}
  defhls gearbox(
           {rst, samples, sq_long, bits, nbits} :: {u1, u16, u1, u5, u4},
           {act, acc, count, valid, word} :: {u1, u16, u5, u1, u8}
         ) ::
           {{u1, u1, u8}, {u1, u16, u5, u1, u8}} do
    act1 =
      cond do
        rst == 1 -> 0
        samples != 0 and samples != 0xFFFF -> 1
        sq_long == 1 -> 0
        true -> act
      end

    acc_in = acc ||| bits <<< count
    count_in = count + nbits

    next =
      cond do
        rst == 1 or act == 0 -> {act1, 0, 0, 0, 0}
        count_in >= 8 -> {act1, acc_in >>> 8, count_in - 8, 1, acc_in &&& 0xFF}
        true -> {act1, acc_in, count_in, 0, word}
      end

    {{act, valid, word}, next}
  end

  # ---- the FS / LS view ----
  # input {cdp, cdn, samples}; output {se0, dd}; state {low, votes, sum, dd}: SE0 of every 4th sample, its count,
  # six words of counts, their sum; the line's sample 0 delayed to line up with the vote
  defhls se0_filter(
           {cdp, cdn, samples} :: {u16, u16, u16},
           {low, {v0, v1, v2, v3, v4, v5}, sum, dd} :: {u4, {u3, u3, u3, u3, u3, u3}, u5, u4}
         ) ::
           {{u1, u1}, {u4, {u3, u3, u3, u3, u3, u3}, u5, u4}} do
    se0 = bxor(cdp ||| cdn, 0xFFFF)
    low1 = (se0 &&& 1) ||| (se0 >>> 3 &&& 2) ||| (se0 >>> 6 &&& 4) ||| (se0 >>> 9 &&& 8)
    count = (low &&& 1) + (low >>> 1 &&& 1) + (low >>> 2 &&& 1) + (low >>> 3)

    {{if(sum >= 12, do: 1, else: 0), dd >>> 3},
     {low1, {count, v0, v1, v2, v3, v4}, v0 + v1 + v2 + v3 + v4 + v5,
      (dd <<< 1 ||| (samples &&& 1)) &&& 15}}
  end

  # ---- the receive word buffer, pclk -> clk60 ----
  defhls mem_at({m0, m1, m2, m3} :: {u8, u8, u8, u8}, i :: u3) :: u8 do
    case i &&& 3 do
      0 -> m0
      1 -> m1
      2 -> m2
      _ -> m3
    end
  end

  defhls mem_put({m0, m1, m2, m3} :: {u8, u8, u8, u8}, i :: u3, v :: u8) :: {u8, u8, u8, u8} do
    j = i &&& 3

    {if(j == 0, do: v, else: m0), if(j == 1, do: v, else: m1), if(j == 2, do: v, else: m2),
     if(j == 3, do: v, else: m3)}
  end

  # input {rst, act, gb_valid, gb_word, ph, dd, se0, xcvrselect, termselect}; output {dd, dd_valid, dp, dn} (8 line
  # samples each, UsbPhy's view); state {mem, wp, rp, word, valid, act, dd, se0}
  defhls word_buffer(
           {rst, act, gb_valid, gb_word, ph, dd, se0, xcvr, termsel} ::
             {u1, u1, u1, u8, u1, u1, u1, u2, u1},
           {mem, wp, rp, l_word, l_valid, l_act, l_dd, l_se0} ::
             {{u8, u8, u8, u8}, u3, u3, u8, u1, u1, u1, u1}
         ) ::
           {{u8, u1, u8, u8}, {{u8, u8, u8, u8}, u3, u3, u8, u1, u1, u1, u1}} do
    empty = wp == rp
    take = ph == 0 and not empty

    {mem1, wp1, rp1, word1} =
      cond do
        rst == 1 or act == 0 ->
          {mem, 0, 0, l_word}

        gb_valid == 1 ->
          {mem_put(mem, wp, gb_word), wp + 1 &&& 7, if(take, do: rp + 1 &&& 7, else: rp),
           if(take, do: mem_at(mem, rp), else: l_word)}

        true ->
          {mem, wp, if(take, do: rp + 1 &&& 7, else: rp),
           if(take, do: mem_at(mem, rp), else: l_word)}
      end

    {valid1, act1, dd1, se01} =
      if ph == 0,
        do: {if(act == 1 and not empty, do: 1, else: 0), act, dd, se0},
        else: {l_valid, l_act, l_dd, l_se0}

    # HS: the recovered bytes; FS / LS: the level of sample 0, SE0 from the filter
    view =
      if xcvr == 0 and termsel == 0 do
        {l_word, l_valid, if(l_act == 1, do: l_word, else: 0),
         if(l_act == 1, do: bxor(l_word, 0xFF), else: 0)}
      else
        {if(l_dd == 1, do: 0xFF, else: 0), 1, if(l_dd == 1 and l_se0 == 0, do: 0xFF, else: 0),
         if(l_dd == 0 and l_se0 == 0, do: 0xFF, else: 0)}
      end

    {view, {mem1, wp1, rp1, word1, valid1, act1, dd1, se01}}
  end

  # ---- transmit: the word of clk60 as two nibbles ----
  # input {ph, dp, dn, oe} (UsbPhy's 8 line bits, crossed); output {ser_bits, dx_oen, se0_drv, w_oe}
  # state {{s_dp, s_dn, s_oe}, w_dp, w_dn, w_oe, last_bit, oe_sh, se0_sh, dx_oen, se0_drv}
  # The crossed word (one pclk register, every edge) is used only as taken on the edge between two clk60 edges, a
  # whole pclk after it changed: s takes it on the next edge (a clk60 edge) and w on the one after, as the
  # hand-written PHY's w took its clk60 register. What the crossing takes on a clk60 edge is never used: the two
  # dividers may leave reset up to 2.1 ns apart, too much for a hold on that edge.
  defhls serializer(
           {ph, x_dp, x_dn, x_oe} :: {u1, u8, u8, u1},
           {{s_dp, s_dn, s_oe}, w_dp, w_dn, w_oe, last_bit, oe_sh, se0_sh, dx_oen, se0_drv} ::
             {{u8, u8, u1}, u8, u8, u1, u1, u3, u3, u1, u1}
         ) ::
           {{u4, u1, u1, u1}, {{u8, u8, u1}, u8, u8, u1, u1, u3, u3, u1, u1}} do
    {tx_dp, tx_dn} = if ph == 1, do: {w_dp &&& 15, w_dn &&& 15}, else: {w_dp >>> 4, w_dn >>> 4}

    ser_bits =
      cond do
        w_oe == 1 -> tx_dp
        last_bit == 1 -> 15
        true -> 0
      end

    w_se0 = if w_oe == 1 and (tx_dp ||| tx_dn) == 0, do: 1, else: 0
    # the driver on from one word before the line bits to one word after, off for SE0
    drive = oe_sh != 0 and (se0_sh >>> 1 &&& 1) == 0
    s1 = if ph == 1, do: {x_dp, x_dn, x_oe}, else: {s_dp, s_dn, s_oe}
    {w1, n1, o1} = if ph == 0, do: {s_dp, s_dn, s_oe}, else: {w_dp, w_dn, w_oe}

    {{ser_bits, dx_oen, se0_drv, w_oe},
     {s1, w1, n1, o1, if(w_oe == 1, do: tx_dp >>> 3, else: last_bit), (oe_sh <<< 1 ||| w_oe) &&& 7,
      (se0_sh <<< 1 ||| w_se0) &&& 7, if(drive, do: 0, else: 1), se0_sh >>> 1 &&& 1}}
  end

  # ---- the circuits, in the package EHLS.USBHost with phy: "soft" ----

  EHLS.USBHost.on_phy "soft" do
    definstance softphy_squelch, on: :fpga do
      clock_domain(:pclk, clock: :usbphy_pclk)

      {input(:usbphy_samples, clock: :pclk), input(:usbphy_cdp, clock: :pclk),
       input(:usbphy_cdn, clock: :pclk), input(:usbphy_w_oe, clock: :pclk)}
      |> to_clocked(:pclk)
      |> transform({0, 0, 0, 0, 0, 0, 0}, &squelch/2, output: :comb, reset: false)
      |> output([:usbphy_samples_m, :usbphy_sq, :usbphy_reacq, :usbphy_sq_long])
    end

    definstance softphy_cdr, on: :fpga do
      clock_domain(:pclk, clock: :usbphy_pclk)

      {input(:usbphy_prst, clock: :pclk), input(:usbphy_samples_m, clock: :pclk),
       input(:usbphy_sq, clock: :pclk), input(:usbphy_reacq, clock: :pclk)}
      |> to_clocked(:pclk)
      |> transform(
        {{0, {0, 0, 0, 0}, 0, 0}, {{0, 0, 0, 0}, {0, 0, 0, 0}, 0, 0, 0, 0}, {0, 0, 0},
         {{0, 0, 0, 0, 0, 0, 0, 0, 0}, 1, 0, 0, 0}},
        &cdr/2, output: :comb, reset: false)
      |> output([:usbphy_bits, :usbphy_nbits])
    end

    definstance softphy_gearbox, on: :fpga do
      clock_domain(:pclk, clock: :usbphy_pclk)

      {input(:usbphy_prst, clock: :pclk), input(:usbphy_samples_m, clock: :pclk),
       input(:usbphy_sq_long, clock: :pclk), input(:usbphy_bits, clock: :pclk),
       input(:usbphy_nbits, clock: :pclk)}
      |> to_clocked(:pclk)
      |> transform({0, 0, 0, 0, 0}, &gearbox/2, output: :comb, reset: false)
      |> output([:usbphy_act, :usbphy_gb_valid, :usbphy_gb_word])
    end

    definstance softphy_se0, on: :fpga do
      clock_domain(:pclk, clock: :usbphy_pclk)

      {input(:usbphy_cdp, clock: :pclk), input(:usbphy_cdn, clock: :pclk),
       input(:usbphy_samples, clock: :pclk)}
      |> to_clocked(:pclk)
      |> transform({0, {0, 0, 0, 0, 0, 0}, 0, 0}, &se0_filter/2, output: :comb, reset: false)
      |> output([:usbphy_se0, :usbphy_dd])
    end

    definstance softphy_rxbuf, on: :fpga do
      clock_domain(:pclk, clock: :usbphy_pclk)
      clock_domain(:ulpi, clock: :ulpi_clk)

      {input(:usbphy_prst, clock: :pclk), input(:usbphy_act, clock: :pclk),
       input(:usbphy_gb_valid, clock: :pclk), input(:usbphy_gb_word, clock: :pclk),
       input(:usbphy_ph, clock: :pclk), input(:usbphy_dd, clock: :pclk),
       input(:usbphy_se0, clock: :pclk),
       input(:utmi_xcvrselect, clock: :ulpi) |> cdc(:pclk, mode: :related),
       input(:utmi_termselect, clock: :ulpi) |> cdc(:pclk, mode: :related)}
      |> to_clocked(:pclk)
      |> transform({{0, 0, 0, 0}, 0, 0, 0, 0, 0, 0, 0}, &word_buffer/2,
        output: :comb,
        reset: false
      )
      |> output([:usbphy_m_dd, :usbphy_m_dd_valid, :usbphy_m_dp, :usbphy_m_dn])
    end

    definstance softphy_serializer, on: :fpga do
      clock_domain(:pclk, clock: :usbphy_pclk)
      clock_domain(:ulpi, clock: :ulpi_clk)

      {input(:usbphy_ph, clock: :pclk),
       input(:usbphy_tx_dp, clock: :ulpi) |> cdc(:pclk, mode: :related),
       input(:usbphy_tx_dn, clock: :ulpi) |> cdc(:pclk, mode: :related),
       input(:usbphy_tx_oe, clock: :ulpi) |> cdc(:pclk, mode: :related)}
      |> to_clocked(:pclk)
      |> transform({{0, 0, 0}, 0, 0, 0, 0, 0, 0, 1, 0}, &serializer/2, output: :comb, reset: false)
      |> output([:usbphy_ser_bits, :usbphy_dx_oen, :usbphy_se0_drv, :usbphy_w_oe])
    end
  end
end
