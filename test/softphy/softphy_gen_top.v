// The package's soft PHY with phy: "soft" as one module of the hand-written one's ports, for the comparison:
// softphy_utmi (primitives, PLLs, resets) and the circuits of EHLS.USBHost.SoftFront / SoftLine, written by
// mix ehls.verilog --instance, connected by the package's wires as the build connects them.
module softphy_gen_top (
    input  wire       clk_ref,
    output wire       clk60_o,
    inout  wire       usb_dx_p, usb_dx_n,
    input  wire       usb_cmpdp_p, usb_cmpdp_n, usb_cmpdm_p, usb_cmpdm_n,
    inout  wire       usb_term_dp, usb_term_dn,
    input  wire [7:0] utmi_data_out,
    input  wire       utmi_txvalid,
    output wire       utmi_txready,
    output wire [7:0] utmi_data_in,
    output wire       utmi_rxactive, utmi_rxvalid, utmi_rxerror,
    output wire [1:0] utmi_linestate,
    input  wire [1:0] utmi_opmode, utmi_xcvrselect,
    input  wire       utmi_termselect,
    input  wire       phy_reset,
    output wire       pll_locked
);
    wire        ulpi_clk, usbphy_pclk, usbphy_prst, usbphy_ph, usbphy_rst;
    wire [15:0] usbphy_samples, usbphy_cdp, usbphy_cdn, usbphy_samples_m;
    wire [3:0]  usbphy_ser_bits, usbphy_nbits;
    wire        usbphy_dx_oen, usbphy_se0_drv, usbphy_w_oe, usbphy_term_en;
    wire        usbphy_sq, usbphy_reacq, usbphy_sq_long, usbphy_act, usbphy_gb_valid, usbphy_se0, usbphy_dd;
    wire [4:0]  usbphy_bits;
    wire [7:0]  usbphy_gb_word, usbphy_m_dd, usbphy_m_dp, usbphy_m_dn, usbphy_tx_dp, usbphy_tx_dn;
    wire        usbphy_m_dd_valid, usbphy_tx_oe;
    assign clk60_o = ulpi_clk;

    softphy_utmi u_utmi (.clk_ref(clk_ref), .clk60_o(ulpi_clk), .pclk_o(usbphy_pclk),
        .usb_dx_p(usb_dx_p), .usb_dx_n(usb_dx_n), .usb_cmpdp_p(usb_cmpdp_p), .usb_cmpdp_n(usb_cmpdp_n),
        .usb_cmpdm_p(usb_cmpdm_p), .usb_cmpdm_n(usb_cmpdm_n), .usb_term_dp(usb_term_dp), .usb_term_dn(usb_term_dn),
        .prst_o(usbphy_prst), .ph_o(usbphy_ph), .samples_o(usbphy_samples), .cdp_o(usbphy_cdp), .cdn_o(usbphy_cdn),
        .ser_bits_i(usbphy_ser_bits), .dx_oen_i(usbphy_dx_oen), .se0_drv_i(usbphy_se0_drv),
        .term_en_i(usbphy_term_en), .rst_o(usbphy_rst), .phy_reset(phy_reset), .pll_locked(pll_locked));

    softphy_squelch u_squelch (.usbphy_pclk(usbphy_pclk), .usbphy_samples(usbphy_samples), .usbphy_cdp(usbphy_cdp),
        .usbphy_cdn(usbphy_cdn), .usbphy_w_oe(usbphy_w_oe), .usbphy_samples_m(usbphy_samples_m),
        .usbphy_sq(usbphy_sq), .usbphy_reacq(usbphy_reacq), .usbphy_sq_long(usbphy_sq_long));
    softphy_cdr u_cdr (.usbphy_pclk(usbphy_pclk), .usbphy_prst(usbphy_prst), .usbphy_samples_m(usbphy_samples_m),
        .usbphy_sq(usbphy_sq), .usbphy_reacq(usbphy_reacq), .usbphy_bits(usbphy_bits), .usbphy_nbits(usbphy_nbits));
    softphy_gearbox u_gearbox (.usbphy_pclk(usbphy_pclk), .usbphy_prst(usbphy_prst), .usbphy_bits(usbphy_bits),
        .usbphy_nbits(usbphy_nbits), .usbphy_samples_m(usbphy_samples_m), .usbphy_sq_long(usbphy_sq_long),
        .usbphy_act(usbphy_act), .usbphy_gb_valid(usbphy_gb_valid), .usbphy_gb_word(usbphy_gb_word));
    softphy_se0 u_se0 (.usbphy_pclk(usbphy_pclk), .usbphy_samples(usbphy_samples), .usbphy_cdp(usbphy_cdp),
        .usbphy_cdn(usbphy_cdn), .usbphy_se0(usbphy_se0), .usbphy_dd(usbphy_dd));
    softphy_rxbuf u_rxbuf (.ulpi_clk(ulpi_clk), .usbphy_pclk(usbphy_pclk), .usbphy_prst(usbphy_prst),
        .usbphy_ph(usbphy_ph), .usbphy_act(usbphy_act), .usbphy_dd(usbphy_dd), .usbphy_se0(usbphy_se0),
        .usbphy_gb_valid(usbphy_gb_valid), .usbphy_gb_word(usbphy_gb_word),
        .utmi_termselect(utmi_termselect), .utmi_xcvrselect(utmi_xcvrselect),
        .usbphy_m_dd(usbphy_m_dd), .usbphy_m_dd_valid(usbphy_m_dd_valid), .usbphy_m_dp(usbphy_m_dp),
        .usbphy_m_dn(usbphy_m_dn));
    softphy_serializer u_serializer (.ulpi_clk(ulpi_clk), .usbphy_pclk(usbphy_pclk), .usbphy_ph(usbphy_ph),
        .usbphy_tx_dp(usbphy_tx_dp), .usbphy_tx_dn(usbphy_tx_dn), .usbphy_tx_oe(usbphy_tx_oe),
        .usbphy_dx_oen(usbphy_dx_oen), .usbphy_se0_drv(usbphy_se0_drv), .usbphy_ser_bits(usbphy_ser_bits),
        .usbphy_w_oe(usbphy_w_oe));
    softphy_line u_line (.ulpi_clk(ulpi_clk), .usbphy_pclk(usbphy_pclk), .usbphy_rst(usbphy_rst),
        .usbphy_m_dd(usbphy_m_dd), .usbphy_m_dd_valid(usbphy_m_dd_valid), .usbphy_m_dp(usbphy_m_dp),
        .usbphy_m_dn(usbphy_m_dn), .utmi_data_out(utmi_data_out), .utmi_txvalid(utmi_txvalid),
        .utmi_opmode(utmi_opmode), .utmi_xcvrselect(utmi_xcvrselect), .utmi_termselect(utmi_termselect),
        .utmi_txready(utmi_txready), .utmi_data_in(utmi_data_in), .utmi_rxactive(utmi_rxactive),
        .utmi_rxvalid(utmi_rxvalid), .utmi_rxerror(utmi_rxerror), .utmi_linestate(utmi_linestate),
        .usbphy_tx_dp(usbphy_tx_dp), .usbphy_tx_dn(usbphy_tx_dn), .usbphy_tx_oe(usbphy_tx_oe),
        .usbphy_term_en(usbphy_term_en));
endmodule
