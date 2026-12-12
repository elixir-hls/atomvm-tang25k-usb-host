// softphy_utmi: the soft USB 2.0 HS PHY (ciniml/fpga_samples' UsbPhy behind usb_phy_gowin_sl, 4x
// oversampling with IDES16 / OSER16, LITE: UsbCdr and the smaller transmitter) with its UTMI brought out
// for the host's utmi_host_link (placed by the Python host at the tag python-reference).
//   utmi_host_link (clk60) --UTMI--> usb_phy_gowin_sl (CMP1=0, CMP_DN_INV=1, SE0_REG=1) --> the pins
// Line: D+ / D- through 100R, two LVDS comparators against VREF (the D- pair wired the other way
// round), 36R terminations switched by two pins; no pull-up (a host), VBUS from the board.
// Clocks: clk_ref 50 MHz -> pll_usb60 (60 MHz) -> pll_hs960 (960 / 480 MHz) -> the PHY's CLKDIVs
// (pclk 120 MHz, clk60 60 MHz); the constraints were in gateware/softphy.py, at the tag python-reference.
module softphy_utmi (
    input  wire        clk_ref,        // 50 MHz
    output wire        clk60_o,        // the PHY's 60 MHz: the host's link clock

    inout  wire        usb_dx_p,       // D+ (through 100R)
    inout  wire        usb_dx_n,       // D-
    input  wire        usb_cmpdp_p,    // D+ comparator: D+
    input  wire        usb_cmpdp_n,    //                VREF
    input  wire        usb_cmpdm_p,    // D- comparator: VREF
    input  wire        usb_cmpdm_n,    //                D-
    inout  wire        usb_term_dp,    // 36R termination, D+
    inout  wire        usb_term_dn,    // 36R termination, D-

    // UTMI (clk60)
    input  wire [7:0]  utmi_data_out,
    input  wire        utmi_txvalid,
    output wire        utmi_txready,
    output wire [7:0]  utmi_data_in,
    output wire        utmi_rxactive,
    output wire        utmi_rxvalid,
    output wire        utmi_rxerror,
    output wire [1:0]  utmi_linestate,
    input  wire [1:0]  utmi_opmode,
    input  wire [1:0]  utmi_xcvrselect,
    input  wire        utmi_termselect,
    input  wire        phy_reset,      // any clock
    output wire        pll_locked
);
    wire pll_lock, os_lock, rst60;
    wire pll_60m /* synthesis syn_keep=1 */;
    wire os_f960, os_f480, clk60, os_pclk;
    assign clk60_o = clk60;
    assign pll_locked = pll_lock & os_lock;
    pll_usb60 u_pll(.clkin(clk_ref), .clkout(pll_60m), .lock(pll_lock));
    pll_hs960 u_pll_os(.lock(os_lock), .clkout0(os_f960), .clkout1(os_f480), .clkin(pll_60m));

    reg [2:0] pr_s; always @(posedge clk60) pr_s <= {pr_s[1:0], phy_reset};
    reg [3:0] rst_sr;
    always @(posedge clk60) rst_sr <= {rst_sr[2:0], ~pll_lock | ~os_lock | rst60 | pr_s[2]};
    wire rst = rst_sr[3];

    usb_phy_gowin_sl #(.CMP1(0), .CMP_DN_INV(1), .SE0_REG(1), .LITE(1), .CDR(1)) u_phy(
        .clk_ref_i(clk_ref), .rstn_ref_i(1'b1), .pll_lock_i(os_lock & pll_lock),
        .fclk_i(os_f960), .fclk480_i(os_f480), .pclk_o(os_pclk), .clk60_o(clk60), .rst60_o(rst60), .rst_i(rst),
        .i_scan_freeze(1'b0), .i_scan_ofs(1'b0), .i_scan_class(2'd0), .i_hist_run(1'b0), .o_hist(),
        .o_samples(), .o_cmp_dbg(), .o_tx_oe(), .o_mon_line(), .o_cdr_in(),
        .utmi_data_out_i(utmi_data_out), .utmi_txvalid_i(utmi_txvalid), .utmi_txready_o(utmi_txready),
        .utmi_data_in_o(utmi_data_in), .utmi_rxactive_o(utmi_rxactive), .utmi_rxvalid_o(utmi_rxvalid),
        .utmi_rxerror_o(utmi_rxerror), .utmi_linestate_o(utmi_linestate),
        .utmi_opmode_i(utmi_opmode), .utmi_xcvrselect_i(utmi_xcvrselect), .utmi_termselect_i(utmi_termselect),
        .usb_dxp_io(usb_dx_p), .usb_dxn_io(usb_dx_n),
        .usb_rxdp_p_i(usb_cmpdp_p), .usb_rxdp_n_i(usb_cmpdp_n),
        .usb_rxdn_p_i(usb_cmpdm_p), .usb_rxdn_n_i(usb_cmpdm_n),
        .usb_pullup_en_o(), .usb_term_dp_o(usb_term_dp), .usb_term_dn_o(usb_term_dn),
        .usb_term_dp_i(usb_term_dp), .usb_term_dn_i(usb_term_dn));

endmodule
