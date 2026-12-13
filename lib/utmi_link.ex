defmodule EHLS.USBHost.UTMILink do
  @moduledoc """
  The link for the soft PHY (`phy: "soft"`), in elixir-hls on the PHY's 60 MHz clock (`clock_domain(:ulpi)`, the
  package's `ulpi_clk` then being the PHY's clk60): the client side of `EHLS.USBHost.ULPILink` (register access,
  transmit packet port, RX CMD / receive) on the PHY's UTMI. One clocked `transform` whose state is the registers of
  the hand-written `utmi_host_link.v` it replaces (at the tag v0.2.0), outside the domain's reset (`reset: false`,
  the reset an input of the step), as that one kept some of them through reset.

  Registers (the ones the driver uses, as the USB3300 has them, so that it runs unchanged): 0x00-0x03 vendor /
  product ID 0424:0004 (read only), Function Control 0x04 (+1 set, +2 clear), Interface Control 0x07-0x09, OTG
  Control 0x0A-0x0C, USB Interrupt Status 0x13 (VbusValid, SessValid), Debug 0x15 (LineState), Scratch 0x16-0x18.
  Function Control drives the UTMI XcvrSelect / TermSelect / OpMode and Reset (a pulse of the PHY's reset). An access
  takes a few clocks, as on ULPI.

  RX CMD: `{0, 0, RxActive / RxError (01 / 11), VbusState 11, LineState}`, made whenever it changes. A LineState
  change alone is not reported in HS operation (OpMode 00, HS, TermSelect 0): the squelch closes ~200 ns after a
  packet and the host does not use it there.

  Transmit: the client's bytes go through an 8-entry FIFO, so `tx_ack` does not depend on the PHY's TxReady. Byte 0
  is the TXCMD: `0x40 ||| pid` becomes the PID byte `{~pid, pid}`; `0x40` alone (NOPID, the chirp) is dropped and
  the data go out as they are (OpMode RAW is set through Function Control). The UTMI packet starts once the FIFO
  holds 3 bytes or the last one. A TXCMD is not taken while the PHY receives (RxActive), as the ULPI link waits while
  the PHY holds the bus (DIR) and the blocks count on it. `tx_done` pulses when the PHY took the last byte, then no packet starts for 18
  clocks (the inter-packet gap, as the ULPI link's). `tx_abort` never pulses.

  Not as `utmi_host_link.v`: the TXCMD waits for RxActive low.

  Not as on the USB3300: no HostDisconnect in the RX CMD (and no LineState change in HS operation), USB Interrupt
  Status reads VbusValid / SessValid always, `tx_done` comes before the PHY's EOP, and a register request while one
  is running is dropped (the bus reset's and the CPU's accesses never overlap).

  `dbg`: `{cmd, in_pkt, have_last, u_on, count[3:0], packets[7:0]}`, most significant first.
  """
  use EHLS, blocks: [EHLS.USBHost]
  require EHLS.USBHost

  # the gap after a packet (the ULPI link's POST_STP), the FIFO's fill before a packet starts
  @post_stp 18
  @start 3

  # write / set / clear
  defhls upd(cur :: u8, mode :: u2, d :: u8) :: u8 do
    cond do
      mode == 0 -> d
      mode == 1 -> cur ||| d
      mode == 2 -> cur &&& (255 - d)
      true -> cur
    end
  end

  # ---- registers ----
  # regs = {func_ctrl, iface_ctrl, otg_ctrl, scratch, rst_pulse, reg_wait, reg_done, reg_rdata}
  defhls registers({rst, reg_req, reg_we, reg_addr, reg_wdata, linestate} :: {u1, u1, u1, u6, u8, u2},
                   {func, iface, otg, scratch, pulse, wait, _done, rdata} :: {u8, u8, u8, u8, u4, u3, u1, u8}) ::
          {u8, u8, u8, u8, u4, u3, u1, u8} do
    # (the Reset pulse counts down in reset too)
    pulse1 = if pulse != 0, do: pulse - 1, else: pulse
    low = reg_addr &&& 3

    cond do
      rst == 1 ->
        {0x41, 0, 6, 0, pulse1, 0, 0, rdata}

      wait != 0 ->
        {func, iface, otg, scratch, pulse1, wait - 1, if(wait == 1, do: 1, else: 0), rdata}

      reg_req == 1 and reg_we == 1 ->
        cond do
          reg_addr >= 4 and reg_addr <= 6 ->
            # (Reset not kept: a write or set with it pulses)
            f = upd(func, low, reg_wdata)
            {f &&& 0x5F, iface, otg, scratch, if((f &&& 0x20) != 0, do: 15, else: pulse1), 4, 0, rdata}

          reg_addr >= 7 and reg_addr <= 9 ->
            {func, upd(iface, (low + 1) &&& 3, reg_wdata), otg, scratch, pulse1, 4, 0, rdata}

          reg_addr >= 0x0A and reg_addr <= 0x0C ->
            {func, iface, upd(otg, (low + 2) &&& 3, reg_wdata), scratch, pulse1, 4, 0, rdata}

          reg_addr >= 0x16 and reg_addr <= 0x18 ->
            {func, iface, otg, upd(scratch, (low + 2) &&& 3, reg_wdata), pulse1, 4, 0, rdata}

          true ->
            {func, iface, otg, scratch, pulse1, 4, 0, rdata}
        end

      reg_req == 1 ->
        read =
          cond do
            # the USB3300's IDs (0424:0004)
            reg_addr == 0 -> 0x24
            reg_addr == 1 -> 0x04
            reg_addr == 2 -> 0x04
            reg_addr >= 4 and reg_addr <= 6 -> func &&& 0x5F
            reg_addr >= 7 and reg_addr <= 9 -> iface
            reg_addr >= 0x0A and reg_addr <= 0x0C -> otg
            # SessValid, VbusValid
            reg_addr == 0x13 -> 0x06
            reg_addr == 0x15 -> linestate
            reg_addr >= 0x16 and reg_addr <= 0x18 -> scratch
            true -> 0
          end

        {func, iface, otg, scratch, pulse1, 4, 0, read}

      true ->
        {func, iface, otg, scratch, pulse1, wait, 0, rdata}
    end
  end

  # ---- receive / RX CMD ----
  # rx = {rxcmd, rx_active, rx_data, rx_valid, rx_end, rx_err, ls_rep, rxa_d}
  defhls receive({rst, hs_quiet, data_in, rxactive, rxvalid, rxerror, linestate} :: {u1, u1, u8, u1, u1, u1, u2},
                 {rxcmd, rx_active, rx_data, _valid, _end, rx_err, ls_rep, rxa_d} ::
                   {u8, u1, u8, u1, u1, u1, u2, u1}) ::
          {u8, u1, u8, u1, u1, u1, u2, u1} do
    if rst == 1 do
      {0, 0, rx_data, 0, 0, 0, 0, rxactive}
    else
      rising = rxactive == 1 and rxa_d == 0
      falling = rxactive == 0 and rxa_d == 1
      erring = rxerror == 1 and rxactive == 1
      active = cond do
        rising -> 1
        falling -> 0
        true -> rx_active
      end

      err = cond do
        erring -> 1
        rising -> 0
        true -> rx_err
      end

      {data, valid} = if rxvalid == 1 and rxactive == 1, do: {data_in, 1}, else: {rx_data, 0}

      line = if rxactive == 1, do: if(rxerror == 1, do: 3, else: 1), else: 0

      {cmd, rep} =
        if rxactive != rxa_d or erring or (linestate != ls_rep and hs_quiet == 0 and rxactive == 0),
          do: {(line <<< 4) ||| 0x0C ||| linestate, linestate},
          else: {rxcmd, ls_rep}

      {cmd, active, data, valid, if(falling, do: 1, else: 0), err, rep, rxactive}
    end
  end

  # ---- transmit: an 8-entry FIFO of {last, byte} ----
  defhls fifo_at({m0, m1, m2, m3, m4, m5, m6, m7} :: {u9, u9, u9, u9, u9, u9, u9, u9}, i :: u3) :: u9 do
    case i do
      0 -> m0
      1 -> m1
      2 -> m2
      3 -> m3
      4 -> m4
      5 -> m5
      6 -> m6
      _ -> m7
    end
  end

  defhls fifo_put({m0, m1, m2, m3, m4, m5, m6, m7} :: {u9, u9, u9, u9, u9, u9, u9, u9}, i :: u3, v :: u9) ::
          {u9, u9, u9, u9, u9, u9, u9, u9} do
    {if(i == 0, do: v, else: m0), if(i == 1, do: v, else: m1), if(i == 2, do: v, else: m2),
     if(i == 3, do: v, else: m3), if(i == 4, do: v, else: m4), if(i == 5, do: v, else: m5),
     if(i == 6, do: v, else: m6), if(i == 7, do: v, else: m7)}
  end

  # tx = {wp, rp, cmd, in_pkt, have_last, u_on, gap, tx_done, pkts}; what the client gives is taken with tx_ack
  defhls transmit({rst, ack, tx_data, tx_last, txready} :: {u1, u1, u8, u1, u1},
                  {{wp, rp, cmd, in_pkt, have_last, u_on, gap, _done, pkts}, mem} ::
                    {{u4, u4, u1, u1, u1, u1, u5, u1, u8}, {u9, u9, u9, u9, u9, u9, u9, u9}}) ::
          {{u4, u4, u1, u1, u1, u1, u5, u1, u8}, {u9, u9, u9, u9, u9, u9, u9, u9}} do
    if rst == 1 do
      {{0, 0, 1, 0, 0, 0, 0, 0, pkts}, mem}
    else
      count = (wp + 16 - rp) &&& 15
      head = fifo_at(mem, rp &&& 7)
      gap1 = if gap != 0, do: gap - 1, else: gap

      # the client's byte: a TXCMD with a PID becomes the PID byte, NOPID is dropped
      {wp1, cmd1, in_pkt1, have1, mem1} =
        cond do
          ack == 1 and cmd == 1 and (tx_data &&& 15) != 0 ->
            pid = tx_data &&& 15
            {(wp + 1) &&& 15, tx_last, 1 - tx_last, if(tx_last == 1, do: 1, else: have_last),
             fifo_put(mem, wp &&& 7, (tx_last <<< 8) ||| ((15 - pid) <<< 4) ||| pid)}

          ack == 1 and cmd == 1 ->
            {wp, tx_last, 1 - tx_last, have_last, mem}

          ack == 1 and tx_last == 1 ->
            {(wp + 1) &&& 15, 1, 0, 1, fifo_put(mem, wp &&& 7, 0x100 ||| tx_data)}

          ack == 1 ->
            {(wp + 1) &&& 15, cmd, in_pkt, have_last, fifo_put(mem, wp &&& 7, tx_data)}

          true ->
            {wp, cmd, in_pkt, have_last, mem}
        end

      # the UTMI side: a packet starts with START bytes or its last one; the PHY takes a byte with TxReady (an
      # underrun, the client fallen behind, holds it)
      on = if u_on == 0 and (count >= @start or (have_last == 1 and count != 0)), do: 1, else: u_on
      take = u_on == 1 and txready == 1 and count != 0

      cond do
        take and (head >>> 8) == 1 ->
          {{wp1, (rp + 1) &&& 15, cmd1, in_pkt1, 0, 0, @post_stp, 1, pkts + 1}, mem1}

        take ->
          {{wp1, (rp + 1) &&& 15, cmd1, in_pkt1, have1, on, gap1, 0, pkts}, mem1}

        true ->
          {{wp1, rp, cmd1, in_pkt1, have1, on, gap1, 0, pkts}, mem1}
      end
    end
  end

  # ---- the link ----
  # input:  {rst, {reg_req, reg_we, reg_addr, reg_wdata}, {tx_valid, tx_data, tx_last},
  #          {txready, data_in, rxactive, rxvalid, rxerror, linestate}}
  # output: {reg_done, reg_rdata, tx_ack, tx_done, tx_abort, rxcmd, rx_active, rx_data, rx_valid, rx_end, rx_err,
  #          dbg, data_out, txvalid, opmode, xcvrselect, termselect, phy_reset}
  defhls link({rst, {reg_req, reg_we, reg_addr, reg_wdata}, {tx_valid, tx_data, tx_last},
               {txready, data_in, rxactive, rxvalid, rxerror, linestate}} ::
                {u1, {u1, u1, u6, u8}, {u1, u8, u1}, {u1, u8, u1, u1, u1, u2}},
              {regs, rx, tx, mem} ::
                {{u8, u8, u8, u8, u4, u3, u1, u8}, {u8, u1, u8, u1, u1, u1, u2, u1},
                 {u4, u4, u1, u1, u1, u1, u5, u1, u8}, {u9, u9, u9, u9, u9, u9, u9, u9}}) ::
          {{u1, u8, u1, u1, u1, u8, u1, u8, u1, u1, u1, u16, u8, u1, u2, u2, u1, u1},
           {{u8, u8, u8, u8, u4, u3, u1, u8}, {u8, u1, u8, u1, u1, u1, u2, u1},
            {u4, u4, u1, u1, u1, u1, u5, u1, u8}, {u9, u9, u9, u9, u9, u9, u9, u9}}} do
    {func, _iface, _otg, _scratch, pulse, _wait, reg_done, reg_rdata} = regs
    {rxcmd, rx_active, rx_data, rx_valid, rx_end, rx_err, _ls_rep, _rxa_d} = rx
    {wp, rp, cmd, in_pkt, have_last, u_on, gap, tx_done, pkts} = tx
    count = (wp + 16 - rp) &&& 15

    # the client's byte: a TXCMD at once (no packet in progress, the gap over), data while there is room
    tx_ack =
      cond do
        rst == 1 or tx_valid == 0 -> 0
        # (not while the PHY receives: as the ULPI link, which waits while the PHY holds the bus with DIR)
        cmd == 1 and in_pkt == 0 and u_on == 0 and gap == 0 and count == 0 and rxactive == 0 -> 1
        cmd == 0 and in_pkt == 1 and count < 7 -> 1
        true -> 0
      end

    opmode = (func >>> 3) &&& 3
    xcvrselect = func &&& 3
    termselect = (func >>> 2) &&& 1
    hs_quiet = if opmode == 0 and xcvrselect == 0 and termselect == 0, do: 1, else: 0
    phy_reset = if rst == 1 or pulse != 0, do: 1, else: 0
    data_out = fifo_at(mem, rp &&& 7) &&& 0xFF
    dbg = pkts ||| (count <<< 8) ||| (u_on <<< 12) ||| (have_last <<< 13) ||| (in_pkt <<< 14) ||| (cmd <<< 15)

    regs2 = registers({rst, reg_req, reg_we, reg_addr, reg_wdata, linestate}, regs)
    rx2 = receive({rst, hs_quiet, data_in, rxactive, rxvalid, rxerror, linestate}, rx)
    {tx2, mem2} = transmit({rst, tx_ack, tx_data, tx_last, txready}, {tx, mem})

    {{reg_done, reg_rdata, tx_ack, tx_done, 0, rxcmd, rx_active, rx_data, rx_valid, rx_end, rx_err, dbg,
      data_out, u_on, opmode, xcvrselect, termselect, phy_reset},
     {regs2, rx2, tx2, mem2}}
  end

  # ---- the block in the package EHLS.USBHost (lib/hls_usb_host.ex), with phy: "soft" ----

  EHLS.USBHost.on_phy "soft" do
    definstance utmi_link, on: :fpga do
      clock_domain(:ulpi, clock: :ulpi_clk, reset: :ctrl)

      {reset(:ulpi),
       {input(:reg_req, clock: :ulpi), input(:reg_we, clock: :ulpi), input(:reg_addr, clock: :ulpi),
        input(:reg_wdata, clock: :ulpi)},
       {input(:tx_valid, clock: :ulpi), input(:tx_data, clock: :ulpi), input(:tx_last, clock: :ulpi)},
       {input(:utmi_txready, clock: :ulpi), input(:utmi_data_in, clock: :ulpi), input(:utmi_rxactive, clock: :ulpi),
        input(:utmi_rxvalid, clock: :ulpi), input(:utmi_rxerror, clock: :ulpi), input(:utmi_linestate, clock: :ulpi)}}
      |> to_clocked(:ulpi)
      |> transform({{0x41, 0, 6, 0, 0, 0, 0, 0}, {0, 0, 0, 0, 0, 0, 0, 0}, {0, 0, 1, 0, 0, 0, 0, 0, 0},
                    {0, 0, 0, 0, 0, 0, 0, 0}}, &link/2, output: :comb, reset: false)
      |> output([:reg_done, :reg_rdata, :tx_ack, :tx_done, :tx_abort, :rxcmd, :rx_active, :rx_data, :rx_valid,
                 :rx_end, :rx_err, :link_dbg_u, :utmi_data_out, :utmi_txvalid, :utmi_opmode, :utmi_xcvrselect,
                 :utmi_termselect, :utmi_phy_reset])
    end
  end
end
