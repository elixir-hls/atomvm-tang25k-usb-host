// tb_usb_sof_compare.v: usb_sof.v (hand-written) and usb_sof_ehls.v (generated from gateware/ehls/usb_sof.ex)
// side by side on the same random inputs; every output compared in every cycle, in reset too, before each
// rising edge. Both keep the frame number and the counters through reset, so nothing is masked.
//
// The inputs change in regimes of 64..1023 cycles, each with its own odds for en, frame_load, tx_ack /
// tx_done / tx_abort and reset, and its own microframe length (2..40 clocks, so that boundaries come often),
// so that every path is taken: SOFs sent, aborted and sent again, microframes missed while one is pending,
// frame loads, the frame advancing past 7 microframes and wrapping. Each is counted and must occur.
`timescale 1ns/1ps
module tb_usb_sof_compare;
    reg clk = 0, rst = 1;
    reg en = 0, frame_load = 0, tx_ack = 0, tx_done = 0, tx_abort = 0;
    reg [10:0] frame_init = 0;
    reg [15:0] uframe_cyc = 16'd7500;

    wire a_tx_valid, b_tx_valid, a_tx_last, b_tx_last, a_sof_pulse, b_sof_pulse;
    wire [7:0] a_tx_data, b_tx_data;
    wire [10:0] a_frame, b_frame;
    wire [2:0] a_uframe, b_uframe;
    wire [15:0] a_uf_timer, b_uf_timer, a_sent, b_sent, a_missed, b_missed;

    usb_sof a (.clk(clk), .rst(rst), .en(en), .frame_load(frame_load), .frame_init(frame_init),
        .uframe_cyc(uframe_cyc), .tx_valid(a_tx_valid), .tx_data(a_tx_data), .tx_last(a_tx_last),
        .tx_ack(tx_ack), .tx_done(tx_done), .tx_abort(tx_abort), .frame(a_frame), .uframe(a_uframe),
        .sof_pulse(a_sof_pulse), .uf_timer(a_uf_timer), .sent(a_sent), .missed(a_missed));

    usb_sof_ehls b (.clk(clk), .rst(rst), .en(en), .frame_load(frame_load), .frame_init(frame_init),
        .uframe_cyc(uframe_cyc), .tx_valid(b_tx_valid), .tx_data(b_tx_data), .tx_last(b_tx_last),
        .tx_ack(tx_ack), .tx_done(tx_done), .tx_abort(tx_abort), .frame(b_frame), .uframe(b_uframe),
        .sof_pulse(b_sof_pulse), .uf_timer(b_uf_timer), .sent(b_sent), .missed(b_missed));

    wire [86:0] cmp_a = {a_tx_valid, a_tx_data, a_tx_last, a_frame, a_uframe, a_sof_pulse, a_uf_timer, a_sent, a_missed};
    wire [86:0] cmp_b = {b_tx_valid, b_tx_data, b_tx_last, b_frame, b_uframe, b_sof_pulse, b_uf_timer, b_sent, b_missed};

    integer i, cycles, regime, mismatches = 0, seed = 1, resets = 0;
    integer p_en_off, p_load, p_ack, p_done, p_abort, p_rst;
    integer sofs = 0, aborts = 0, sents = 0, misses = 0, loads = 0, frame_steps = 0, wraps = 0, crcs = 0;

    always @(posedge clk) if (!rst) begin
        if (a_sof_pulse) sofs = sofs + 1;
        if (a.active && tx_abort) aborts = aborts + 1;
        if (a.active && tx_done) sents = sents + 1;
        if (a.en && a.en_d && a.uf_timer == a.uframe_cyc - 16'd1 && (a.pend || a.active)) misses = misses + 1;
        if (en && frame_load) loads = loads + 1;
        if (a.en && a.en_d && a.uf_timer == a.uframe_cyc - 16'd1 && a.uframe == 3'd7) begin
            frame_steps = frame_steps + 1;
            if (a.frame == 11'h7FF) wraps = wraps + 1;
        end
        if (a_tx_valid && a.idx == 2'd2) crcs = crcs + 1;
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
            // the inputs change after the edge
            rst = $unsigned($random(seed)) % 1000 < p_rst;
            if (rst) resets = resets + 1;
            if ($unsigned($random(seed)) % 1000 < p_en_off) en = ~en;
            frame_load = $unsigned($random(seed)) % 1000 < p_load;
            frame_init = ($unsigned($random(seed)) % 4 == 0) ? 11'h7FE + $unsigned($random(seed)) % 2 : $random(seed);
            tx_ack = $unsigned($random(seed)) % 100 < p_ack;
            tx_done = $unsigned($random(seed)) % 100 < p_done;
            tx_abort = $unsigned($random(seed)) % 100 < p_abort;
            #1; clk = 0;
        end
    endtask

    initial begin
        p_en_off = 0; p_load = 0; p_ack = 0; p_done = 0; p_abort = 0; p_rst = 1000;
        for (i = 0; i < 4; i = i + 1) tick;
        rst = 0; en = 1;
        for (regime = 0; regime < 600; regime = regime + 1) begin
            p_en_off = $unsigned($random(seed)) % 20;
            p_load = $unsigned($random(seed)) % 30;
            p_ack = $unsigned($random(seed)) % 60;
            p_done = $unsigned($random(seed)) % 40;
            p_abort = $unsigned($random(seed)) % 15;
            p_rst = ($unsigned($random(seed)) % 4 == 0) ? $unsigned($random(seed)) % 10 : 0;
            uframe_cyc = ($unsigned($random(seed)) % 8 == 0) ? $unsigned($random(seed)) % 3 : 2 + $unsigned($random(seed)) % 39;
            cycles = 64 + $unsigned($random(seed)) % 960;
            for (i = 0; i < cycles; i = i + 1) tick;
        end
        $display("sofs %0d sent %0d aborted %0d missed %0d loads %0d frame steps %0d wraps %0d crc bytes %0d resets %0d",
                 sofs, sents, aborts, misses, loads, frame_steps, wraps, crcs, resets);
        if (mismatches == 0 && sofs > 0 && sents > 0 && aborts > 0 && misses > 0 && loads > 0
            && frame_steps > 0 && wraps > 0 && crcs > 0 && resets > 0)
            $display("PASS usb_sof: usb_sof_ehls equal in every cycle");
        else
            $display("FAIL usb_sof: %0d mismatches", mismatches);
        $finish;
    end
endmodule
