// tb_ulpi_link_compare.v: ulpi_link.v (hand-written) and ulpi_link_ehls.v (generated from
// gateware/ehls/ulpi_link.ex) side by side on the same random inputs; every output compared in every
// cycle out of reset, before each rising edge (the combinational ones, data_oe and tx_ack, with the raw
// DIR / NXT of that cycle).
//
// Both keep the pad registers (dir_q, dir_qq, nxt_q, data_q) sampling through reset. Resets of 1..4 cycles
// come between regimes with the bus still moving, and a directed one where the PHY turns the bus around
// (DIR and NXT) in the last clock of the reset. After a reset in the middle, the outputs the hand-written
// link keeps through reset and the EHLS one clears are compared where they mean something: rx_data with
// rx_valid, reg_rdata when a read is done, rxcmd once an RX CMD came after the reset, dbg without its counters.
//
// The inputs change in regimes of 64..1023 cycles, each with its own odds for DIR (sticky, so that the PHY
// holds the bus for a while), NXT, register requests and packets, so that every state and its exits are
// reached: the packet timeout (255 clocks without NXT), the register read's turnaround timeout, reads and
// writes interrupted by DIR, RX CMDs with RxActive / RxError. Each of them is counted and must occur.
`timescale 1ns/1ps
module tb_ulpi_link_compare;
    reg clk = 0, rst = 1;
    reg dir_i = 1, nxt_i = 0;
    reg [7:0] data_i = 0;
    reg reg_req = 0, reg_we = 0;
    reg [5:0] reg_addr = 0;
    reg [7:0] reg_wdata = 0;
    reg tx_valid = 0, tx_last = 0;
    reg [7:0] tx_data = 0;

    wire [7:0] a_data_o, b_data_o, a_reg_rdata, b_reg_rdata, a_rxcmd, b_rxcmd, a_rx_data, b_rx_data;
    wire a_data_oe, b_data_oe, a_stp_o, b_stp_o, a_reg_done, b_reg_done, a_tx_ack, b_tx_ack;
    wire a_tx_done, b_tx_done, a_tx_abort, b_tx_abort, a_rx_active, b_rx_active, a_rx_valid, b_rx_valid;
    wire a_rx_end, b_rx_end, a_rx_err, b_rx_err;
    wire [15:0] a_dbg, b_dbg;
    wire a_rxcmd_valid, a_busy;

    ulpi_link a (.clk(clk), .rst(rst), .dir_i(dir_i), .nxt_i(nxt_i), .data_i(data_i),
        .data_o(a_data_o), .data_oe(a_data_oe), .stp_o(a_stp_o),
        .reg_req(reg_req), .reg_we(reg_we), .reg_addr(reg_addr), .reg_wdata(reg_wdata),
        .reg_done(a_reg_done), .reg_rdata(a_reg_rdata),
        .tx_valid(tx_valid), .tx_data(tx_data), .tx_last(tx_last),
        .tx_ack(a_tx_ack), .tx_done(a_tx_done), .tx_abort(a_tx_abort),
        .rxcmd(a_rxcmd), .rxcmd_valid(a_rxcmd_valid), .rx_active(a_rx_active), .rx_data(a_rx_data),
        .rx_valid(a_rx_valid), .rx_end(a_rx_end), .rx_err(a_rx_err), .busy(a_busy), .dbg(a_dbg));

    ulpi_link_ehls b (.clk(clk), .rst(rst), .dir_i(dir_i), .nxt_i(nxt_i), .data_i(data_i),
        .data_o(b_data_o), .data_oe(b_data_oe), .stp_o(b_stp_o),
        .reg_req(reg_req), .reg_we(reg_we), .reg_addr(reg_addr), .reg_wdata(reg_wdata),
        .reg_done(b_reg_done), .reg_rdata(b_reg_rdata),
        .tx_valid(tx_valid), .tx_data(tx_data), .tx_last(tx_last),
        .tx_ack(b_tx_ack), .tx_done(b_tx_done), .tx_abort(b_tx_abort),
        .rxcmd(b_rxcmd), .rx_active(b_rx_active), .rx_data(b_rx_data),
        .rx_valid(b_rx_valid), .rx_end(b_rx_end), .rx_err(b_rx_err), .dbg(b_dbg));


    // coverage, from the hand-written link's registers
    integer in_state[0:7];
    integer reg_writes = 0, reg_reads = 0, tx_dones = 0, tx_aborts = 0, pkt_timeouts = 0,
            rd_timeouts = 0, rd_aborts = 0, rx_ends = 0, rx_bytes = 0, rx_errs = 0, cmd_retries = 0;
    integer i, cycles, regime;
    integer p_dir_flip, p_nxt, p_req, p_tx, mismatches = 0;
    integer seed = 1;
    integer resets = 0, ends_a, ends_b;
    reg randomize = 1, mid_reset = 0, rxcmd_fresh = 1;

    // every output; with mid_reset, what the hand-written link keeps through reset only where it is meant
    wire keep = !mid_reset;
    wire [57:0] cmp_a = {a_data_o, a_data_oe, a_stp_o, a_reg_done,
        (keep || (a_reg_done && !a.reg_pend_we)) ? a_reg_rdata : 8'd0, a_tx_ack, a_tx_done, a_tx_abort,
        (keep || rxcmd_fresh) ? a_rxcmd : 8'd0, a_rx_active, (keep || a_rx_valid) ? a_rx_data : 8'd0,
        a_rx_valid, a_rx_end, a_rx_err, a_dbg[15:8], keep ? a_dbg[7:0] : 8'd0};
    wire [57:0] cmp_b = {b_data_o, b_data_oe, b_stp_o, b_reg_done,
        (keep || (a_reg_done && !a.reg_pend_we)) ? b_reg_rdata : 8'd0, b_tx_ack, b_tx_done, b_tx_abort,
        (keep || rxcmd_fresh) ? b_rxcmd : 8'd0, b_rx_active, (keep || b_rx_valid) ? b_rx_data : 8'd0,
        b_rx_valid, b_rx_end, b_rx_err, b_dbg[15:8], keep ? b_dbg[7:0] : 8'd0};
    always @(posedge clk) if (rst) rxcmd_fresh <= 0; else if (a_rxcmd_valid) rxcmd_fresh <= 1;

    always @(posedge clk) if (!rst) begin
        in_state[a.st] = in_state[a.st] + 1;
        if (a_reg_done &&  a.reg_pend_we) reg_writes = reg_writes + 1;
        if (a_reg_done && !a.reg_pend_we) reg_reads = reg_reads + 1;
        if (a_tx_done) tx_dones = tx_dones + 1;
        if (a_tx_abort) tx_aborts = tx_aborts + 1;
        if (a.st == 3 && !dir_i && !nxt_i && a.pkt_wait == 8'd255) pkt_timeouts = pkt_timeouts + 1;
        if (a.st == 5 && !a.rd_turn && !dir_i && !a.dir_q && a.wait_cnt == 5'd15) rd_timeouts = rd_timeouts + 1;
        if (a.st == 5 && a.dir_q && !a.dir_qq && a.nxt_q) rd_aborts = rd_aborts + 1;
        if ((a.st == 1 || a.st == 2) && dir_i) cmd_retries = cmd_retries + 1;
        if (a_rx_end) rx_ends = rx_ends + 1;
        if (a_rx_valid) rx_bytes = rx_bytes + 1;
        if (a_rx_err) rx_errs = rx_errs + 1;
    end

    task tick;
        begin
            #8;
            if (!rst && cmp_a !== cmp_b) begin
                mismatches = mismatches + 1;
                if (mismatches <= 10)
                    $display("MISMATCH at %0t (st %0d, after %0d resets): hand %h ehls %h",
                             $time, a.st, resets, cmp_a, cmp_b);
            end
            clk = 1; #1;
            // the inputs change after the edge
            if (randomize) begin
            if ($unsigned($random(seed)) % 1024 < p_dir_flip) dir_i = ~dir_i;
            nxt_i = $unsigned($random(seed)) % 100 < p_nxt;
            data_i = $random(seed);
            reg_req = $unsigned($random(seed)) % 100 < p_req;
            reg_we = $random(seed);
            reg_addr = $random(seed);
            reg_wdata = $random(seed);
            tx_valid = $unsigned($random(seed)) % 100 < p_tx;
            tx_data = $random(seed);
            tx_last = $unsigned($random(seed)) % 4 == 0;
            end
            #1; clk = 0;
        end
    endtask

    initial begin
        for (i = 0; i < 8; i = i + 1) in_state[i] = 0;
        p_dir_flip = 20; p_nxt = 50; p_req = 2; p_tx = 30;
        // directed: the PHY turns the bus around (DIR with NXT) in the last clock of the reset, sends
        // three bytes and gives the bus back; both links see the packet (rx_active, rx_end)
        randomize = 0;
        dir_i = 0; nxt_i = 0;
        repeat (3) tick;
        dir_i = 1; nxt_i = 1;         // in the last cycle of the reset
        tick;
        rst = 0;
        data_i = 8'hA5;
        repeat (3) tick;
        if (a_rx_active !== 1 || b_rx_active !== 1)
            $display("FAIL: turnaround at reset release missed (hand %b ehls %b)", a_rx_active, b_rx_active);
        dir_i = 0; nxt_i = 0;
        ends_a = 0; ends_b = 0;
        repeat (4) begin
            tick;
            ends_a = ends_a + a_rx_end;
            ends_b = ends_b + b_rx_end;
        end
        if (ends_a != 1 || ends_b != 1)
            $display("FAIL: rx_end after the release: hand %0d ehls %0d", ends_a, ends_b);
        repeat (20) tick;
        randomize = 1;
        cycles = 0;
        while (cycles < 600000) begin
            regime = 64 + $unsigned($random(seed)) % 960;
            case ($unsigned($random(seed)) % 6)
                0: begin p_dir_flip = 0;   dir_i = 0; end        // the link owns the bus
                1: p_dir_flip = 4;                               // long turns
                2: p_dir_flip = 40;
                3: p_dir_flip = 300;                             // DIR every few cycles
                4: p_dir_flip = 1024;                            // DIR toggling
                default: begin p_dir_flip = 0; dir_i = 1; end    // the PHY holds the bus (receive)
            endcase
            case ($unsigned($random(seed)) % 5)
                0: p_nxt = 0;          // packet timeouts, read turnaround timeouts
                1: p_nxt = 10;
                2: p_nxt = 50;
                3: p_nxt = 90;
                default: p_nxt = 100;
            endcase
            p_req = $unsigned($random(seed)) % 4;
            p_tx = $unsigned($random(seed)) % 60;
            if ($unsigned($random(seed)) % 4 == 0) begin
                rst = 1;              // a reset with the bus moving
                repeat (1 + $unsigned($random(seed)) % 4) tick;
                rst = 0;
                mid_reset = 1;
                resets = resets + 1;
            end
            repeat (regime) tick;
            cycles = cycles + regime;
        end
        $display("states idle %0d reg_cmd %0d reg_data %0d pkt %0d stp %0d rd_wait %0d",
                 in_state[0], in_state[1], in_state[2], in_state[3], in_state[4], in_state[5]);
        $display("reg writes %0d reads %0d, cmd retries %0d, rd timeouts %0d aborts %0d",
                 reg_writes, reg_reads, cmd_retries, rd_timeouts, rd_aborts);
        $display("tx done %0d abort %0d (timeouts %0d), rx bytes %0d ends %0d err cycles %0d, resets %0d",
                 tx_dones, tx_aborts, pkt_timeouts, rx_bytes, rx_ends, rx_errs, resets);
        if (mismatches != 0)
            $display("FAIL: %0d cycles differ", mismatches);
        else if (in_state[0] == 0 || in_state[1] == 0 || in_state[2] == 0 || in_state[3] == 0 ||
                 in_state[4] == 0 || in_state[5] == 0 || reg_writes == 0 || reg_reads == 0 ||
                 cmd_retries == 0 || rd_timeouts == 0 || rd_aborts == 0 || tx_dones == 0 ||
                 tx_aborts == 0 || pkt_timeouts == 0 || rx_bytes == 0 || rx_ends == 0 || rx_errs == 0)
            $display("FAIL: a case was never reached");
        else
            $display("PASS");
        $finish;
    end
endmodule
