// tb_usb_hs_chirp_compare.v: usb_hs_chirp.v (hand-written) and usb_hs_chirp_ehls.v (generated from
// gateware/ehls/usb_hs_chirp.ex) side by side on the same random inputs; every output compared in every
// cycle, in reset too, before each rising edge. Both keep fires, aborted and the phase counters through
// reset, so nothing is masked.
//
// The line alternates between runs of K and of other states, the K runs around the 1860-cycle filter
// (shorter, longer, and long enough to saturate the run counter now and then); the phases are short (1..12
// bytes, seg_len 0 too) so that a chirp sends many pairs. arm, min_pairs, tx_ack / tx_done / tx_abort and
// reset change in regimes. Counted and required: fires, chirps ended by tx_last, chirps aborted, K seen,
// the pair counter saturated, arm rising edges, resets.
`timescale 1ns/1ps
module tb_usb_hs_chirp_compare;
    reg clk = 0, rst = 1;
    reg arm = 0, tx_ack = 0, tx_done = 0, tx_abort = 0;
    reg [1:0] linestate = 0;
    reg [15:0] seg_len = 16'd3;
    reg [2:0] min_pairs = 3'd3;

    wire a_tx_valid, b_tx_valid, a_tx_last, b_tx_last, a_k_seen, b_k_seen, a_aborted, b_aborted;
    wire a_busy, b_busy;
    wire [7:0] a_tx_data, b_tx_data, a_fires, b_fires;

    usb_hs_chirp a (.clk(clk), .rst(rst), .arm(arm), .linestate(linestate), .seg_len(seg_len),
        .min_pairs(min_pairs), .tx_valid(a_tx_valid), .tx_data(a_tx_data), .tx_last(a_tx_last),
        .tx_ack(tx_ack), .tx_done(tx_done), .tx_abort(tx_abort), .fires(a_fires), .k_seen(a_k_seen),
        .aborted(a_aborted), .busy(a_busy));
    usb_hs_chirp_ehls b (.clk(clk), .rst(rst), .arm(arm), .linestate(linestate), .seg_len(seg_len),
        .min_pairs(min_pairs), .tx_valid(b_tx_valid), .tx_data(b_tx_data), .tx_last(b_tx_last),
        .tx_ack(tx_ack), .tx_done(tx_done), .tx_abort(tx_abort), .fires(b_fires), .k_seen(b_k_seen),
        .aborted(b_aborted), .busy(b_busy));

    wire [21:0] cmp_a = {a_tx_valid, a_tx_data, a_tx_last, a_fires, a_k_seen, a_aborted, a_busy};
    wire [21:0] cmp_b = {b_tx_valid, b_tx_data, b_tx_last, b_fires, b_k_seen, b_aborted, b_busy};

    integer i, cycles, regime, mismatches = 0, seed = 1, resets = 0, run = 0;
    integer p_arm, p_ack, p_done, p_abort, p_rst, k_long;
    integer fires = 0, lasts = 0, aborts = 0, k_seens = 0, saturated = 0, arm_edges = 0, waits = 0;

    always @(posedge clk) if (!rst) begin
        if (a.st == 2'd0 && linestate != 2'b10 && arm && a.k_run >= 1860) fires = fires + 1;
        if (a_tx_last && tx_ack) lasts = lasts + 1;
        if (a.st == 2'd2 && tx_abort) aborts = aborts + 1;
        if (a.st == 2'd0 && linestate == 2'b10 && a.k_run == 16'd1860) k_seens = k_seens + 1;
        if (a.pairs == 3'd7 && a.st == 2'd2) saturated = saturated + 1;
        if (arm && !a.arm_d) arm_edges = arm_edges + 1;
        if (a.st == 2'd3 && (tx_done || tx_abort)) waits = waits + 1;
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
            rst = $unsigned($random(seed)) % 10000 < p_rst;
            if (rst) resets = resets + 1;
            // runs of K and of other line states, K around the filter
            if (run == 0) begin
                if (linestate == 2'b10) begin
                    linestate = $unsigned($random(seed)) % 2 ? 2'b00 : 2'b01;
                    run = 1 + $unsigned($random(seed)) % 200;
                end else begin
                    linestate = 2'b10;
                    run = ($unsigned($random(seed)) % 3 == 0) ? 1 + $unsigned($random(seed)) % 1900
                                                              : 1800 + $unsigned($random(seed)) % k_long;
                end
            end else run = run - 1;
            if ($unsigned($random(seed)) % 1000 < p_arm) arm = ~arm;
            tx_ack = $unsigned($random(seed)) % 100 < p_ack;
            tx_done = $unsigned($random(seed)) % 100 < p_done;
            tx_abort = $unsigned($random(seed)) % 1000 < p_abort;
            #1; clk = 0;
        end
    endtask

    initial begin
        p_arm = 0; p_ack = 0; p_done = 0; p_abort = 0; p_rst = 10000; k_long = 200;
        for (i = 0; i < 4; i = i + 1) tick;
        rst = 0; arm = 1;
        for (regime = 0; regime < 400; regime = regime + 1) begin
            p_arm = $unsigned($random(seed)) % 4;
            p_ack = 50 + $unsigned($random(seed)) % 51;
            p_done = $unsigned($random(seed)) % 30;
            p_abort = $unsigned($random(seed)) % 8;
            p_rst = ($unsigned($random(seed)) % 4 == 0) ? $unsigned($random(seed)) % 10 : 0;
            seg_len = ($unsigned($random(seed)) % 10 == 0) ? 16'd0 : 1 + $unsigned($random(seed)) % 12;
            min_pairs = $random(seed);
            k_long = ($unsigned($random(seed)) % 20 == 0) ? 70000 : 200;
            cycles = 500 + $unsigned($random(seed)) % 4000;
            for (i = 0; i < cycles; i = i + 1) tick;
        end
        $display("fires %0d ends %0d aborted %0d k seen %0d saturated %0d arm edges %0d stp waits %0d resets %0d",
                 fires, lasts, aborts, k_seens, saturated, arm_edges, waits, resets);
        if (mismatches == 0 && fires > 0 && lasts > 0 && aborts > 0 && k_seens > 0 && saturated > 0
            && arm_edges > 0 && waits > 0 && resets > 0)
            $display("PASS usb_hs_chirp: usb_hs_chirp_ehls equal in every cycle");
        else
            $display("FAIL usb_hs_chirp: %0d mismatches", mismatches);
        $finish;
    end
endmodule
