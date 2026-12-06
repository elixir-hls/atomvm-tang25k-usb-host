// tb_usb_tx_mux_compare.v: usb_tx_mux.v (hand-written) and usb_tx_mux_ehls.v (generated from
// gateware/ehls/usb_tx_mux.ex) side by side on the same random inputs; every output (all combinational)
// compared in every cycle, in reset too, before each rising edge.
//
// The inputs change in regimes of 64..1023 cycles, each with its own odds for the sources' valid bits,
// tx_ack / tx_done / tx_abort and reset, so that each source takes the port (with others waiting) and
// gives it back by done and by abort. Each is counted and must occur.
`timescale 1ns/1ps
module tb_usb_tx_mux_compare;
    reg clk = 0, rst = 1;
    reg [2:0] s_valid = 0, s_last = 0;
    reg [23:0] s_data = 0;
    reg tx_ack = 0, tx_done = 0, tx_abort = 0;

    wire a_tx_valid, b_tx_valid, a_tx_last, b_tx_last;
    wire [7:0] a_tx_data, b_tx_data;
    wire [2:0] a_s_ack, b_s_ack, a_s_done, b_s_done, a_s_abort, b_s_abort;

    usb_tx_mux a (.clk(clk), .rst(rst), .s_valid(s_valid), .s_data(s_data), .s_last(s_last),
        .s_ack(a_s_ack), .s_done(a_s_done), .s_abort(a_s_abort), .tx_valid(a_tx_valid), .tx_data(a_tx_data),
        .tx_last(a_tx_last), .tx_ack(tx_ack), .tx_done(tx_done), .tx_abort(tx_abort));
    usb_tx_mux_ehls b (.clk(clk), .rst(rst), .s_valid(s_valid), .s_data(s_data), .s_last(s_last),
        .s_ack(b_s_ack), .s_done(b_s_done), .s_abort(b_s_abort), .tx_valid(b_tx_valid), .tx_data(b_tx_data),
        .tx_last(b_tx_last), .tx_ack(tx_ack), .tx_done(tx_done), .tx_abort(tx_abort));

    wire [19:0] cmp_a = {a_tx_valid, a_tx_data, a_tx_last, a_s_ack, a_s_done, a_s_abort};
    wire [19:0] cmp_b = {b_tx_valid, b_tx_data, b_tx_last, b_s_ack, b_s_done, b_s_abort};

    integer i, k, cycles, regime, mismatches = 0, seed = 1, resets = 0;
    integer p_valid, p_ack, p_end, p_abort, p_rst;
    integer takes[0:2], dones[0:2], aborts[0:2], waited = 0;

    always @(posedge clk) if (!rst) begin
        if (tx_ack && a.owner == 2'd3 && a.pick != 2'd3) takes[a.pick] = takes[a.pick] + 1;
        if (a.owner != 2'd3 && tx_done && !tx_abort) dones[a.owner] = dones[a.owner] + 1;
        if (a.owner != 2'd3 && tx_abort) aborts[a.owner] = aborts[a.owner] + 1;
        if (a.owner != 2'd3 && a.pick != 2'd3 && a.pick != a.owner) waited = waited + 1;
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
            for (k = 0; k < 3; k = k + 1) begin
                s_valid[k] = $unsigned($random(seed)) % 100 < p_valid;
                s_last[k] = $unsigned($random(seed)) % 4 == 0;
            end
            s_data = $random(seed);
            tx_ack = $unsigned($random(seed)) % 100 < p_ack;
            tx_done = $unsigned($random(seed)) % 100 < p_end;
            tx_abort = $unsigned($random(seed)) % 100 < p_abort;
            #1; clk = 0;
        end
    endtask

    initial begin
        for (k = 0; k < 3; k = k + 1) begin takes[k] = 0; dones[k] = 0; aborts[k] = 0; end
        p_valid = 0; p_ack = 0; p_end = 0; p_abort = 0; p_rst = 1000;
        for (i = 0; i < 4; i = i + 1) tick;
        rst = 0;
        for (regime = 0; regime < 300; regime = regime + 1) begin
            p_valid = $unsigned($random(seed)) % 90;
            p_ack = $unsigned($random(seed)) % 80;
            p_end = $unsigned($random(seed)) % 20;
            p_abort = $unsigned($random(seed)) % 8;
            p_rst = ($unsigned($random(seed)) % 4 == 0) ? $unsigned($random(seed)) % 10 : 0;
            cycles = 64 + $unsigned($random(seed)) % 960;
            for (i = 0; i < cycles; i = i + 1) tick;
        end
        $display("takes %0d/%0d/%0d done %0d/%0d/%0d aborted %0d/%0d/%0d waited %0d resets %0d",
                 takes[0], takes[1], takes[2], dones[0], dones[1], dones[2], aborts[0], aborts[1], aborts[2],
                 waited, resets);
        if (mismatches == 0 && takes[0] > 0 && takes[1] > 0 && takes[2] > 0 && dones[0] > 0 && dones[1] > 0
            && dones[2] > 0 && aborts[0] > 0 && aborts[1] > 0 && aborts[2] > 0 && waited > 0 && resets > 0)
            $display("PASS usb_tx_mux: usb_tx_mux_ehls equal in every cycle");
        else
            $display("FAIL usb_tx_mux: %0d mismatches", mismatches);
        $finish;
    end
endmodule
