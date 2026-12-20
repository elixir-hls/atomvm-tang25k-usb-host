// SPDX-License-Identifier: BSL-1.0
// Copyright Kenta Ida 2026.
// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)
//
// softphy_io: the part of usb_phy_gowin_sl.v (ciniml/fpga_samples rtl/usb/gowin, via pmod-usb-host) that needs
// Gowin's primitives, for boards wired in Gowin's USB 2.0 SoftPHY "Single LVDS" arrangement (IPUG781): one
// bidirectional pair (dx) carries the transmitter and the differential receiver, two comparator pairs (D+ / VREF,
// D- / VREF) and two termination pins (drive low = HS termination). The dx pair is an emulated-differential IOBUF
// (LVCMOS33D): it drives J or K only, so SE0 is made by releasing it and pulling both lines low through the
// termination pins. The PHY's logic (CDR, gearbox, SE0 filter, word buffer, NRZI / stuffing / SYNC / EOP) is the
// package's, in elixir-hls; this module keeps the clocks, their start-up order and the serialisers.
//
// Clocks: FCLK 960 MHz (DDR) = 1.92 Gsps, 4 samples per HS bit; pclk = FCLK / 8 = 120 MHz (CLKDIV). clk60 is a
// CLKDIV / 8 of a 480 MHz output of the same PLL VCO, released together with the pclk divider, so every clk60 edge
// is a pclk edge; ph = 1 in the pclk cycle that ends on a clk60 edge.
//
// Receive: IDES16 on the dx pair's receiver (samples, 16 per pclk, bit 0 earliest), the comparators through
// true-LVDS input buffers to two IDES16 (cdp: D+ high, cdn: D- high). Transmit: 4 line bits per pclk (ser_bits),
// each sent 4 times by an OSER16 at 1.92 Gbps; dx_oen is the pair's output enable (low = drive), se0_drv pulls both
// lines low through the termination pins, as term_dp_en / term_dn_en (HS termination) do.
`timescale 1ns/1ps
module softphy_io (
    input  wire        clk_ref_i,     // 50 MHz (start-up sequencing)
    input  wire        pll_lock_i,
    input  wire        fclk_i,        // 960 MHz (IDES16 / OSER16 FCLK)
    input  wire        fclk480_i,     // 480 MHz, same VCO (clk60 divider)
    output wire        pclk_o,        // 120 MHz
    output wire        clk60_o,       // 60 MHz, its edges on every other pclk edge
    output wire        prst_o,        // pclk reset: the dividers not running yet
    output wire        rst60_o,       // clk60 reset: the same
    output wire        ph_o,          // pclk: 1 in the cycle that ends on a clk60 edge

    output wire [15:0] samples_o,     // pclk: the dx receiver, 16 samples, bit 0 earliest
    output wire [15:0] cdp_o,         // pclk: the D+ comparator (D+ high)
    output wire [15:0] cdn_o,         // pclk: the D- comparator (D- high)
    input  wire [3:0]  ser_bits_i,    // pclk: 4 line levels, bit 0 first
    input  wire        dx_oen_i,      // pclk: the dx pair's output enable, low = drive
    input  wire        se0_drv_i,     // pclk: both lines low through the termination pins
    input  wire        term_dp_en_i,  // clk60: HS termination on D+
    input  wire        term_dn_en_i,  // clk60: HS termination on D-

    inout  wire        usb_dxp_io,    // dx pair, D+ side (LVCMOS33D bidirectional)
    inout  wire        usb_dxn_io,    // dx pair, D- side
    input  wire        usb_rxdp_p_i,  // D+   (comparator pair P)
    input  wire        usb_rxdp_n_i,  // VREF (comparator pair N)
    input  wire        usb_rxdn_p_i,  // VREF (comparator pair P: this board wires the D- pair swapped)
    input  wire        usb_rxdn_n_i,  // D-
    output wire        usb_term_dp_o,
    output wire        usb_term_dn_o
);
    // ---- clocking / reset ----
    // Start-up order: with the FCLKs held off by the DHCEs, release the CLKDIVs and the IDES16 / OSER16 resets, then
    // let the FCLKs through, so that the dividers and the deserialisers' internal word counters all start from the
    // same FCLK edge. (Releasing the IOLOGIC reset from the pclk domain after the clocks run left the IDES16 word
    // boundary in a load-dependent relation to pclk: on Tang Primer 25K about one load in three latched the last
    // samples of each word one word late.)
    reg [3:0] delay_cnt;
    reg       resetn_div, iol_rst, cen;
    always @(posedge clk_ref_i) begin
        if (!pll_lock_i) begin delay_cnt <= 4'd0; resetn_div <= 1'b0; iol_rst <= 1'b1; cen <= 1'b1; end
        else begin
            if (!(&delay_cnt)) delay_cnt <= delay_cnt + 1'b1;
            if (delay_cnt == 4'd4) begin resetn_div <= 1'b1; iol_rst <= 1'b0; end   // clocks still stopped
            if (delay_cnt == 4'd10) cen <= 1'b0;                                   // then start them
        end
    end
    wire fclk, fclk480, pclk, clk60;
    DHCE u_dhce    (.CLKIN(fclk_i),    .CEN(cen), .CLKOUT(fclk));
    DHCE u_dhce_480(.CLKIN(fclk480_i), .CEN(cen), .CLKOUT(fclk480));
    // both dividers leave reset together, so their edges coincide (every clk60 edge is a pclk edge)
    CLKDIV u_clkdiv_p (.HCLKIN(fclk),    .RESETN(resetn_div), .CALIB(1'b0), .CLKOUT(pclk));
    defparam u_clkdiv_p.DIV_MODE = "8";
    CLKDIV u_clkdiv_60(.HCLKIN(fclk480), .RESETN(resetn_div), .CALIB(1'b0), .CLKOUT(clk60));
    defparam u_clkdiv_60.DIV_MODE = "8";
    assign pclk_o  = pclk;
    assign clk60_o = clk60;
    reg [2:0] rst_sync;
    always @(posedge pclk or negedge resetn_div) begin
        if (!resetn_div) rst_sync <= 3'b111; else rst_sync <= {rst_sync[1:0], 1'b0};
    end
    assign prst_o = rst_sync[2];
    reg [2:0] rst60_sync;
    always @(posedge clk60 or negedge resetn_div) begin
        if (!resetn_div) rst60_sync <= 3'b111; else rst60_sync <= {rst60_sync[1:0], 1'b0};
    end
    assign rst60_o = rst60_sync[2];

    // ---- ph = 1 in the pclk cycle that ends on a clk60 edge ----
    // The two dividers run from different FCLKs (960 / 480 MHz) and can start up to one FCLK period apart (1 to
    // 2 ns), so a clk60 edge may lag "its" pclk edge: a pclk toggle sampled by clk60 is then a same-edge hold race
    // (ph came up inverted on some loads). Instead a clk60 toggle is sampled on the pclk falling edge, half a period
    // away from any clk60 edge: it changes in the half cycle after a clk60 edge E, the next pclk rising edge E + T
    // takes it, so the change is seen during [E + T, E + 2T], the cycle that ends on the next clk60 edge.
    reg t60 /* synthesis syn_preserve=1 */;  always @(posedge clk60) t60 <= ~t60;   // (kept apart from other clk60 toggles, which synthesis merged it with)
    reg t60_n; always @(negedge pclk) t60_n <= t60;
    reg t60_p, t60_p2;
    always @(posedge pclk) begin t60_p <= t60_n; t60_p2 <= t60_p; end
    assign ph_o = t60_p != t60_p2;

    // ---- the pads, the deserialisers (1.92 Gsps, Q0 earliest) and the serialiser ----
    wire rx_dd_ib, rx_dp_ib, rx_dn_ib, tx_dx_q;
    wire [15:0] samples, cdp, cdn_q;
    ELVDS_IOBUF u_iobuf_dx (.O(rx_dd_ib), .IO(usb_dxp_io), .IOB(usb_dxn_io), .I(tx_dx_q), .OEN(dx_oen_i));
    TLVDS_IBUF u_ibuf_dp (.I(usb_rxdp_p_i), .IB(usb_rxdp_n_i), .O(rx_dp_ib));
    TLVDS_IBUF u_ibuf_dn (.I(usb_rxdn_p_i), .IB(usb_rxdn_n_i), .O(rx_dn_ib));
    IDES16 u_ides_dx(.D(rx_dd_ib), .FCLK(fclk), .PCLK(pclk), .CALIB(1'b0), .RESET(iol_rst),
        .Q0(samples[0]), .Q1(samples[1]), .Q2(samples[2]), .Q3(samples[3]), .Q4(samples[4]), .Q5(samples[5]),
        .Q6(samples[6]), .Q7(samples[7]), .Q8(samples[8]), .Q9(samples[9]), .Q10(samples[10]), .Q11(samples[11]),
        .Q12(samples[12]), .Q13(samples[13]), .Q14(samples[14]), .Q15(samples[15]));
    IDES16 u_ides_dp(.D(rx_dp_ib), .FCLK(fclk), .PCLK(pclk), .CALIB(1'b0), .RESET(iol_rst),
        .Q0(cdp[0]), .Q1(cdp[1]), .Q2(cdp[2]), .Q3(cdp[3]), .Q4(cdp[4]), .Q5(cdp[5]), .Q6(cdp[6]), .Q7(cdp[7]),
        .Q8(cdp[8]), .Q9(cdp[9]), .Q10(cdp[10]), .Q11(cdp[11]), .Q12(cdp[12]), .Q13(cdp[13]), .Q14(cdp[14]), .Q15(cdp[15]));
    IDES16 u_ides_dn(.D(rx_dn_ib), .FCLK(fclk), .PCLK(pclk), .CALIB(1'b0), .RESET(iol_rst),
        .Q0(cdn_q[0]), .Q1(cdn_q[1]), .Q2(cdn_q[2]), .Q3(cdn_q[3]), .Q4(cdn_q[4]), .Q5(cdn_q[5]), .Q6(cdn_q[6]), .Q7(cdn_q[7]),
        .Q8(cdn_q[8]), .Q9(cdn_q[9]), .Q10(cdn_q[10]), .Q11(cdn_q[11]), .Q12(cdn_q[12]), .Q13(cdn_q[13]), .Q14(cdn_q[14]), .Q15(cdn_q[15]));
    assign samples_o = samples;
    assign cdp_o = cdp;
    // the IBUF -> IDES16 path is dedicated, so the swapped D- pair is inverted here
    assign cdn_o = ~cdn_q;
    OSER16 u_oser_dx(
        .D0(ser_bits_i[0]), .D1(ser_bits_i[0]), .D2(ser_bits_i[0]), .D3(ser_bits_i[0]),
        .D4(ser_bits_i[1]), .D5(ser_bits_i[1]), .D6(ser_bits_i[1]), .D7(ser_bits_i[1]),
        .D8(ser_bits_i[2]), .D9(ser_bits_i[2]), .D10(ser_bits_i[2]), .D11(ser_bits_i[2]),
        .D12(ser_bits_i[3]), .D13(ser_bits_i[3]), .D14(ser_bits_i[3]), .D15(ser_bits_i[3]),
        .FCLK(fclk), .PCLK(pclk), .RESET(iol_rst), .Q(tx_dx_q));
    assign usb_term_dp_o = (term_dp_en_i | se0_drv_i) ? 1'b0 : 1'bz;
    assign usb_term_dn_o = (term_dn_en_i | se0_drv_i) ? 1'b0 : 1'bz;
endmodule
