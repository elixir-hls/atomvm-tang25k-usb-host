// Two soft PHYs on the same line and the same link: `a` the hand-written one of the tag v0.3.0 (its modules
// renamed orig_*), `b` the one of this checkout (softphy_utmi). Every output (UTMI, the dx pair as driven, the
// termination pins) is compared at every pclk edge once both are out of reset; the first differences are printed.
//
// The line: packets from a device model, HS (480 Mbps, 4 samples per bit, a frequency offset and jitter), FS and
// LS, NRZI with bit stuffing, SYNC (HS ones shortened as a hub does) and EOP; short noise bursts; idle gaps. The
// link: transmits of random bytes through UTMI (normal and RAW), as a link would, between the device's packets.
// Phases change the UTMI's XcvrSelect / TermSelect while the line is quiet, and the PHY is reset now and then.
//   +seed=N +hs_us=N +fs_us=N (the lengths of the HS and FS phases)
`timescale 1ps/1ps
module tb;
    localparam SAMPLE = 521;           // ps, 1.92 Gsps (the stand-in PLL's 960 MHz, both edges)
    reg clk_ref = 1'b0;                // 50 MHz-ish: 10 x 2084 ps, edges off the 960 MHz grid
    initial begin #1600 clk_ref = 1'b1; forever begin #10420 clk_ref = 1'b0; #10420 clk_ref = 1'b1; end end

    // ---- the line: device drive, weak idle levels ----
    reg dev_drv = 1'b0, dev_dp = 1'b0, dev_dn = 1'b0;
    reg fs_idle = 1'b0;                // FS / LS: the device's pull-up holds J (FS) or K-like (LS: D- high)
    reg ls_idle = 1'b0;
    wire dxp_a, dxn_a, dxp_b, dxn_b, tdp_a, tdn_a, tdp_b, tdn_b;
    assign (pull1, pull0) dxp_a = fs_idle & ~ls_idle;
    assign (pull1, pull0) dxn_a = ls_idle;
    assign (pull1, pull0) dxp_b = fs_idle & ~ls_idle;
    assign (pull1, pull0) dxn_b = ls_idle;
    assign dxp_a = dev_drv ? dev_dp : 1'bz;
    assign dxn_a = dev_drv ? dev_dn : 1'bz;
    assign dxp_b = dev_drv ? dev_dp : 1'bz;
    assign dxn_b = dev_drv ? dev_dn : 1'bz;
    pullup(tdp_a); pullup(tdn_a); pullup(tdp_b); pullup(tdn_b);

    // ---- the link side ----
    reg  [7:0] data_out = 8'h00;
    reg        txvalid = 1'b0;
    reg  [1:0] opmode = 2'b00, xcvr = 2'b01;
    reg        termsel = 1'b1;
    reg        phy_reset = 1'b1;
    wire       a_txready, b_txready, a_rxactive, b_rxactive, a_rxvalid, b_rxvalid, a_rxerror, b_rxerror;
    wire [7:0] a_data_in, b_data_in;
    wire [1:0] a_ls, b_ls;
    wire       a_clk60, b_clk60, a_lock, b_lock;

    orig_softphy_utmi a (.clk_ref(clk_ref), .clk60_o(a_clk60), .usb_dx_p(dxp_a), .usb_dx_n(dxn_a),
        .usb_cmpdp_p(dxp_a), .usb_cmpdp_n(1'b0), .usb_cmpdm_p(1'b1), .usb_cmpdm_n(dxn_a),
        .usb_term_dp(tdp_a), .usb_term_dn(tdn_a),
        .utmi_data_out(data_out), .utmi_txvalid(txvalid), .utmi_txready(a_txready), .utmi_data_in(a_data_in),
        .utmi_rxactive(a_rxactive), .utmi_rxvalid(a_rxvalid), .utmi_rxerror(a_rxerror), .utmi_linestate(a_ls),
        .utmi_opmode(opmode), .utmi_xcvrselect(xcvr), .utmi_termselect(termsel), .phy_reset(phy_reset),
        .pll_locked(a_lock));
    softphy_gen_top b (.clk_ref(clk_ref), .clk60_o(b_clk60), .usb_dx_p(dxp_b), .usb_dx_n(dxn_b),
        .usb_cmpdp_p(dxp_b), .usb_cmpdp_n(1'b0), .usb_cmpdm_p(1'b1), .usb_cmpdm_n(dxn_b),
        .usb_term_dp(tdp_b), .usb_term_dn(tdn_b),
        .utmi_data_out(data_out), .utmi_txvalid(txvalid), .utmi_txready(b_txready), .utmi_data_in(b_data_in),
        .utmi_rxactive(b_rxactive), .utmi_rxvalid(b_rxvalid), .utmi_rxerror(b_rxerror), .utmi_linestate(b_ls),
        .utmi_opmode(opmode), .utmi_xcvrselect(xcvr), .utmi_termselect(termsel), .phy_reset(phy_reset),
        .pll_locked(b_lock));

    // Registers without a reset or an initial value that only some inputs write start at 0, as on the device
    // (Icarus would keep them X until then); the generated circuits have their initial values
    integer ri;
    initial begin
        for (ri = 0; ri < 4; ri = ri + 1) a.u_phy.rmem[ri] = 8'h00;
        a.u_phy.l_word = 8'h00; a.u_phy.hold = 1'b0; a.u_phy.last_bit = 1'b0;
        a.u_phy.t60 = 1'b0; b.u_utmi.u_io.t60 = 1'b0;     // the clk60 toggle behind ph
    end

    // ---- the comparison ----
    wire pclk = a.u_phy.pclk;
    reg  armed = 1'b0;
    integer errors = 0, checks = 0;
    wire [17:0] ua = {a_txready, a_rxactive, a_rxvalid, a_rxerror, a_data_in, a_ls, 3'b0, a_clk60};
    wire [17:0] ub = {b_txready, b_rxactive, b_rxvalid, b_rxerror, b_data_in, b_ls, 3'b0, b_clk60};
    wire [3:0]  pa = {dxp_a, dxn_a, tdp_a, tdn_a};
    wire [3:0]  pb = {dxp_b, dxn_b, tdp_b, tdn_b};
    // the serialiser's whole input (the pins show one of its 4 line bits a pclk) and the drivers' enables
    wire [5:0]  sa = {a.u_phy.ser_bits, a.u_phy.tx_dx_oen, a.u_phy.se0_drv};
    wire [5:0]  sb = {b.usbphy_ser_bits, b.usbphy_dx_oen, b.usbphy_se0_drv};
    always @(negedge pclk) if (armed) begin
        checks = checks + 1;
        if (ua !== ub || pa !== pb || sa !== sb) begin
            errors = errors + 1;
            if (errors <= 10)
                $display("DIFF t=%0t ns utmi a=%b b=%b pins a=%b b=%b ser a=%b b=%b", $time / 1000, ua, ub, pa, pb, sa, sb);
        end
    end

    // ---- coverage: what `a` received and sent ----
    integer rx_pkts = 0, rx_bytes = 0, rx_errs = 0, tx_pkts = 0, dev_pkts = 0, rx_match = 0;
    reg     a_rxactive_d = 1'b0, a_oe_d = 1'b0;
    reg [7:0] rx_buf [0:63]; integer rx_n = 0;
    reg [7:0] dev_buf [0:63]; integer dev_n = 0;
    integer k; reg same;
    always @(posedge a_clk60) begin
        a_rxactive_d <= a_rxactive;
        if (a_rxactive && !a_rxactive_d) rx_n = 0;
        if (a_rxvalid && a_rxactive) begin rx_bytes = rx_bytes + 1; if (rx_n < 64) rx_buf[rx_n] = a_data_in; rx_n = rx_n + 1; end
        if (a_rxerror) rx_errs = rx_errs + 1;
        if (!a_rxactive && a_rxactive_d) begin
            rx_pkts = rx_pkts + 1;
            same = (rx_n == dev_n);
            for (k = 0; k < 64; k = k + 1) if (k < rx_n && k < dev_n && rx_buf[k] !== dev_buf[k]) same = 0;
            if (same) rx_match = rx_match + 1;
        end
    end

    // ---- the device: line levels on the sample grid (changes half a sample off the sampling edges) ----
    integer seed, seed0, hs_us, fs_us;
    reg     cur_j;                      // NRZI level, 1 = J
    integer ones;
    real    t_next, bit_ps;
    // wait for the next boundary of a bit of bit_ps (with the offset and jitter in it), on the grid
    task wait_bit;
        integer now_ps, target, d;
        begin
            t_next = t_next + bit_ps;
            now_ps = $time;
            target = $rtoi(t_next / SAMPLE) * SAMPLE + SAMPLE / 2;
            if (target <= now_ps) target = now_ps + SAMPLE;
            d = target - now_ps;
            #(d);
        end
    endtask
    // drive a level: J / K by speed (LS swaps), or SE0
    task line(input j, input se0);
        begin
            dev_drv = 1'b1;
            if (se0) begin dev_dp = 1'b0; dev_dn = 1'b0; end
            else if (ls_idle) begin dev_dp = ~j; dev_dn = j; end
            else begin dev_dp = j; dev_dn = ~j; end
        end
    endtask
    task send_bit(input b);            // NRZI: 0 = a transition
        begin
            if (!b) cur_j = ~cur_j;
            line(cur_j, 1'b0);
            wait_bit;
        end
    endtask
    task send_data_bit(input b);       // with stuffing after six ones
        begin
            send_bit(b);
            if (b) begin ones = ones + 1; if (ones == 6) begin send_bit(1'b0); ones = 0; end end
            else ones = 0;
        end
    endtask
    task packet(input integer speed, input integer nbytes, input integer sync_bits);   // speed 0 HS, 1 FS, 2 LS
        integer i, j; reg [7:0] v; real ppm;
        begin
            ppm = ($random(seed) % 1500) * 1.0e-6;     // beyond the 500 ppm of the spec, to make the CDR track
            bit_ps = (speed == 0 ? 2083.33 : speed == 1 ? 83333.3 : 666666.7) * (1.0 + ppm);
            t_next = $time;
            cur_j = 1'b1; ones = 0;
            dev_n = nbytes;
            for (i = 0; i < sync_bits - 1; i = i + 1) send_bit(1'b0);
            send_bit(1'b1); ones = 1;
            for (i = 0; i < nbytes; i = i + 1) begin
                v = $random(seed);
                if (i < 64) dev_buf[i] = v;
                for (j = 0; j < 8; j = j + 1) begin
                    if (speed == 0 && ($random(seed) & 63) == 0) t_next = t_next + (($random(seed) & 1) ? SAMPLE : -SAMPLE);
                    send_data_bit(v[j]);
                end
            end
            if (speed == 0) begin
                send_bit(1'b0); for (i = 0; i < 7; i = i + 1) send_bit(1'b1);      // HS EOP: 0 then 7 ones, no stuffing
                dev_drv = 1'b0;
            end else begin
                line(1'b0, 1'b1); wait_bit; wait_bit;                               // FS / LS EOP: SE0 SE0 J
                line(1'b1, 1'b0); wait_bit;
                dev_drv = 1'b0;
            end
            dev_pkts = dev_pkts + 1;
        end
    endtask
    task noise(input integer samples);
        integer i;
        begin
            for (i = 0; i < samples; i = i + 1) begin
                line($random(seed) & 1, ($random(seed) & 3) == 0);
                #(SAMPLE);
            end
            dev_drv = 1'b0;
        end
    endtask

    // ---- the link: one transmit of n random bytes, as the UTMI wants it ----
    task host_tx(input integer n, input [1:0] mode);
        integer i;
        begin
            @(posedge a_clk60);
            opmode <= mode; txvalid <= 1'b1; data_out <= $random(seed);
            i = 1;
            while (i <= n) begin
                @(posedge a_clk60);
                if (a_txready) begin
                    if (i == n) txvalid <= 1'b0; else data_out <= $random(seed);
                    i = i + 1;
                end
            end
            @(posedge a_clk60); opmode <= 2'b00;
            tx_pkts = tx_pkts + 1;
        end
    endtask
    task quiet(input integer ns);   // wait with the line idle and the transmitter off
        begin
            while (a.u_phy.u_phy.tx_oe || a_rxactive) @(posedge a_clk60);
            #(ns * 1000);
        end
    endtask
    task set_mode(input [1:0] x, input t, input fs, input ls);
        begin
            quiet(2000);
            @(posedge a_clk60); xcvr <= x; termsel <= t;
            fs_idle = fs; ls_idle = ls;
            quiet(2000);
        end
    endtask
    task traffic(input integer speed, input integer us);
        integer t_end, r;
        begin
            t_end = $time / 1000000 + us;
            while ($time / 1000000 < t_end) begin
                r = $random(seed) & 15;
                if (r < 7) begin
                    packet(speed, 1 + ($random(seed) & 15), speed == 0 ? 12 + ($random(seed) & 15) + ($random(seed) & 7) : 8);
                end else if (r < 11) begin
                    host_tx(1 + ($random(seed) & 15), (speed != 0 && ($random(seed) & 7) == 0) ? 2'b10 : 2'b00);
                end else if (r < 13) begin
                    noise(2 + ($random(seed) & 31));
                end
                quiet(speed == 0 ? 100 + ($random(seed) & 1023) : 1000 + ($random(seed) & 4095));
            end
        end
    endtask
    task reset_phy;
        begin
            quiet(500);
            @(posedge a_clk60); phy_reset <= 1'b1;
            repeat (20) @(posedge a_clk60); phy_reset <= 1'b0;
            quiet(1000);
        end
    endtask

    // progress, and a watchdog against a stuck phase
    integer limit_us;
    initial begin
        if (!$value$plusargs("limit_us=%d", limit_us)) limit_us = 20000;
        forever begin
            #(20 * 1000000);
            $display("  %0d us: %0d checks, %0d differences, rx %0d, tx %0d, dev %0d, xcvr %b termsel %b rxa %b oe %b ls %b", $time / 1000000,
                     checks, errors, rx_pkts, tx_pkts, dev_pkts, xcvr, termsel, a_rxactive, a.u_phy.u_phy.tx_oe, a_ls);
            if ($time / 1000000 > limit_us) begin $display("FAIL: watchdog"); $finish; end
        end
    end

    initial begin
        if (!$value$plusargs("seed=%d", seed)) seed = 1;
        seed0 = seed;
        if (!$value$plusargs("hs_us=%d", hs_us)) hs_us = 400;
        if (!$value$plusargs("fs_us=%d", fs_us)) fs_us = 200;
        wait (a_lock && b_lock);
        #2000000;
        phy_reset <= 1'b0;
        #2000000;
        armed = 1'b1;
        set_mode(2'b01, 1'b1, 1'b1, 1'b0);   traffic(1, fs_us);                 // FS
        set_mode(2'b00, 1'b1, 1'b1, 1'b0);                                      // chirp: HS transceiver, FS termination
        host_tx(40, 2'b10); quiet(2000); noise(4000); quiet(2000);
        set_mode(2'b00, 1'b0, 1'b0, 1'b0);   traffic(0, hs_us / 2);             // HS
        reset_phy;                           traffic(0, hs_us / 2);
        set_mode(2'b10, 1'b1, 1'b1, 1'b1);   packet(2, 3, 8); host_tx(3, 2'b00); quiet(20000);   // LS, a little
        set_mode(2'b01, 1'b1, 1'b1, 1'b0);   reset_phy; traffic(1, fs_us / 4);
        set_mode(2'b00, 1'b0, 1'b0, 1'b0);   traffic(0, hs_us / 4);
        #1000000;
        $display("seed %0d: %0d checks, %0d differences; a: rx %0d packets (%0d as sent), %0d bytes, %0d errors; device %0d packets, link %0d transmits",
                 seed0, checks, errors, rx_pkts, rx_match, rx_bytes, rx_errs, dev_pkts, tx_pkts);
        // (and traffic both ways: packets received as sent, the link's transmits)
        if (errors == 0 && checks > 0 && rx_match > 0 && tx_pkts > 0) $display("PASS"); else $display("FAIL");
        $finish;
    end
endmodule
