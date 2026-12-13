defmodule EHLS.USBHost.ULPILink do
  @moduledoc """
  The ULPI link layer for the USB3300 in elixir-hls: everything on the PHY's 60 MHz CLKOUT
  (`clock_domain(:ulpi)`): the pad registers, then one clocked `transform` whose state is the link's other
  registers. The package's circuits place it on its pads. It replaces the
  hand-written `ulpi_link.v` (at the tag v0.2.0).

  All bus timing is relative to the rising edge (USB3300 DS Table 6.2: PHY input setup 5.0 ns / hold 0 ns,
  PHY output delay 2.0-5.0 ns):

    * DATA in, DIR and NXT are registered once at the pad (`data_q`, `dir_q`, `nxt_q`, and `dir_qq` after
      `dir_q`): they describe the same bus cycle, and the receive side and the register read use them.
      They are outside the reset (`reg(:ulpi, reset: false)`): the first clock out of reset already sees a
      turnaround the PHY made in the last clock of the reset;
    * DATA out and STP are registers of the state (`data_o`, `stp`), output as they are: IOB output
      registers;
    * the transmit byte advance uses the raw NXT: when the PHY shows NXT at an edge, the byte on the bus in
      that cycle is consumed and the next one must be in `data_o` right after the edge (ULPI 1.1 §3.8.2), so
      the next `data_o` depends on `nxt` in the same cycle;
    * `data_oe = drive_en and not dir and not dir_q`, from the current state and the raw DIR
      (`output: :comb`): the link releases the bus in the cycle the PHY takes it, and `dir_q` keeps the
      turnaround cycle undriven when the PHY gives it back;
    * `tx_ack` is high in a cycle whose edge takes `tx_data` into `data_o`, so the source (first word fall
      through) advances on the same edge: also from the current state and the raw DIR / NXT.

  Ports to the rest of the host: a register access (`reg_req` pulse with `reg_we`, `reg_addr`,
  `reg_wdata`; `reg_done` pulse with `reg_rdata`; an access interrupted by the PHY is retried), a packet
  to send (`tx_valid` + `tx_data`, the first byte the TXCMD `0x40 ||| pid`, `tx_last` on the last;
  `tx_done` / `tx_abort` pulse at the end, abort = the PHY took the bus first), what is received
  (`rxcmd`, the last RX CMD; `rx_valid` / `rx_data` per USB byte; `rx_end` pulses when a packet ends,
  `rx_err` if an RxError was seen in it) and `dbg`
  (`{st, reg_pend, drive_en, dir_q, nxt_q, rx_active, wr_nxt2, rx_pkts}`, most significant first).
  """
  use EHLS, blocks: [EHLS.USBHost]
  require EHLS.USBHost

  # transmit side
  @idle 0
  @reg_cmd 1
  @reg_data 2
  @pkt 3
  @stp 4
  @rd_wait 5
  # STP cycles before the next TXCMD may start (on the bus POST_STP + 1 clocks after STP), see stp/3
  @post_stp 18

  # ---- transmit side: one function per state ----
  # t = {st, drive_en, data_o, pkt_last, pkt_wait, rd_turn, wait_cnt, wr_nxt2}
  # returns {t, {stp, reg_done, tx_done, tx_abort}, clear_pend, reg_rdata}

  defhls idle(
           {_st, _drive_en, _data_o, pkt_last, pkt_wait, rd_turn, wait_cnt, wr_nxt2} ::
             {u3, u1, u8, u1, u8, u1, u5, u1},
           {bus_free, pend, we, addr, tx_valid, tx_data, tx_last, rdata} ::
             {u1, u1, u1, u6, u1, u8, u1, u8}
         ) ::
           {{u3, u1, u8, u1, u8, u1, u5, u1}, {u1, u1, u1, u1}, u1, u8} do
    # NOOP while the link owns the bus
    {st, data_o, pkt_last, pkt_wait} =
      cond do
        bus_free == 1 and pend == 1 ->
          cmd = if we == 1, do: 0x80, else: 0xC0
          {@reg_cmd, cmd ||| addr, pkt_last, pkt_wait}

        bus_free == 1 and tx_valid == 1 ->
          {@pkt, tx_data, tx_last, 0}

        true ->
          {@idle, 0, pkt_last, pkt_wait}
      end

    {{st, 1, data_o, pkt_last, pkt_wait, rd_turn, wait_cnt, wr_nxt2}, {0, 0, 0, 0}, 0, rdata}
  end

  defhls reg_cmd(
           {st, drive_en, data_o, pkt_last, pkt_wait, rd_turn, wait_cnt, wr_nxt2} ::
             {u3, u1, u8, u1, u8, u1, u5, u1},
           {dir, nxt, we, wdata, rdata} :: {u1, u1, u1, u8, u8}
         ) ::
           {{u3, u1, u8, u1, u8, u1, u5, u1}, {u1, u1, u1, u1}, u1, u8} do
    cond do
      # the PHY took the bus: retry from idle
      dir == 1 ->
        {{@idle, drive_en, data_o, pkt_last, pkt_wait, rd_turn, wait_cnt, wr_nxt2}, {0, 0, 0, 0},
         0, rdata}

      nxt == 1 and we == 1 ->
        {{@reg_data, drive_en, wdata, pkt_last, pkt_wait, rd_turn, wait_cnt, wr_nxt2},
         {0, 0, 0, 0}, 0, rdata}

      # a read: NOOP until the PHY turns the bus around (data_oe drops with the raw DIR). Never float the
      # bus here: a PHY that did not take the read would decode a floating bus as a TX command (found on
      # hardware).
      nxt == 1 ->
        {{@rd_wait, drive_en, 0, pkt_last, pkt_wait, 0, 0, wr_nxt2}, {0, 0, 0, 0}, 0, rdata}

      true ->
        {{st, drive_en, data_o, pkt_last, pkt_wait, rd_turn, wait_cnt, wr_nxt2}, {0, 0, 0, 0}, 0,
         rdata}
    end
  end

  defhls reg_data(
           {st, drive_en, data_o, pkt_last, pkt_wait, rd_turn, wait_cnt, wr_nxt2} ::
             {u3, u1, u8, u1, u8, u1, u5, u1},
           {dir, nxt, rdata} :: {u1, u1, u8}
         ) ::
           {{u3, u1, u8, u1, u8, u1, u5, u1}, {u1, u1, u1, u1}, u1, u8} do
    cond do
      dir == 1 ->
        {{@idle, drive_en, data_o, pkt_last, pkt_wait, rd_turn, wait_cnt, wr_nxt2}, {0, 0, 0, 0},
         0, rdata}

      # the USB3300 accepts the data with NXT (wr_nxt2 records it, for bring-up)
      nxt == 1 ->
        {{@stp, drive_en, 0, pkt_last, pkt_wait, rd_turn, 0, 1}, {1, 1, 0, 0}, 1, rdata}

      true ->
        {{st, drive_en, data_o, pkt_last, pkt_wait, rd_turn, wait_cnt, wr_nxt2}, {0, 0, 0, 0}, 0,
         rdata}
    end
  end

  # A TXCMD the PHY never accepts (no NXT, no DIR) would hold the link here for good, every transaction and
  # SOF with it. After 255 clocks without NXT the packet is given up: STP, tx_abort (the transaction
  # reports an abort and its owner retries). Seen with a PHY knocked out by glitches on its RESET pin.
  defhls pkt(
           {st, drive_en, data_o, pkt_last, pkt_wait, rd_turn, wait_cnt, wr_nxt2} ::
             {u3, u1, u8, u1, u8, u1, u5, u1},
           {dir, nxt, tx_data, tx_last, rdata} :: {u1, u1, u8, u1, u8}
         ) ::
           {{u3, u1, u8, u1, u8, u1, u5, u1}, {u1, u1, u1, u1}, u1, u8} do
    waited = if nxt == 1, do: 0, else: pkt_wait + 1

    cond do
      dir == 1 ->
        {{@idle, drive_en, data_o, pkt_last, waited, rd_turn, wait_cnt, wr_nxt2}, {0, 0, 0, 1}, 0,
         rdata}

      nxt == 0 and pkt_wait == 255 ->
        {{@stp, drive_en, 0, pkt_last, waited, rd_turn, 0, wr_nxt2}, {1, 0, 0, 1}, 0, rdata}

      nxt == 1 and pkt_last == 1 ->
        {{@stp, drive_en, 0, pkt_last, waited, rd_turn, 0, wr_nxt2}, {1, 0, 1, 0}, 0, rdata}

      nxt == 1 ->
        {{st, drive_en, tx_data, tx_last, waited, rd_turn, wait_cnt, wr_nxt2}, {0, 0, 0, 0}, 0,
         rdata}

      true ->
        {{st, drive_en, data_o, pkt_last, waited, rd_turn, wait_cnt, wr_nxt2}, {0, 0, 0, 0}, 0,
         rdata}
    end
  end

  # STP is on the bus in the first cycle, NOOP after it. Nothing new starts for @post_stp cycles, for two
  # reasons (both found on hardware):
  #  * the PHY can still show the last byte's NXT right after STP; a TXCMD started there takes that stale
  #    NXT as its accept;
  #  * HS host Transmit-Transmit (ULPI 1.1 Table 10): the TXCMD of a second packet (DATA after a SETUP / OUT
  #    token) goes out 15..24 clocks after STP of the first = the 88..192 bit-time inter-packet gap on the
  #    wire (USB 2.0 §7.1.18.2). @post_stp = 18 puts the TXCMD at 19 clocks, mid-window.
  # The gap is not cut short by DIR: an RX CMD in it just delays the start in idle.
  defhls stp(
           {st, drive_en, data_o, pkt_last, pkt_wait, rd_turn, wait_cnt, wr_nxt2} ::
             {u3, u1, u8, u1, u8, u1, u5, u1},
           rdata :: u8
         ) ::
           {{u3, u1, u8, u1, u8, u1, u5, u1}, {u1, u1, u1, u1}, u1, u8} do
    next = if wait_cnt == @post_stp - 1, do: @idle, else: st

    {{next, drive_en, data_o, pkt_last, pkt_wait, rd_turn, wait_cnt + 1, wr_nxt2}, {0, 0, 0, 0},
     0, rdata}
  end

  # A register read after its TXCMD: in the registered view, dir_q rising is the turnaround cycle (with
  # nxt_q a USB receive took the bus instead: the read was aborted and is retried later), the data comes in
  # the cycle after it.
  defhls rd_wait(
           {st, drive_en, data_o, pkt_last, pkt_wait, rd_turn, wait_cnt, wr_nxt2} ::
             {u3, u1, u8, u1, u8, u1, u5, u1},
           {dir, dir_q, dir_qq, nxt_q, data_q, rdata} :: {u1, u1, u1, u1, u8, u8}
         ) ::
           {{u3, u1, u8, u1, u8, u1, u5, u1}, {u1, u1, u1, u1}, u1, u8} do
    # never turned around: retry
    {st, wait_cnt} =
      if rd_turn == 0 and dir == 0 and dir_q == 0 do
        {if(wait_cnt == 15, do: @idle, else: st), wait_cnt + 1}
      else
        {st, wait_cnt}
      end

    cond do
      dir_q == 1 and dir_qq == 0 and nxt_q == 1 ->
        {{@idle, drive_en, data_o, pkt_last, pkt_wait, rd_turn, wait_cnt, wr_nxt2}, {0, 0, 0, 0},
         0, rdata}

      dir_q == 1 and dir_qq == 0 ->
        {{st, drive_en, data_o, pkt_last, pkt_wait, 1, wait_cnt, wr_nxt2}, {0, 0, 0, 0}, 0, rdata}

      rd_turn == 1 and dir_q == 1 and dir_qq == 1 ->
        {{@idle, drive_en, data_o, pkt_last, pkt_wait, rd_turn, wait_cnt, wr_nxt2}, {0, 1, 0, 0},
         1, data_q}

      # the bus came back without data: retry
      rd_turn == 1 and dir_q == 0 and dir == 0 ->
        {{@idle, drive_en, data_o, pkt_last, pkt_wait, rd_turn, wait_cnt, wr_nxt2}, {0, 0, 0, 0},
         0, rdata}

      true ->
        {{st, drive_en, data_o, pkt_last, pkt_wait, rd_turn, wait_cnt, wr_nxt2}, {0, 0, 0, 0}, 0,
         rdata}
    end
  end

  # ---- receive side (registered view) ----
  # dir_q and dir_qq: the PHY drives a byte in this cycle, with nxt_q USB data, else an RX CMD. The byte a
  # register read returns is no RX CMD (rd_slot).
  # r = {rxcmd, rx_active, rx_data, rx_valid, rx_end, rx_err, rx_active_d, rx_pkts}
  defhls receive(
           {rxcmd, rx_active, rx_data, _valid, _end, rx_err, rx_active_d, rx_pkts} ::
             {u8, u1, u8, u1, u1, u1, u1, u7},
           {dir_q, dir_qq, nxt_q, data_q, rd_slot} :: {u1, u1, u1, u8, u1}
         ) ::
           {u8, u1, u8, u1, u1, u1, u1, u7} do
    pkts = if rx_active == 1 and rx_active_d == 0, do: rx_pkts + 1, else: rx_pkts
    rx_error = (data_q >>> 4 &&& 3) == 3
    line_active = (data_q >>> 4 &&& 1) == 1

    cond do
      # turnaround with NXT: RxActive
      dir_q == 1 and dir_qq == 0 and nxt_q == 1 ->
        {rxcmd, 1, rx_data, 0, 0, 0, rx_active, pkts}

      dir_q == 1 and dir_qq == 1 and rd_slot == 0 and nxt_q == 1 ->
        {rxcmd, rx_active, data_q, 1, 0, rx_err, rx_active, pkts}

      # an RX CMD: RxActive dropped, RxActive raised, or (RxError) the error kept
      dir_q == 1 and dir_qq == 1 and rd_slot == 0 and rx_active == 1 and not line_active and
          not rx_error ->
        {data_q, 0, rx_data, 0, 1, rx_err, rx_active, pkts}

      dir_q == 1 and dir_qq == 1 and rd_slot == 0 and rx_active == 0 and line_active ->
        {data_q, 1, rx_data, 0, 0, 0, rx_active, pkts}

      dir_q == 1 and dir_qq == 1 and rd_slot == 0 ->
        {data_q, rx_active, rx_data, 0, 0, if(rx_error, do: 1, else: rx_err), rx_active, pkts}

      # the PHY released the bus: the packet is over
      rx_active == 1 and dir_q == 0 and dir_qq == 1 ->
        {rxcmd, 0, rx_data, 0, 1, rx_err, rx_active, pkts}

      true ->
        {rxcmd, rx_active, rx_data, 0, 0, rx_err, rx_active, pkts}
    end
  end

  # ---- the link ----
  # input:  {{dir, nxt, data}, {data_q, dir_q, nxt_q, dir_qq}, {reg_req, reg_we, reg_addr, reg_wdata},
  #          {tx_valid, tx_data, tx_last}, rst}: the pads raw and registered, the domain's reset
  # state:  {t, pulses, reg, r}
  #   pulses = {stp, reg_done, tx_done, tx_abort}
  #   reg    = {reg_pend, we, addr, wdata, rdata}: the pending register access, kept until done so that an
  #            interrupted one is retried
  # output: {data_o, data_oe, stp, reg_done, reg_rdata, tx_ack, tx_done, tx_abort,
  #          rxcmd, rx_active, rx_data, rx_valid, rx_end, rx_err, dbg}
  defhls link(
           {{dir, nxt, _data}, {data_q, dir_q, nxt_q, dir_qq},
            {reg_req, reg_we, reg_addr, reg_wdata}, {tx_valid, tx_data, tx_last}, rst} ::
             {{u1, u1, u8}, {u8, u1, u1, u1}, {u1, u1, u6, u8}, {u1, u8, u1}, u1},
           {t, {stp, reg_done, tx_done, tx_abort}, {pend, we, addr, wdata, rdata}, r} ::
             {{u3, u1, u8, u1, u8, u1, u5, u1}, {u1, u1, u1, u1}, {u1, u1, u6, u8, u8},
              {u8, u1, u8, u1, u1, u1, u1, u7}}
         ) ::
           {{u8, u1, u1, u1, u8, u1, u1, u1, u8, u1, u8, u1, u1, u1, u16},
            {{u3, u1, u8, u1, u8, u1, u5, u1}, {u1, u1, u1, u1}, {u1, u1, u6, u8, u8},
             {u8, u1, u8, u1, u1, u1, u1, u7}}} do
    {st, drive_en, data_o, pkt_last, pkt_wait, rd_turn, wait_cnt, wr_nxt2} = t
    {rxcmd, rx_active, rx_data, rx_valid, rx_end, rx_err, _rx_active_d, rx_pkts} = r
    # the link may start only when it owns the bus and no turnaround is pending
    bus_free = if dir == 0 and dir_q == 0, do: 1, else: 0

    {t2, pulses, clear, rdata2} =
      case st do
        @idle ->
          idle(t, {bus_free, pend, we, addr, tx_valid, tx_data, tx_last, rdata})

        @reg_cmd ->
          reg_cmd(t, {dir, nxt, we, wdata, rdata})

        @reg_data ->
          reg_data(t, {dir, nxt, rdata})

        @pkt ->
          pkt(t, {dir, nxt, tx_data, tx_last, rdata})

        @stp ->
          stp(t, rdata)

        @rd_wait ->
          rd_wait(t, {dir, dir_q, dir_qq, nxt_q, data_q, rdata})

        _ ->
          {{@idle, drive_en, data_o, pkt_last, pkt_wait, rd_turn, wait_cnt, wr_nxt2},
           {0, 0, 0, 0}, 0, rdata}
      end

    reg2 =
      cond do
        clear == 1 -> {0, we, addr, wdata, rdata2}
        reg_req == 1 and pend == 0 -> {1, reg_we, reg_addr, reg_wdata, rdata2}
        true -> {pend, we, addr, wdata, rdata2}
      end

    rd_slot = if st == @rd_wait and rd_turn == 1, do: 1, else: 0
    r2 = receive(r, {dir_q, dir_qq, nxt_q, data_q, rd_slot})

    data_oe = if drive_en == 1 and dir == 0 and dir_q == 0, do: 1, else: 0

    # no byte taken in reset: the state does not move there, so the source must not advance either
    tx_ack =
      cond do
        rst == 1 -> 0
        st == @idle and bus_free == 1 and pend == 0 and tx_valid == 1 -> 1
        st == @pkt and dir == 0 and nxt == 1 and pkt_last == 0 -> 1
        true -> 0
      end

    dbg =
      rx_pkts ||| wr_nxt2 <<< 7 ||| rx_active <<< 8 ||| nxt_q <<< 9 ||| dir_q <<< 10 |||
        drive_en <<< 11 ||| pend <<< 12 ||| st <<< 13

    {{data_o, data_oe, stp, reg_done, rdata, tx_ack, tx_done, tx_abort, rxcmd, rx_active, rx_data,
      rx_valid, rx_end, rx_err, dbg}, {t2, pulses, reg2, r2}}
  end

  # ---- the block in the package EHLS.USBHost (lib/hls_usb_host.ex), its ports the package's wires; with phy: "ulpi" ----

  EHLS.USBHost.on_phy "ulpi" do
    definstance ulpi_link, on: :fpga do
      clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

      dir = input(:dir, clock: :ulpi)
      nxt = input(:nxt, clock: :ulpi)
      data = input(:data, clock: :ulpi)
      # the pad registers, outside the reset (the PHY drives the bus at power-on: DIR high)
      dir_q = dir |> reg(:ulpi, initial: 1, reset: false)

      pads_q =
        {data |> reg(:ulpi, initial: 0, reset: false), dir_q,
         nxt |> reg(:ulpi, initial: 0, reset: false),
         dir_q |> reg(:ulpi, initial: 1, reset: false)}

      {{dir, nxt, data}, pads_q,
       {input(:reg_req, clock: :ulpi), input(:reg_we, clock: :ulpi),
        input(:reg_addr, clock: :ulpi), input(:reg_wdata, clock: :ulpi)},
       {input(:tx_valid, clock: :ulpi), input(:tx_data, clock: :ulpi),
        input(:tx_last, clock: :ulpi)}, reset(:ulpi)}
      |> to_clocked(:ulpi)
      |> transform({0, 0, 0, 0}, &link/2, output: :comb)
      |> output([
        :data,
        :data_oe,
        :stp,
        :reg_done,
        :reg_rdata,
        :tx_ack,
        :tx_done,
        :tx_abort,
        :rxcmd,
        :rx_active,
        :rx_data,
        :rx_valid,
        :rx_end,
        :rx_err,
        :link_dbg_u
      ])
    end
  end
end
