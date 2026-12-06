// tb_usb_bulk_in_compare.v: usb_bulk_in.v (hand-written) and usb_bulk_in_ehls.v (generated from
// gateware/ehls/usb_bulk_in.ex) side by side on the same random inputs; every output compared in every cycle,
// in reset too, before each rising edge. The hand-written banks start at zero, as the generated block RAM's
// initial content does.
//
// The inputs change in regimes of 64..1023 cycles, each with its own odds for en, the arbiter's go / done, the
// answer's PID and flags, RX writes, the reader's ready and reset. Counted and required: packets committed
// (with and without payload), repeats, NAKs, errors, holds after a NAK, banks released by the reader, bytes
// streamed out, both banks full at once, resets.
`timescale 1ns/1ps
module tb_usb_bulk_in_compare;
    reg clk = 0, rst = 1;
    reg en = 0, init_toggle = 0, xgo = 0, xdone = 0, rx_we = 0, m_ready = 0;
    reg [6:0] addr = 0;
    reg [3:0] endp = 0;
    reg [15:0] nak_gap = 0;
    reg [7:0] xpid = 0, rx_wbyte = 0;
    reg [5:0] xflags = 0;
    reg [9:0] xlen = 0;
    reg [8:0] rx_waddr = 0;

    wire a_xreq, b_xreq, a_valid, b_valid, a_toggle, b_toggle;
    wire [7:0] a_data, b_data;
    wire [31:0] a_pkts, b_pkts, a_naks, b_naks;
    wire [15:0] a_errs, b_errs, a_dups, b_dups;

    usb_bulk_in a (.clk(clk), .rst(rst), .en(en), .init_toggle(init_toggle), .addr(addr), .endp(endp),
        .nak_gap(nak_gap), .xreq(a_xreq), .xgo(xgo), .xdone(xdone), .xpid(xpid), .xflags(xflags), .xlen(xlen),
        .rx_we(rx_we), .rx_waddr(rx_waddr), .rx_wbyte(rx_wbyte), .m_valid(a_valid), .m_data(a_data),
        .m_ready(m_ready), .pkts(a_pkts), .naks(a_naks), .errs(a_errs), .dups(a_dups), .toggle(a_toggle));
    usb_bulk_in_ehls b (.clk(clk), .rst(rst), .en(en), .init_toggle(init_toggle), .addr(addr), .endp(endp),
        .nak_gap(nak_gap), .xreq(b_xreq), .xgo(xgo), .xdone(xdone), .xpid(xpid), .xflags(xflags), .xlen(xlen),
        .rx_we(rx_we), .rx_waddr(rx_waddr), .rx_wbyte(rx_wbyte), .m_valid(b_valid), .m_data(b_data),
        .m_ready(m_ready), .pkts(b_pkts), .naks(b_naks), .errs(b_errs), .dups(b_dups), .toggle(b_toggle));

    wire [107:0] cmp_a = {a_xreq, a_valid, a_data, a_pkts, a_naks, a_errs, a_dups, a_toggle};
    wire [107:0] cmp_b = {b_xreq, b_valid, b_data, b_pkts, b_naks, b_errs, b_dups, b_toggle};

    integer i, k, cycles, regime, mismatches = 0, seed = 1, resets = 0;
    integer p_en, p_go, p_done, p_data, p_good, p_we, p_ready, p_rst, p_empty;
    integer commits = 0, empties = 0, dups = 0, naks = 0, errs = 0, holds = 0, releases = 0, bytes = 0, both = 0;

    initial for (k = 0; k < 1024; k = k + 1) a.bank[k] = 8'h00;

    always @(posedge clk) if (!rst) begin
        if (a.commit && xlen != 0) commits = commits + 1;
        if (a.commit && xlen == 0) empties = empties + 1;
        if (xdone && a.inflight && !a.commit && xflags == 0 && (xpid == 8'hC3 || xpid == 8'h4B)) dups = dups + 1;
        if (xdone && a.inflight && xflags == 0 && xpid == 8'h5A) naks = naks + 1;
        if (xdone && a.inflight && !(xflags == 0 && (xpid == 8'hC3 || xpid == 8'h4B || xpid == 8'h5A))) errs = errs + 1;
        if (a.hold != 0 && en && !a.inflight) holds = holds + 1;
        if (a.release_bank) releases = releases + 1;
        if (a_valid && m_ready) bytes = bytes + 1;
        if (a.full == 2'b11) both = both + 1;
    end

    task tick;
        begin
            #8;
            if (cmp_a !== cmp_b) begin
                mismatches = mismatches + 1;
                if (mismatches <= 10)
                    $display("MISMATCH at %0t (after %0d resets): hand %h ehls %h", $time, resets, cmp_a, cmp_b);
            end
            clk = 1; #1;
            rst = $unsigned($random(seed)) % 1000 < p_rst;
            if (rst) resets = resets + 1;
            en = $unsigned($random(seed)) % 100 < p_en;
            init_toggle = $random(seed);
            addr = $random(seed); endp = $random(seed);
            xgo = $unsigned($random(seed)) % 100 < p_go;
            xdone = $unsigned($random(seed)) % 100 < p_done;
            // the answer: DATA0/DATA1, NAK or something else, its flags mostly clean
            k = $unsigned($random(seed)) % 100;
            xpid = k < p_data ? ($random(seed) & 1 ? 8'h4B : 8'hC3) : (k < p_data + 20 ? 8'h5A : $random(seed));
            xflags = $unsigned($random(seed)) % 100 < p_good ? 6'd0 : $random(seed);
            xlen = $unsigned($random(seed)) % 100 < p_empty ? 10'd0 : $unsigned($random(seed)) % 513;
            rx_we = $unsigned($random(seed)) % 100 < p_we;
            rx_waddr = $random(seed); rx_wbyte = $random(seed);
            m_ready = $unsigned($random(seed)) % 100 < p_ready;
            nak_gap = $unsigned($random(seed)) % 8 == 0 ? $unsigned($random(seed)) % 40 : 16'd0;
            #1; clk = 0;
        end
    endtask

    initial begin
        p_en = 0; p_go = 0; p_done = 0; p_data = 0; p_good = 100; p_we = 0; p_ready = 0; p_empty = 0;
        p_rst = 1000;
        for (i = 0; i < 4; i = i + 1) tick;
        rst = 0;
        for (regime = 0; regime < 300; regime = regime + 1) begin
            p_en = 50 + $unsigned($random(seed)) % 51;
            p_go = $unsigned($random(seed)) % 60;
            p_done = $unsigned($random(seed)) % 40;
            p_data = $unsigned($random(seed)) % 80;
            p_good = 70 + $unsigned($random(seed)) % 31;
            p_we = $unsigned($random(seed)) % 80;
            p_ready = $unsigned($random(seed)) % 101;
            p_empty = $unsigned($random(seed)) % 20;
            p_rst = ($unsigned($random(seed)) % 4 == 0) ? $unsigned($random(seed)) % 10 : 0;
            cycles = 64 + $unsigned($random(seed)) % 960;
            for (i = 0; i < cycles; i = i + 1) tick;
        end
        $display("commits %0d (empty %0d), dups %0d, naks %0d, errs %0d, holds %0d, releases %0d, bytes %0d, both full %0d, resets %0d",
                 commits, empties, dups, naks, errs, holds, releases, bytes, both, resets);
        if (mismatches == 0 && commits > 0 && empties > 0 && dups > 0 && naks > 0 && errs > 0 && holds > 0 &&
            releases > 0 && bytes > 0 && both > 0 && resets > 0)
            $display("PASS usb_bulk_in: usb_bulk_in_ehls equal in every cycle");
        else
            $display("FAIL usb_bulk_in: %0d mismatches", mismatches);
        $finish;
    end
endmodule
