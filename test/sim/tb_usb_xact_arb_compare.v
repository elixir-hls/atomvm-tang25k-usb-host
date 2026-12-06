// tb_usb_xact_arb_compare.v: usb_xact_arb.v (hand-written) and usb_xact_arb_ehls.v (generated from
// gateware/ehls/usb_xact_arb.ex) side by side on the same random inputs; every output (all combinational)
// compared in every cycle, in reset too, before each rising edge. Both keep the latched CPU command through
// reset, so nothing is masked.
//
// The inputs change in regimes of 64..1023 cycles, each with its own odds for the three requests, the
// engine's busy / done / rx_we, and reset. Counted and required: transactions started for iso, CPU and bulk,
// a CPU command waiting while another owner runs, bulk held back by a CPU start in the same cycle, resets.
`timescale 1ns/1ps
module tb_usb_xact_arb_compare;
    reg clk = 0, rst = 1;
    reg cpu_start = 0, cpu_data1 = 0, iso_req = 0, bulk_req = 0, x_busy = 0, x_done = 0, x_rx_we = 0;
    reg [1:0] cpu_kind = 0;
    reg [6:0] cpu_addr = 0, iso_addr = 0, bulk_addr = 0;
    reg [3:0] cpu_endp = 0, iso_endp = 0, bulk_endp = 0;
    reg [9:0] cpu_len = 0, iso_len = 0;
    reg [22:0] cpu_split = 0, iso_split = 0;

    wire a_x_start, b_x_start, a_x_data1, b_x_data1;
    wire [1:0] a_x_kind, b_x_kind;
    wire [6:0] a_x_addr, b_x_addr;
    wire [3:0] a_x_endp, b_x_endp;
    wire [9:0] a_x_len, b_x_len;
    wire [22:0] a_x_split, b_x_split;
    wire [7:0] a_flags, b_flags;

    usb_xact_arb a (.clk(clk), .rst(rst), .cpu_start(cpu_start), .cpu_kind(cpu_kind), .cpu_addr(cpu_addr),
        .cpu_endp(cpu_endp), .cpu_data1(cpu_data1), .cpu_len(cpu_len), .cpu_split(cpu_split), .cpu_done(a_flags[0]),
        .iso_req(iso_req), .iso_addr(iso_addr), .iso_endp(iso_endp), .iso_len(iso_len), .iso_split(iso_split),
        .iso_go(a_flags[1]), .iso_done(a_flags[2]), .x_from_iso(a_flags[3]),
        .bulk_req(bulk_req), .bulk_addr(bulk_addr), .bulk_endp(bulk_endp), .bulk_go(a_flags[4]), .bulk_done(a_flags[5]),
        .x_start(a_x_start), .x_kind(a_x_kind), .x_addr(a_x_addr), .x_endp(a_x_endp), .x_data1(a_x_data1),
        .x_len(a_x_len), .x_split(a_x_split), .x_busy(x_busy), .x_done(x_done), .x_rx_we(x_rx_we),
        .cpu_rx_we(a_flags[6]), .bulk_rx_we(a_flags[7]));
    usb_xact_arb_ehls b (.clk(clk), .rst(rst), .cpu_start(cpu_start), .cpu_kind(cpu_kind), .cpu_addr(cpu_addr),
        .cpu_endp(cpu_endp), .cpu_data1(cpu_data1), .cpu_len(cpu_len), .cpu_split(cpu_split), .cpu_done(b_flags[0]),
        .iso_req(iso_req), .iso_addr(iso_addr), .iso_endp(iso_endp), .iso_len(iso_len), .iso_split(iso_split),
        .iso_go(b_flags[1]), .iso_done(b_flags[2]), .x_from_iso(b_flags[3]),
        .bulk_req(bulk_req), .bulk_addr(bulk_addr), .bulk_endp(bulk_endp), .bulk_go(b_flags[4]), .bulk_done(b_flags[5]),
        .x_start(b_x_start), .x_kind(b_x_kind), .x_addr(b_x_addr), .x_endp(b_x_endp), .x_data1(b_x_data1),
        .x_len(b_x_len), .x_split(b_x_split), .x_busy(x_busy), .x_done(x_done), .x_rx_we(x_rx_we),
        .cpu_rx_we(b_flags[6]), .bulk_rx_we(b_flags[7]));

    wire [56:0] cmp_a = {a_x_start, a_x_kind, a_x_addr, a_x_endp, a_x_data1, a_x_len, a_x_split, a_flags};
    wire [56:0] cmp_b = {b_x_start, b_x_kind, b_x_addr, b_x_endp, b_x_data1, b_x_len, b_x_split, b_flags};

    integer i, cycles, regime, mismatches = 0, seed = 1, resets = 0;
    integer p_cpu, p_iso, p_bulk, p_busy, p_done, p_rst;
    integer isos = 0, cpus = 0, bulks = 0, cpu_waits = 0, bulk_held = 0;

    always @(posedge clk) if (!rst) begin
        if (a.go_iso) isos = isos + 1;
        if (a.go_cpu) cpus = cpus + 1;
        if (a.go_bulk) bulks = bulks + 1;
        if (a.cpu_pend && a.owner != 2'd0) cpu_waits = cpu_waits + 1;
        if (a.idle && !iso_req && !a.cpu_pend && cpu_start && bulk_req) bulk_held = bulk_held + 1;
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
            cpu_start = $unsigned($random(seed)) % 1000 < p_cpu;
            cpu_kind = $random(seed); cpu_addr = $random(seed); cpu_endp = $random(seed);
            cpu_data1 = $random(seed); cpu_len = $random(seed); cpu_split = $random(seed);
            iso_req = $unsigned($random(seed)) % 1000 < p_iso;
            iso_addr = $random(seed); iso_endp = $random(seed); iso_len = $random(seed); iso_split = $random(seed);
            bulk_req = $unsigned($random(seed)) % 100 < p_bulk;
            bulk_addr = $random(seed); bulk_endp = $random(seed);
            x_busy = $unsigned($random(seed)) % 100 < p_busy;
            x_done = $unsigned($random(seed)) % 100 < p_done;
            x_rx_we = $random(seed);
            #1; clk = 0;
        end
    endtask

    initial begin
        p_cpu = 0; p_iso = 0; p_bulk = 0; p_busy = 0; p_done = 0; p_rst = 1000;
        for (i = 0; i < 4; i = i + 1) tick;
        rst = 0;
        for (regime = 0; regime < 300; regime = regime + 1) begin
            p_cpu = $unsigned($random(seed)) % 100;
            p_iso = $unsigned($random(seed)) % 100;
            p_bulk = $unsigned($random(seed)) % 100;
            p_busy = $unsigned($random(seed)) % 50;
            p_done = $unsigned($random(seed)) % 30;
            p_rst = ($unsigned($random(seed)) % 4 == 0) ? $unsigned($random(seed)) % 10 : 0;
            cycles = 64 + $unsigned($random(seed)) % 960;
            for (i = 0; i < cycles; i = i + 1) tick;
        end
        $display("started iso %0d cpu %0d bulk %0d, cpu waits %0d, bulk held %0d, resets %0d",
                 isos, cpus, bulks, cpu_waits, bulk_held, resets);
        if (mismatches == 0 && isos > 0 && cpus > 0 && bulks > 0 && cpu_waits > 0 && bulk_held > 0 && resets > 0)
            $display("PASS usb_xact_arb: usb_xact_arb_ehls equal in every cycle");
        else
            $display("FAIL usb_xact_arb: %0d mismatches", mismatches);
        $finish;
    end
endmodule
