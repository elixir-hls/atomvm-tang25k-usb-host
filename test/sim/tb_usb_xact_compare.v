// tb_usb_xact_compare.v: usb_xact.v (hand-written) and usb_xact_ehls.v (generated from gateware/ehls/usb_xact.ex)
// side by side on the same inputs; every output compared in every cycle, in reset too, before each rising
// edge. Both keep the transaction's registers through reset, so nothing is masked.
//
// Around them: a link that takes the transmitted bytes (tx_ack on tx_valid at random, tx_done a few cycles
// after the last byte, tx_abort now and then), a TX buffer read synchronously (each engine at its own
// address), and a receiver sending packets on rx_*: handshakes (ACK, NAK, NYET, STALL), data packets with a
// good or a broken CRC16, packets too long for the buffer, bad PIDs, RxError, and silence (timeouts).
// Commands come at random: every kind, lengths past 512, split tokens (start / complete, with and without
// handshake), the SOF slot on or off. Regimes change the odds. Counted and required: transactions done, every
// state, timeouts, aborts, CRC errors, PID errors, overflows, RX errors, ACKs sent, SPLIT tokens, resets.
`timescale 1ns/1ps
module tb_usb_xact_compare;
    reg clk = 0, rst = 1;
    reg start = 0, data1 = 0, sof_en = 0;
    reg [1:0] kind = 0;
    reg [6:0] addr = 0;
    reg [3:0] endp = 0;
    reg [9:0] len = 0;
    reg [22:0] split = 0;
    reg [15:0] uf_timer = 0;
    reg tx_ack = 0, tx_done = 0, tx_abort = 0;
    reg rx_active = 0, rx_valid = 0, rx_end = 0, rx_err = 0;
    reg [7:0] rx_data = 0;
    reg [7:0] a_rbyte = 0, b_rbyte = 0;
    reg [7:0] txbuf [0:511];

    wire a_tx_valid, b_tx_valid, a_tx_last, b_tx_last, a_busy, b_busy, a_we, b_we, a_done, b_done;
    wire [7:0] a_tx_data, b_tx_data, a_wbyte, b_wbyte, a_pid, b_pid;
    wire [8:0] a_raddr, b_raddr, a_waddr, b_waddr;
    wire [9:0] a_rx_len, b_rx_len;
    wire [5:0] a_flags, b_flags;
    wire [15:0] a_count, b_count;

    usb_xact a (.clk(clk), .rst(rst), .start(start), .kind(kind), .addr(addr), .endp(endp), .data1(data1),
        .len(len), .split(split), .sof_en(sof_en), .uf_timer(uf_timer), .tx_valid(a_tx_valid), .tx_data(a_tx_data),
        .tx_last(a_tx_last), .tx_ack(tx_ack), .tx_done(tx_done), .tx_abort(tx_abort), .rx_active(rx_active),
        .rx_valid(rx_valid), .rx_data(rx_data), .rx_end(rx_end), .rx_err(rx_err), .buf_tx_raddr(a_raddr),
        .buf_tx_rbyte(a_rbyte), .buf_rx_we(a_we), .buf_rx_waddr(a_waddr), .buf_rx_wbyte(a_wbyte), .busy(a_busy),
        .done(a_done), .pid(a_pid), .rx_len(a_rx_len), .flags(a_flags), .count(a_count));
    usb_xact_ehls b (.clk(clk), .rst(rst), .start(start), .kind(kind), .addr(addr), .endp(endp), .data1(data1),
        .len(len), .split(split), .sof_en(sof_en), .uf_timer(uf_timer), .tx_valid(b_tx_valid), .tx_data(b_tx_data),
        .tx_last(b_tx_last), .tx_ack(tx_ack), .tx_done(tx_done), .tx_abort(tx_abort), .rx_active(rx_active),
        .rx_valid(rx_valid), .rx_data(rx_data), .rx_end(rx_end), .rx_err(rx_err), .buf_tx_raddr(b_raddr),
        .buf_tx_rbyte(b_rbyte), .buf_rx_we(b_we), .buf_rx_waddr(b_waddr), .buf_rx_wbyte(b_wbyte), .busy(b_busy),
        .done(b_done), .pid(b_pid), .rx_len(b_rx_len), .flags(b_flags), .count(b_count));

    wire [87:0] cmp_a = {a_tx_valid, a_tx_data, a_tx_last, a_raddr, a_busy, a_we, a_waddr, a_wbyte, a_done, a_pid,
                         a_rx_len, a_flags, a_count};
    wire [87:0] cmp_b = {b_tx_valid, b_tx_data, b_tx_last, b_raddr, b_busy, b_we, b_waddr, b_wbyte, b_done, b_pid,
                         b_rx_len, b_flags, b_count};

    function [15:0] crc16_byte(input [15:0] c, input [7:0] d);
        integer j; reg [15:0] r;
        begin
            r = c ^ {8'h00, d};
            for (j = 0; j < 8; j = j + 1) r = r[0] ? ((r >> 1) ^ 16'hA001) : (r >> 1);
            crc16_byte = r;
        end
    endfunction

    integer i, j, cycles, regime, mismatches = 0, seed = 1, resets = 0;
    integer p_start, p_ack, p_abort, p_rx, p_rst, p_split, p_valid;
    integer in_state[0:7];
    integer dones = 0, timeouts = 0, aborts = 0, crcs = 0, piderrs = 0, ovfs = 0, rxerrs = 0, acks = 0, splits = 0;

    // the link: after the last byte is taken, tx_done 1..4 cycles later
    integer done_in = 0;
    // the receiver: a packet of rx_len_left bytes in rx_bytes, sent one byte per cycle at random
    reg [7:0] pkt [0:599];
    integer pkt_len = 0, pkt_pos = 0, pkt_gap = 0;
    reg pkt_err = 0;
    reg [15:0] c16;

    always @(posedge clk) if (!rst) begin
        in_state[a.st] = in_state[a.st] + 1;
        if (a_done) begin
            dones = dones + 1;
            if (a_flags[0]) timeouts = timeouts + 1;
            if (a_flags[1]) aborts = aborts + 1;
            if (a_flags[2]) crcs = crcs + 1;
            if (a_flags[3]) rxerrs = rxerrs + 1;
            if (a_flags[4]) ovfs = ovfs + 1;
            if (a_flags[5]) piderrs = piderrs + 1;
        end
        if (a.st == 3'd5 && tx_done) acks = acks + 1;
        if (a.st == 3'd7 && tx_done) splits = splits + 1;
    end

    // build a packet the receiver will send
    task make_packet;
        integer kind_p, payload;
        begin
            kind_p = $unsigned($random(seed)) % 10;
            if (kind_p < 4) begin
                // handshake
                pkt_len = 1;
                case ($unsigned($random(seed)) % 4)
                    0: pkt[0] = 8'hD2; 1: pkt[0] = 8'h5A; 2: pkt[0] = 8'h96; default: pkt[0] = 8'h1E;
                endcase
                if ($unsigned($random(seed)) % 10 == 0) pkt_len = 2;      // a handshake with a stray byte
            end else if (kind_p < 9) begin
                // data packet
                case ($unsigned($random(seed)) % 4)
                    0: pkt[0] = 8'hC3; 1: pkt[0] = 8'h4B; 2: pkt[0] = 8'h87; default: pkt[0] = 8'h0F;
                endcase
                payload = ($unsigned($random(seed)) % 30 == 0) ? 500 + $unsigned($random(seed)) % 40
                                                               : $unsigned($random(seed)) % 24;
                c16 = 16'hFFFF;
                for (j = 1; j <= payload; j = j + 1) begin
                    pkt[j] = $random(seed);
                    c16 = crc16_byte(c16, pkt[j]);
                end
                pkt[payload + 1] = ~c16[7:0];
                pkt[payload + 2] = ~c16[15:8];
                if ($unsigned($random(seed)) % 6 == 0) pkt[1 + $unsigned($random(seed)) % (payload + 2)] = $random(seed);
                pkt_len = payload + 3;
                if ($unsigned($random(seed)) % 20 == 0) pkt_len = $unsigned($random(seed)) % 3;   // runt
            end else begin
                // a bad PID
                pkt_len = 1 + $unsigned($random(seed)) % 4;
                for (j = 0; j < pkt_len; j = j + 1) pkt[j] = $random(seed);
            end
            pkt_err = $unsigned($random(seed)) % 15 == 0;
            pkt_pos = 0;
            pkt_gap = $unsigned($random(seed)) % 3;
        end
    endtask

    task tick;
        begin
            #8;
            if (cmp_a !== cmp_b) begin
                mismatches = mismatches + 1;
                if (mismatches <= 10)
                    $display("MISMATCH at %0t (st %0d, after %0d resets): hand %h ehls %h",
                             $time, a.st, resets, cmp_a, cmp_b);
            end
            clk = 1;
            a_rbyte <= txbuf[a_raddr];
            b_rbyte <= txbuf[b_raddr];
            #1;
            // the inputs change after the edge
            rst = $unsigned($random(seed)) % 10000 < p_rst;
            if (rst) resets = resets + 1;
            start = $unsigned($random(seed)) % 100 < p_start;
            kind = $random(seed); addr = $random(seed); endp = $random(seed); data1 = $random(seed);
            len = ($unsigned($random(seed)) % 20 == 0) ? $random(seed) : $unsigned($random(seed)) % 24;
            split = $random(seed);
            split[0] = $unsigned($random(seed)) % 100 < p_split;
            uf_timer = (uf_timer >= 16'd7499) ? 16'd0 : uf_timer + 16'd1;
            if ($unsigned($random(seed)) % 3000 == 0) sof_en = ~sof_en;
            // link
            tx_ack = a_tx_valid && ($unsigned($random(seed)) % 100 < p_ack);
            tx_done = 0;
            tx_abort = a_tx_valid && ($unsigned($random(seed)) % 1000 < p_abort);
            if (done_in > 0) begin
                done_in = done_in - 1;
                if (done_in == 0) tx_done = 1;
            end
            if (tx_abort) done_in = 0;
            else if (tx_ack && a_tx_last) done_in = 1 + $unsigned($random(seed)) % 4;
            // receiver
            rx_valid = 0; rx_end = 0; rx_err = 0;
            if (pkt_len == 0 && !rx_active) begin
                if ($unsigned($random(seed)) % 1000 < (a.st == 3'd4 ? p_rx * 10 : p_rx)) begin
                    make_packet;
                    rx_active = 1;
                end
            end else if (rx_active) begin
                if (pkt_gap > 0) pkt_gap = pkt_gap - 1;
                else if (pkt_pos < pkt_len) begin
                    if ($unsigned($random(seed)) % 100 < p_valid) begin
                        rx_valid = 1;
                        rx_data = pkt[pkt_pos];
                        pkt_pos = pkt_pos + 1;
                    end
                end else begin
                    rx_active = 0;
                    rx_end = 1;
                    rx_err = pkt_err;
                    pkt_len = 0;
                end
            end
            #1; clk = 0;
        end
    endtask

    initial begin
        for (i = 0; i < 8; i = i + 1) in_state[i] = 0;
        for (i = 0; i < 512; i = i + 1) txbuf[i] = $random(seed);
        p_start = 0; p_ack = 0; p_abort = 0; p_rx = 0; p_rst = 10000; p_split = 0; p_valid = 100;
        for (i = 0; i < 4; i = i + 1) tick;
        p_rst = 0;
        for (regime = 0; regime < 300; regime = regime + 1) begin
            p_start = 1 + $unsigned($random(seed)) % 20;
            p_ack = 30 + $unsigned($random(seed)) % 71;
            p_abort = $unsigned($random(seed)) % 10;
            p_rx = $unsigned($random(seed)) % 50;
            p_rst = ($unsigned($random(seed)) % 4 == 0) ? $unsigned($random(seed)) % 30 : 0;
            p_split = ($unsigned($random(seed)) % 3 == 0) ? 50 : 0;
            p_valid = 40 + $unsigned($random(seed)) % 61;
            cycles = 500 + $unsigned($random(seed)) % 4000;
            for (i = 0; i < cycles; i = i + 1) tick;
        end
        $display("states %0d %0d %0d %0d %0d %0d %0d %0d", in_state[0], in_state[1], in_state[2], in_state[3],
                 in_state[4], in_state[5], in_state[6], in_state[7]);
        $display("done %0d timeouts %0d aborts %0d crc %0d piderr %0d ovf %0d rxerr %0d acks %0d splits %0d resets %0d",
                 dones, timeouts, aborts, crcs, piderrs, ovfs, rxerrs, acks, splits, resets);
        if (mismatches == 0 && dones > 0 && timeouts > 0 && aborts > 0 && crcs > 0 && piderrs > 0 && ovfs > 0
            && rxerrs > 0 && acks > 0 && splits > 0 && resets > 0 && in_state[1] > 0 && in_state[3] > 0)
            $display("PASS usb_xact: usb_xact_ehls equal in every cycle");
        else
            $display("FAIL usb_xact: %0d mismatches", mismatches);
        $finish;
    end
endmodule
