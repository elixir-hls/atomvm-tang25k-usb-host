// softphy_utmi: the soft USB 2.0 HS PHY's clocks and primitives (after ciniml/fpga_samples' usb_phy_gowin_sl, 4x
// oversampling with IDES16 / OSER16); its logic is the package's, in elixir-hls:
//   link (clk60, EHLS.USBHost.UTMILink) --UTMI--> line coding (clk60, EHLS.USBHost.SoftLine)
//     <--> front end (pclk, EHLS.USBHost.SoftFront) <--> softphy_io (Gowin primitives) <--> the pins
// Line: D+ / D- through 100R, two LVDS comparators against VREF (the D- pair wired the other way
// round), 36R terminations switched by two pins; no pull-up (a host), VBUS from the board.
// Clocks: clk_ref 50 MHz -> pll_usb60 (60 MHz) -> pll_hs960 (960 / 480 MHz) -> the PHY's CLKDIVs
// (pclk 120 MHz, clk60 60 MHz); the constraints are the package's (lib/hls_usb_host.ex).
module softphy_utmi (
    input  wire        clk_ref,        // 50 MHz
    output wire        clk60_o,        // the PHY's 60 MHz: the line coding's and the link's clock
    output wire        pclk_o,         // the PHY's 120 MHz: the front end's clock, every clk60 edge one of its edges

    inout  wire        usb_dx_p,       // D+ (through 100R)
    inout  wire        usb_dx_n,       // D-
    input  wire        usb_cmpdp_p,    // D+ comparator: D+
    input  wire        usb_cmpdp_n,    //                VREF
    input  wire        usb_cmpdm_p,    // D- comparator: VREF
    input  wire        usb_cmpdm_n,    //                D-
    inout  wire        usb_term_dp,    // 36R termination, D+
    inout  wire        usb_term_dn,    // 36R termination, D-

    // pclk
    output wire        prst_o,         // the front end's reset
    output wire        ph_o,           // 1 in the pclk cycle that ends on a clk60 edge
    output wire [15:0] samples_o,      // the dx receiver, 16 samples, bit 0 earliest
    output wire [15:0] cdp_o,          // the D+ comparator
    output wire [15:0] cdn_o,          // the D- comparator
    input  wire [3:0]  ser_bits_i,     // 4 line levels to send, bit 0 first
    input  wire        dx_oen_i,       // the dx pair's output enable, low = drive
    input  wire        se0_drv_i,      // SE0 through the termination pins
    // clk60
    input  wire        term_en_i,      // HS termination (TermSelect 0)
    output wire        rst_o,          // the line coding's reset
    input  wire        phy_reset,      // any clock
    output wire        pll_locked
);
    wire pll_lock, os_lock, rst60;
    wire pll_60m /* synthesis syn_keep=1 */;
    wire os_f960, os_f480, clk60;
    assign clk60_o = clk60;
    assign pll_locked = pll_lock & os_lock;
    pll_usb60 u_pll(.clkin(clk_ref), .clkout(pll_60m), .lock(pll_lock));
    pll_hs960 u_pll_os(.lock(os_lock), .clkout0(os_f960), .clkout1(os_f480), .clkin(pll_60m));

    // the line coding's reset: the PLLs, the dividers, the link's PHY reset
    reg [2:0] pr_s; always @(posedge clk60) pr_s <= {pr_s[1:0], phy_reset};
    reg [3:0] rst_sr;
    always @(posedge clk60) rst_sr <= {rst_sr[2:0], ~pll_lock | ~os_lock | rst60 | pr_s[2]};
    reg rst_phy; always @(posedge clk60) rst_phy <= rst60 | rst_sr[3];
    assign rst_o = rst_phy;

    softphy_io u_io(
        .clk_ref_i(clk_ref), .pll_lock_i(os_lock & pll_lock), .fclk_i(os_f960), .fclk480_i(os_f480),
        .pclk_o(pclk_o), .clk60_o(clk60), .prst_o(prst_o), .rst60_o(rst60), .ph_o(ph_o),
        .samples_o(samples_o), .cdp_o(cdp_o), .cdn_o(cdn_o), .ser_bits_i(ser_bits_i), .dx_oen_i(dx_oen_i),
        .se0_drv_i(se0_drv_i), .term_dp_en_i(term_en_i), .term_dn_en_i(term_en_i),
        .usb_dxp_io(usb_dx_p), .usb_dxn_io(usb_dx_n), .usb_rxdp_p_i(usb_cmpdp_p), .usb_rxdp_n_i(usb_cmpdp_n),
        .usb_rxdn_p_i(usb_cmpdm_p), .usb_rxdn_n_i(usb_cmpdm_n), .usb_term_dp_o(usb_term_dp), .usb_term_dn_o(usb_term_dn));
endmodule
