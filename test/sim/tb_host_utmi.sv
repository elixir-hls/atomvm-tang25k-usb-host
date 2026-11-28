// tb_host_utmi.sv: the host's link on the soft PHY's UTMI, end to end (sh run.sh):
//   host:   utmi_host_link -> UsbPhy
//   device: UsbDevice -> UsbPhy
// through a line model (8 line bits per 60 MHz clock, LAT clocks each way). Checks: attach (J), reset
// (SE0), the device's chirp K, the host's K-J, HS, GET_DESCRIPTOR (SETUP / DATA0 / ACK, IN / DATA1 / ACK)
// with the descriptor's bytes. The PHY is UsbPhy as in gateware/rtl/softphy/ (UTMI side); the line
// side of the board (IDES16 / OSER16, CDR) is not in this model.
`timescale 1ns/1ps
module tb_host_utmi;
    localparam LAT = 6;
    reg clk = 0; always #8.333 clk = ~clk;
    reg rst = 1;
    integer errors = 0;
    integer cyc = 0; always @(posedge clk) cyc <= cyc + 1;

    // ======================= host =======================
    reg  reg_req = 0, reg_we = 0; reg [5:0] reg_addr = 0; reg [7:0] reg_wdata = 0;
    wire reg_done; wire [7:0] reg_rdata;
    reg  tx_valid = 0, tx_last = 0; reg [7:0] tx_data = 0;
    wire tx_ack, tx_done, tx_abort;
    wire [7:0] rxcmd, rx_data; wire rxcmd_valid, rx_active, rx_valid, rx_end, rx_err, busy; wire [15:0] dbg;
    logic [7:0] h_rx_dp, h_rx_dn, h_rx_dd; wire [7:0] h_tx_dp, h_tx_dn; wire h_tx_oe;
    wire h_pu_dp, h_pu_dn, h_term_dp, h_term_dn, h_pd_dp, h_pd_dm;
    wire [7:0] h_u_out, h_u_in; wire h_u_txvalid, h_u_txready, h_u_rxactive, h_u_rxvalid, h_u_rxerror, h_u_termsel, h_phy_rst, h_vbus;
    wire [1:0] h_u_linestate, h_u_opmode, h_u_xcvr; wire [1:0] h_pds;
    utmi_host_link u_link(.clk(clk), .rst(rst),
        .reg_req(reg_req), .reg_we(reg_we), .reg_addr(reg_addr), .reg_wdata(reg_wdata),
        .reg_done(reg_done), .reg_rdata(reg_rdata),
        .tx_valid(tx_valid), .tx_data(tx_data), .tx_last(tx_last), .tx_ack(tx_ack),
        .tx_done(tx_done), .tx_abort(tx_abort),
        .rxcmd(rxcmd), .rxcmd_valid(rxcmd_valid), .rx_active(rx_active), .rx_data(rx_data),
        .rx_valid(rx_valid), .rx_end(rx_end), .rx_err(rx_err), .busy(busy), .dbg(dbg),
        .utmi_data_out(h_u_out), .utmi_txvalid(h_u_txvalid), .utmi_txready(h_u_txready),
        .utmi_data_in(h_u_in), .utmi_rxactive(h_u_rxactive), .utmi_rxvalid(h_u_rxvalid),
        .utmi_rxerror(h_u_rxerror), .utmi_linestate(h_u_linestate),
        .utmi_opmode(h_u_opmode), .utmi_xcvrselect(h_u_xcvr), .utmi_termselect(h_u_termsel),
        .phy_reset(h_phy_rst), .drv_vbus(h_vbus), .pulldowns(h_pds));
    assign {h_pd_dm, h_pd_dp} = h_pds;
    // the host's PHY as built (usb_phy_gowin_sl LITE: SE0_WORD = 1)
    UsbPhy #(.W(8), .FS_CLOCKS_PER_BIT(5), .LS_CLOCKS_PER_BIT(40), .SE0_WORD(1)) u_hphy(.i_clk(clk), .i_rst(h_phy_rst),
        .i_utmi_data_out(h_u_out), .i_utmi_txvalid(h_u_txvalid), .o_utmi_txready(h_u_txready),
        .o_utmi_data_in(h_u_in), .o_utmi_rxactive(h_u_rxactive), .o_utmi_rxvalid(h_u_rxvalid),
        .o_utmi_rxerror(h_u_rxerror), .o_utmi_linestate(h_u_linestate),
        .i_utmi_opmode(h_u_opmode), .i_utmi_xcvrselect(h_u_xcvr), .i_utmi_termselect(h_u_termsel),
        .i_rx_dp(h_rx_dp), .i_rx_dn(h_rx_dn), .i_rx_dd(h_rx_dd), .i_rx_dd_valid(1'b1),
        .o_tx_dp(h_tx_dp), .o_tx_dn(h_tx_dn), .o_tx_oe(h_tx_oe),
        .o_pullup_dp_en(h_pu_dp), .o_pullup_dn_en(h_pu_dn), .o_term_dp_en(h_term_dp), .o_term_dn_en(h_term_dn));


    // ======================= device =======================
    wire [7:0] du_out, du_in; wire du_txvalid, du_txready, du_rxactive, du_rxvalid, du_rxerror, du_termsel;
    wire [1:0] du_linestate, du_opmode, du_xcvr;
    wire hs, configured, suspended, bus_reset, sof; wire [6:0] address; wire [10:0] frame; wire [15:0] vreg;
    wire rxv; wire [7:0] rxd; wire txr;
    UsbDevice #(.HS_CAPABLE(1'b1), .CLK_PER_US(60)) u_dev(.i_clk(clk), .i_rst(rst),
        .o_utmi_data_out(du_out), .o_utmi_txvalid(du_txvalid), .i_utmi_txready(du_txready),
        .i_utmi_data_in(du_in), .i_utmi_rxactive(du_rxactive), .i_utmi_rxvalid(du_rxvalid),
        .i_utmi_rxerror(du_rxerror), .i_utmi_linestate(du_linestate),
        .o_utmi_opmode(du_opmode), .o_utmi_xcvrselect(du_xcvr), .o_utmi_termselect(du_termsel),
        .o_high_speed(hs), .o_configured(configured), .o_suspended(suspended), .o_reset(bus_reset),
        .o_address(address), .o_frame(frame), .o_sof(sof), .o_vendor_reg(vreg), .i_vendor_status(32'h0),
        .o_rx_valid(rxv), .o_rx_data(rxd), .i_rx_ready(1'b1), .i_tx_valid(1'b0), .i_tx_data(8'h00), .o_tx_ready(txr));
    // adapter <-> device-side ulpi_link
    logic [7:0] d_rx_dp, d_rx_dn, d_rx_dd; wire [7:0] d_tx_dp, d_tx_dn; wire d_tx_oe;
    wire d_pu_dp, d_pu_dn, d_term_dp, d_term_dn;
    UsbPhy #(.W(8), .FS_CLOCKS_PER_BIT(5), .LS_CLOCKS_PER_BIT(40)) u_dphy(.i_clk(clk), .i_rst(rst),
        .i_utmi_data_out(du_out), .i_utmi_txvalid(du_txvalid), .o_utmi_txready(du_txready),
        .o_utmi_data_in(du_in), .o_utmi_rxactive(du_rxactive), .o_utmi_rxvalid(du_rxvalid),
        .o_utmi_rxerror(du_rxerror), .o_utmi_linestate(du_linestate),
        .i_utmi_opmode(du_opmode), .i_utmi_xcvrselect(du_xcvr), .i_utmi_termselect(du_termsel),
        .i_rx_dp(d_rx_dp), .i_rx_dn(d_rx_dn), .i_rx_dd(d_rx_dd), .i_rx_dd_valid(1'b1),
        .o_tx_dp(d_tx_dp), .o_tx_dn(d_tx_dn), .o_tx_oe(d_tx_oe),
        .o_pullup_dp_en(d_pu_dp), .o_pullup_dn_en(d_pu_dn), .o_term_dp_en(d_term_dp), .o_term_dn_en(d_term_dn));

    // ======================= line =======================
    reg [7:0] h_q_dp [0:LAT-1], h_q_dn [0:LAT-1]; reg h_q_oe [0:LAT-1];
    reg [7:0] d_q_dp [0:LAT-1], d_q_dn [0:LAT-1]; reg d_q_oe [0:LAT-1];
    integer i;
    always @(posedge clk) begin
        h_q_dp[0] <= h_tx_dp; h_q_dn[0] <= h_tx_dn; h_q_oe[0] <= h_tx_oe;
        d_q_dp[0] <= d_tx_dp; d_q_dn[0] <= d_tx_dn; d_q_oe[0] <= d_tx_oe;
        for (i = 1; i < LAT; i = i + 1) begin
            h_q_dp[i] <= h_q_dp[i-1]; h_q_dn[i] <= h_q_dn[i-1]; h_q_oe[i] <= h_q_oe[i-1];
            d_q_dp[i] <= d_q_dp[i-1]; d_q_dn[i] <= d_q_dn[i-1]; d_q_oe[i] <= d_q_oe[i-1];
        end
    end
    // idle: J when the device's pull-up is on and no HS termination is (the host board has no pull-up)
    wire idle_j = d_pu_dp && !h_term_dp && !d_term_dp;
    wire [7:0] at_d_dp = h_q_oe[LAT-1] ? h_q_dp[LAT-1] : d_tx_oe ? d_tx_dp : idle_j ? 8'hff : 8'h00;
    wire [7:0] at_d_dn = h_q_oe[LAT-1] ? h_q_dn[LAT-1] : d_tx_oe ? d_tx_dn : 8'h00;
    wire       at_d_act = h_q_oe[LAT-1] | d_tx_oe;
    wire [7:0] at_h_dp = d_q_oe[LAT-1] ? d_q_dp[LAT-1] : h_tx_oe ? h_tx_dp : idle_j ? 8'hff : 8'h00;
    wire [7:0] at_h_dn = d_q_oe[LAT-1] ? d_q_dn[LAT-1] : h_tx_oe ? h_tx_dn : 8'h00;
    wire       at_h_act = d_q_oe[LAT-1] | h_tx_oe;
    wire d_hs = (du_xcvr == 2'b00) && !du_termsel;
    wire h_hs = (h_u_xcvr == 2'b00) && !h_u_termsel;
    always_comb d_rx_dd = at_d_dp;
    always_comb d_rx_dp = d_hs ? (at_d_act ? at_d_dp : 8'h00) : at_d_dp;
    always_comb d_rx_dn = d_hs ? (at_d_act ? ~at_d_dp : 8'h00) : at_d_dn;
    always_comb h_rx_dd = at_h_dp;
    always_comb h_rx_dp = h_hs ? (at_h_act ? at_h_dp : 8'h00) : at_h_dp;
    always_comb h_rx_dn = h_hs ? (at_h_act ? ~at_h_dp : 8'h00) : at_h_dn;

    // ======================= host operations =======================
    task automatic reg_write(input [5:0] a, input [7:0] d);
        integer t;
        begin
            @(negedge clk); reg_req = 1; reg_we = 1; reg_addr = a; reg_wdata = d;
            @(negedge clk); reg_req = 0;
            t = 0; while (!reg_done && t < 2000) begin @(posedge clk); t = t + 1; end
            if (t >= 2000) begin $display("FAIL reg_write %h: no done", a); errors = errors + 1; end
        end
    endtask
    reg [7:0] pkt [0:20000];
    task automatic send(input integer n);
        integer k, t;
        begin
            k = 0;
            @(negedge clk); tx_valid = 1; tx_data = pkt[0]; tx_last = (n == 1);
            while (k < n) begin
                @(posedge clk);
                if (tx_ack) begin
                    k = k + 1; #1;
                    if (k < n) begin tx_data = pkt[k]; tx_last = (k == n - 1); end
                    else begin tx_valid = 0; tx_last = 0; end
                end
            end
            t = 0; while (!tx_done && !tx_abort && t < 5000) begin @(posedge clk); t = t + 1; end
            if (!tx_done) begin $display("FAIL send: no done (abort %0d)", tx_abort); errors = errors + 1; end
        end
    endtask
    function automatic [15:0] crc16(input integer n, input integer from);
        integer a, b; reg [15:0] c; reg [7:0] x;
        begin
            c = 16'hffff;
            for (a = 0; a < n; a = a + 1) begin
                x = pkt[from + a];
                for (b = 0; b < 8; b = b + 1) begin
                    if ((c[0] ^ x[b]) == 1'b1) c = (c >> 1) ^ 16'ha001; else c = c >> 1;
                end
            end
            crc16 = ~c;
        end
    endfunction
    reg [7:0] last_rxcmd = 8'h00;
    always @(posedge clk) if (rxcmd_valid) last_rxcmd <= rxcmd;
    reg [7:0] h_got [0:1023]; integer h_n = 0, h_ends = 0, h_errs = 0;
    always @(posedge clk) begin
        if (rx_valid) begin h_got[h_n] <= rx_data; h_n <= h_n + 1; end
        if (rx_end) begin h_ends <= h_ends + 1; if (rx_err) h_errs <= h_errs + 1; end
    end
    integer d_rxerrs = 0; always @(posedge clk) if (du_rxerror) d_rxerrs <= d_rxerrs + 1;

    task check(input cond, input [8*72-1:0] what);
        begin if (!cond) begin $display("FAIL %0s", what); errors = errors + 1; end else $display("ok   %0s", what); end
    endtask
    task automatic wait_ls(input [1:0] ls, input integer tmo, output integer took);
        integer t;
        begin
            t = 0; while (last_rxcmd[1:0] != ls && t < tmo) begin @(posedge clk); t = t + 1; end
            took = t;
        end
    endtask
    task automatic wait_rx(input integer tmo, output integer took);
        integer t;
        begin
            t = 0; while (h_ends == 0 && t < tmo) begin @(posedge clk); t = t + 1; end
            took = t;
        end
    endtask

    integer t, k, n, s;
    reg [15:0] c;
    initial begin
        repeat (20) @(posedge clk); rst = 0;
        // 1. host FS attach (pull-downs, VBUS), device attaches: J
        reg_write(6'h04, 8'h45); reg_write(6'h0a, 8'h26);
        wait_ls(2'b01, 20000, t);
        check(last_rxcmd[1:0] == 2'b01, "host sees J (device attached)");
        $display("     J after %0d clocks", t);
        repeat (2000) @(posedge clk);

        // 2. bus reset: SE0; the device chirps K after 2.5 us of SE0, for 1.2 ms
        reg_write(6'h04, 8'h50);
        wait_ls(2'b00, 2000, t); check(last_rxcmd[1:0] == 2'b00, "host sees SE0 (reset)");
        wait_ls(2'b10, 5000, t); check(last_rxcmd[1:0] == 2'b10, "host sees the device's chirp K");
        $display("     chirp K %0d clocks after SE0", t);
        s = cyc;
        wait_ls(2'b00, 120000, t);
        check(last_rxcmd[1:0] == 2'b00, "the device's chirp K ended");
        $display("     chirp K lasted %0d clocks (1.2 ms = 72000)", cyc - s);

        // 3. host K-J x 3 (50 us each), as usb_hs_chirp.v sends it
        n = 0; pkt[n] = 8'h40; n = n + 1;
        for (s = 0; s < 3; s = s + 1) begin
            for (k = 0; k < 3000; k = k + 1) begin pkt[n] = 8'h00; n = n + 1; end
            for (k = 0; k < 3000; k = k + 1) begin pkt[n] = 8'hff; n = n + 1; end
        end
        send(n);
        repeat (1000) @(posedge clk);
        check(hs, "device switched to high speed");

        // 4. host HS
        reg_write(6'h04, 8'h40);
        repeat (300) @(posedge clk);

        // 5. SETUP addr 0 ep 0 + DATA0 GET_DESCRIPTOR(device, 64) -> ACK
        pkt[0] = 8'h4d; pkt[1] = 8'h00; pkt[2] = 8'h10; send(3);
        pkt[0] = 8'h43; pkt[1] = 8'h80; pkt[2] = 8'h06; pkt[3] = 8'h00; pkt[4] = 8'h01;
        pkt[5] = 8'h00; pkt[6] = 8'h00; pkt[7] = 8'h40; pkt[8] = 8'h00;
        c = crc16(8, 1); pkt[9] = c[7:0]; pkt[10] = c[15:8];
        h_n = 0; h_ends = 0; h_errs = 0;
        send(11);
        wait_rx(400, t);
        $display("     after SETUP DATA0 (crc %h): %0d bytes [%h], %0d clocks after our STP", c, h_n, h_got[0], t);
        check(h_n == 1 && h_got[0] == 8'hd2 && h_errs == 0, "device ACKed the SETUP");

        // 6. IN addr 0 ep 0 -> DATA1 with the 18-byte device descriptor -> ACK
        repeat (100) @(posedge clk);
        h_n = 0; h_ends = 0; h_errs = 0;
        k = 0;
        for (s = 0; s < 20 && k == 0; s = s + 1) begin
            h_n = 0; h_ends = 0;
            pkt[0] = 8'h49; pkt[1] = 8'h00; pkt[2] = 8'h10; send(3);
            wait_rx(400, t);
            if (h_n > 0 && h_got[0] == 8'h4b) k = 1;
            else begin
                if (h_n > 0) $display("     IN answered %h (try %0d)", h_got[0], s);
                repeat (200) @(posedge clk);
            end
        end
        $display("     IN: %0d bytes, PID %h, %0d clocks after our STP; descriptor %h %h %h %h ... vid %h%h pid %h%h",
                 h_n, h_got[0], t, h_got[1], h_got[2], h_got[3], h_got[4], h_got[10], h_got[9], h_got[12], h_got[11]);
        for (n = 0; n < 18; n = n + 1) pkt[n] = h_got[n + 1];
        c = crc16(18, 0);
        check(h_n == 21 && h_got[0] == 8'h4b && h_got[1] == 8'h12 && h_got[2] == 8'h01 && h_errs == 0,
              "DATA1 with an 18-byte device descriptor");
        check(c == {h_got[20], h_got[19]}, "descriptor CRC16 correct");
        pkt[0] = 8'h42; send(1);
        repeat (500) @(posedge clk);
        $display("     device: rxerror pulses %0d", d_rxerrs);
        check(d_rxerrs == 0, "no receive errors on the device side");

        if (errors == 0) $display("PASS"); else $display("FAILED: %0d", errors);
        $finish;
    end
    initial begin #20000000; $display("TIMEOUT"); $finish; end
endmodule
