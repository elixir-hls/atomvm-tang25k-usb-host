// A USB3300 as the host's link sees it on the ULPI bus, with a high-speed device behind it, for tb_host_bench.v.
// Behavioural and synchronous to its own clock (outputs change at the rising edge, as the PHY's after its
// clock-to-out), stopped while RESET holds it in reset as the USB3300 stops CLKOUT.
//
//   * registers: written and read (Vendor ID 0x0424 / Product ID 0x0007 at 0..3), Debug (0x15) the line state;
//   * RX CMD: on each change of the line state, while the bus is idle;
//   * a packet the link sends (TXCMD 0x40 | PID, its bytes, STP): logged, then answered as the device does;
//   * the device: in reset (Function Control 0x50, OpMode 10 SE0) it answers with chirp K (2000 clocks); in high
//     speed it answers tokens to address `DEV_ADDR`: SETUP / OUT + DATA -> ACK; IN on endpoint 0 -> a descriptor
//     (DATA1, 18 bytes); IN on endpoint 1 (bulk) -> 512-byte packets of a counter, DATA0 / DATA1 toggling with the
//     host's ACK, `BULK_PACKETS` of them, every fourth IN answered NAK first; IN on endpoint 2 -> NAK, then DATA0
//     4 bytes; PING -> ACK. Answers 12 clocks after the token's or data's STP.
//
// Every bus event the device sees goes to the log `log` as a line (no time: the two hosts' logs compare as text).
module ulpi_phy_model #(
    parameter DEV_ADDR = 0,
    parameter BULK_PACKETS = 6
) (
    input  wire       clk_free,     // the PHY's oscillator
    input  wire       reset,        // RESET (active high, as the host drives it)
    output wire       clk,          // CLKOUT, stopped in reset
    inout  wire [7:0] data,
    output reg        dir = 1'b0,
    output reg        nxt = 1'b0,
    input  wire       stp,
    input  wire [31:0] log
);
    assign clk = clk_free & ~reset;

    reg        drive = 1'b0;
    reg  [7:0] dout = 8'h00;
    assign data = drive ? dout : 8'hzz;

    // ---- registers ----
    reg [7:0] regs [0:63];
    integer i;
    initial begin
        for (i = 0; i < 64; i = i + 1) regs[i] = 8'h00;
        regs[0] = 8'h24; regs[1] = 8'h04; regs[2] = 8'h07; regs[3] = 8'h00;
        regs[4] = 8'h41;        // Function Control at reset
        regs[10] = 8'h06;       // OTG Control
    end

    // ---- line state and the device ----
    reg  [1:0] linestate = 2'b00;      // what the PHY reports (RX CMD, Debug)
    reg  [1:0] reported = 2'b00;       // the last one sent in an RX CMD
    reg        hs = 1'b0;              // the device in high speed (after the chirp)
    integer    chirp_k = 0;            // clocks of the device's chirp K left
    integer    reset_clocks = 0;       // clocks of SE0 seen
    reg        bulk_tog = 1'b0;
    integer    bulk_sent = 0;
    integer    bulk_in_count = 0;
    reg        ep2_naked = 1'b0;
    reg        await_ack = 1'b0;       // DATA sent, the host's ACK next
    reg  [3:0] await_ep = 4'd0;
    reg  [7:0] counter = 8'h00;        // the bulk payload's next byte

    // the answer being sent: bytes (PID first), its length, where it is, when it starts
    reg  [7:0] ans [0:1023];
    integer    ans_len = 0, ans_pos = 0, ans_wait = -1;

    // the packet the link sends
    reg  [7:0] pkt [0:1100];
    integer    pkt_len = 0;
    reg  [3:0] tx_pid = 4'd0;
    reg  [7:0] cmd = 8'h00;
    reg  [3:0] last_token = 4'd0;      // the token a DATA packet goes with
    reg  [6:0] last_addr = 7'd0;
    reg  [3:0] last_endp = 4'd0;

    // the bus's state
    localparam IDLE = 0, CMD = 1, WDATA = 2, WSTP = 3, TXDATA = 4, RD_TURN = 5, RD_DATA = 6, RD_BACK = 7,
               RX_TURN = 8, RX_DATA = 9, RX_END = 10, RX_BACK = 11, RC_TURN = 12, RC_DATA = 13, RC_BACK = 14;
    integer st = IDLE;
    integer sofs = 0, chirp_bytes = 0;

    function [7:0] rxcmd(input [1:0] ls, input active);
        rxcmd = {2'b00, active ? 2'b01 : 2'b00, 2'b11, ls};
    endfunction

    // CRC16 of USB (x^16 + x^15 + x^2 + 1, LSB first, inverted), over ans[1 .. n-1]
    function [15:0] crc16(input integer n);
        integer k, b;
        reg [15:0] c;
        reg [7:0] d;
        begin
            c = 16'hffff;
            for (k = 1; k < n; k = k + 1) begin
                d = ans[k];
                for (b = 0; b < 8; b = b + 1) begin
                    if (c[0] ^ d[b]) c = (c >> 1) ^ 16'ha001; else c = c >> 1;
                end
            end
            crc16 = ~c;
        end
    endfunction

    // a DATA answer: PID, payload already in ans[1 .. n], CRC16 after it
    task data_answer(input [7:0] pid, input integer n);
        reg [15:0] c;
        begin
            ans[0] = pid;
            c = crc16(n + 1);
            ans[n + 1] = c[7:0];
            ans[n + 2] = c[15:8];
            ans_len = n + 3; ans_pos = 0; ans_wait = 12;
        end
    endtask

    task handshake(input [7:0] pid);
        begin
            ans[0] = pid; ans_len = 1; ans_pos = 0; ans_wait = 12;
        end
    endtask

    // the device's answer to the packet the link has just sent
    task device;
        integer k;
        begin
            case (tx_pid)
                4'h5: sofs = sofs + 1;                                     // SOF
                4'h0: begin                                                // NOPID: the host's chirp
                    chirp_bytes = chirp_bytes + pkt_len;
                end
                4'hd, 4'h1, 4'h9, 4'h4: begin                              // SETUP OUT IN PING
                    last_token = tx_pid;
                    last_addr = pkt[0][6:0];
                    last_endp = {pkt[1][2:0], pkt[0][7]};
                    // (the INs of the bulk engine after its last packet: as many as the time gives, not logged)
                    if (!(tx_pid == 4'h9 && last_endp == 1 && bulk_sent >= BULK_PACKETS))
                        $fdisplay(log, "token %h addr %0d endp %0d", tx_pid, last_addr, last_endp);
                    if (hs && last_addr == DEV_ADDR) begin
                        if (tx_pid == 4'h4) handshake(8'hd2);
                        if (tx_pid == 4'h9) begin
                            if (last_endp == 0) begin
                                for (k = 0; k < 18; k = k + 1) ans[1 + k] = 8'h12 + k;
                                data_answer(8'h4b, 18);
                                await_ack = 1'b1; await_ep = 0;
                            end else if (last_endp == 1) begin
                                bulk_in_count = bulk_in_count + 1;
                                if (bulk_sent >= BULK_PACKETS || bulk_in_count % 4 == 0) handshake(8'h5a);
                                else begin
                                    for (k = 0; k < 512; k = k + 1) ans[1 + k] = counter + k;
                                    data_answer(bulk_tog ? 8'h4b : 8'hc3, 512);
                                    await_ack = 1'b1; await_ep = 1;
                                end
                            end else if (last_endp == 2) begin
                                if (!ep2_naked) begin
                                    ep2_naked = 1'b1;
                                    handshake(8'h5a);
                                end else begin
                                    for (k = 0; k < 4; k = k + 1) ans[1 + k] = 8'ha0 + k;
                                    data_answer(8'hc3, 4);
                                    await_ack = 1'b1; await_ep = 2;
                                end
                            end
                        end
                    end
                end
                4'h3, 4'hb: begin                                          // DATA0 / DATA1 after SETUP / OUT
                    $fwrite(log, "data%0d len %0d:", tx_pid == 4'hb, pkt_len);
                    for (k = 0; k < pkt_len; k = k + 1) $fwrite(log, " %h", pkt[k]);
                    $fdisplay(log, "");
                    if (hs && last_addr == DEV_ADDR && (last_token == 4'hd || last_token == 4'h1)) handshake(8'hd2);
                end
                4'h2: begin                                                // ACK of the host
                    $fdisplay(log, "host ack endp %0d", await_ep);
                    if (await_ack && await_ep == 1) begin
                        bulk_tog = ~bulk_tog;
                        bulk_sent = bulk_sent + 1;
                        counter = counter + 8'd29;
                    end
                    await_ack = 1'b0;
                end
                default: $fdisplay(log, "packet pid %h len %0d", tx_pid, pkt_len);
            endcase
        end
    endtask

    // register writes the device notices: Function Control
    task reg_written(input [5:0] a, input [7:0] v);
        begin
            $fdisplay(log, "reg write %h %h", a, v);
            if (a == 6'h04 || a == 6'h05 || a == 6'h06) begin
                if (a == 6'h05) v = regs[4] | v;
                if (a == 6'h06) v = regs[4] & ~v;
                regs[4] = v;
                case (v)
                    8'h45: begin linestate = 2'b01; hs = 1'b0; end              // FS: the device's J
                    8'h50: begin linestate = 2'b00; reset_clocks = 0; chirp_k = 2000; end  // bus reset (SE0)
                    8'h40: begin linestate = 2'b00; hs = 1'b1; end              // HS: idle is SE0
                    default: ;
                endcase
            end else if (a == 6'h0a || a == 6'h0b || a == 6'h0c) begin
                if (a == 6'h0b) v = regs[10] | v;
                if (a == 6'h0c) v = regs[10] & ~v;
                regs[10] = v;
            end else begin
                regs[a] = v;
            end
        end
    endtask

    always @(posedge clk) begin
        // the device's chirp K, 200 clocks into the reset
        if (regs[4] == 8'h50) begin
            reset_clocks = reset_clocks + 1;
            if (reset_clocks == 200) linestate = 2'b10;
            if (reset_clocks > 200 && chirp_k > 0) begin
                chirp_k = chirp_k - 1;
                if (chirp_k == 0) linestate = 2'b00;
            end
        end
        if (ans_wait > 0) ans_wait = ans_wait - 1;

        case (st)
            IDLE: begin
                if (data != 8'h00 && !stp) begin
                    // a TXCMD: taken at the next edge
                    nxt <= 1'b1;
                    st = CMD;
                end else if (ans_wait == 0) begin
                    ans_wait = -1;
                    dir <= 1'b1; nxt <= 1'b1;
                    st = RX_TURN;
                end else if (linestate != reported) begin
                    dir <= 1'b1; nxt <= 1'b0;
                    st = RC_TURN;
                end
            end
            CMD: begin
                cmd = data;
                case (data[7:6])
                    2'b10: begin nxt <= 1'b1; st = WDATA; end
                    2'b11: begin nxt <= 1'b0; dir <= 1'b1; st = RD_TURN; end
                    2'b01: begin nxt <= 1'b1; tx_pid = data[3:0]; pkt_len = 0; st = TXDATA; end
                    default: begin nxt <= 1'b0; st = IDLE; end
                endcase
            end
            WDATA: begin
                pkt[0] = data;
                nxt <= 1'b0;
                st = WSTP;
            end
            WSTP: if (stp) begin
                reg_written(cmd[5:0], pkt[0]);
                st = IDLE;
            end
            TXDATA: begin
                if (stp) begin
                    nxt <= 1'b0;
                    device;
                    st = IDLE;
                end else begin
                    if (pkt_len < 1100) pkt[pkt_len] = data;
                    pkt_len = pkt_len + 1;
                end
            end
            RD_TURN: begin
                drive <= 1'b1;
                dout <= (cmd[5:0] == 6'h15) ? {6'd0, linestate} : regs[cmd[5:0]];
                st = RD_DATA;
            end
            RD_DATA: begin
                $fdisplay(log, "reg read %h %h", cmd[5:0], dout);
                drive <= 1'b0; dir <= 1'b0;
                st = RD_BACK;
            end
            RD_BACK: st = IDLE;
            // a packet of the device: turnaround (DIR and NXT), its bytes, an RX CMD with RxActive low
            RX_TURN: begin
                drive <= 1'b1; dout <= ans[0]; ans_pos = 1;
                st = RX_DATA;
            end
            RX_DATA: begin
                if (ans_pos < ans_len) begin
                    dout <= ans[ans_pos]; ans_pos = ans_pos + 1;
                end else begin
                    nxt <= 1'b0; dout <= rxcmd(linestate, 1'b0);
                    st = RX_END;
                end
            end
            RX_END: begin
                drive <= 1'b0; dir <= 1'b0;
                st = RX_BACK;
            end
            RX_BACK: st = IDLE;
            // an RX CMD alone
            RC_TURN: begin
                drive <= 1'b1; dout <= rxcmd(linestate, 1'b0); reported = linestate;
                st = RC_DATA;
            end
            RC_DATA: begin
                drive <= 1'b0; dir <= 1'b0;
                st = RC_BACK;
            end
            RC_BACK: st = IDLE;
        endcase
    end
endmodule
