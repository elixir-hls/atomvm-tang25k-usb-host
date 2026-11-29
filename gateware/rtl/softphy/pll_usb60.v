// pll_usb60: the soft PHY's 60 MHz from the board's 50 MHz, a Gowin GW5A PLLA (VCO = 50 x 24 =
// 1200 MHz, CLKOUT1 = 1200 / 20 = 60 MHz). pll_hs960 makes the 960 / 480 MHz sampling clocks from it.
// The same settings as ciniml/fpga_samples' pll_usb (its CLKOUT0 240 MHz is not used here), written
// out as the primitive's parameters.
module pll_usb60 (
    input  wire clkin,      // 50 MHz
    output wire clkout,     // 60 MHz
    output wire lock
);
    wire gnd = 1'b0;
    PLLA #(
        .FCLKIN("50"), .IDIV_SEL(1), .FBDIV_SEL(1), .CLKFB_SEL("INTERNAL"),
        .MDIV_SEL(24), .MDIV_FRAC_SEL(0),
        .ODIV0_SEL(5), .ODIV0_FRAC_SEL(0), .ODIV1_SEL(20), .ODIV2_SEL(8), .ODIV3_SEL(8),
        .ODIV4_SEL(8), .ODIV5_SEL(8), .ODIV6_SEL(8),
        .CLKOUT0_EN("TRUE"), .CLKOUT1_EN("TRUE"), .CLKOUT2_EN("FALSE"), .CLKOUT3_EN("FALSE"),
        .CLKOUT4_EN("FALSE"), .CLKOUT5_EN("FALSE"), .CLKOUT6_EN("FALSE"),
        .CLKOUT0_DT_DIR(1'b1), .CLKOUT1_DT_DIR(1'b1), .CLKOUT2_DT_DIR(1'b1), .CLKOUT3_DT_DIR(1'b1),
        .CLK0_IN_SEL(1'b0), .CLK0_OUT_SEL(1'b0), .CLK1_IN_SEL(1'b0), .CLK1_OUT_SEL(1'b0),
        .CLK2_IN_SEL(1'b0), .CLK2_OUT_SEL(1'b0), .CLK3_IN_SEL(1'b0), .CLK3_OUT_SEL(1'b0),
        .CLK4_IN_SEL(2'b00), .CLK4_OUT_SEL(1'b0), .CLK5_IN_SEL(1'b0), .CLK5_OUT_SEL(1'b0),
        .CLK6_IN_SEL(1'b0), .CLK6_OUT_SEL(1'b0),
        .CLKOUT0_PE_COARSE(0), .CLKOUT0_PE_FINE(0), .CLKOUT1_PE_COARSE(0), .CLKOUT1_PE_FINE(4),
        .CLKOUT2_PE_COARSE(1), .CLKOUT2_PE_FINE(0), .CLKOUT3_PE_COARSE(1), .CLKOUT3_PE_FINE(4),
        .CLKOUT4_PE_COARSE(0), .CLKOUT4_PE_FINE(0), .CLKOUT5_PE_COARSE(0), .CLKOUT5_PE_FINE(0),
        .CLKOUT6_PE_COARSE(0), .CLKOUT6_PE_FINE(0),
        .DE0_EN("FALSE"), .DE1_EN("FALSE"), .DE2_EN("FALSE"), .DE3_EN("FALSE"),
        .DE4_EN("FALSE"), .DE5_EN("FALSE"), .DE6_EN("FALSE"),
        .DYN_DPA_EN("TRUE"), .DYN_PE0_SEL("TRUE"), .DYN_PE1_SEL("FALSE"), .DYN_PE2_SEL("FALSE"),
        .DYN_PE3_SEL("FALSE"), .DYN_PE4_SEL("FALSE"), .DYN_PE5_SEL("FALSE"), .DYN_PE6_SEL("FALSE"),
        .RESET_I_EN("FALSE"), .RESET_O_EN("FALSE"),
        .ICP_SEL(6'bXXXXXX), .LPF_RES(3'bXXX), .LPF_CAP(2'b00), .SSC_EN("FALSE"),
        .CLKOUT0_DT_STEP(0), .CLKOUT1_DT_STEP(0), .CLKOUT2_DT_STEP(0), .CLKOUT3_DT_STEP(0)
    ) u_pll (
        .LOCK(lock), .CLKOUT0(), .CLKOUT1(clkout), .CLKOUT2(), .CLKOUT3(), .CLKOUT4(), .CLKOUT5(),
        .CLKOUT6(), .CLKFBOUT(), .MDRDO(), .CLKIN(clkin), .CLKFB(gnd), .RESET(gnd), .PLLPWD(gnd),
        .RESET_I(gnd), .RESET_O(gnd), .PSSEL(3'b000), .PSDIR(gnd), .PSPULSE(gnd),
        .SSCPOL(gnd), .SSCON(gnd), .SSCMDSEL(7'd0), .SSCMDSEL_FRAC(3'd0),
        .MDCLK(gnd), .MDOPC(2'b00), .MDAINC(gnd), .MDWDI(8'd0));
endmodule
