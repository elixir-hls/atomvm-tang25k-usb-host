// tb_usb_bufs_compare.v: usb_bufs.v (hand-written) and usb_bufs_ehls.v (generated from gateware/ehls/usb_bufs.ex)
// side by side on the same random traffic, in two unrelated clocks (sys 50 MHz, ULPI 60 MHz); every output
// compared on its own clock: rx_rdata at each sys clock, tx_rbyte at each ULPI clock.
//
// First each side fills its memory (TX by the CPU's words, RX by the engine's bytes: the hand-written arrays
// start unknown). Then the CPU writes TX words (random byte enables, none at times) and reads RX words, the engine
// reads TX bytes and writes RX bytes, all at random addresses. A word belongs to one side at a time, as the
// driver's protocol hands it over: each buffer is split in halves, the CPU's side in one and the engine's in the
// other, and the halves change hands at random times after both sides stopped writing (quiet), as a start or a
// done through a CSR does.
`timescale 1ns/1ps
module tb_usb_bufs_compare;
    reg sys_clk = 0, ulpi_clk = 0;
    always #10 sys_clk = ~sys_clk;
    always #8.333 ulpi_clk = ~ulpi_clk;

    reg [3:0] tx_we = 0;
    reg [6:0] tx_waddr = 0, rx_raddr = 0;
    reg [31:0] tx_wdata = 0;
    reg [8:0] tx_raddr = 0, rx_waddr = 0;
    reg rx_we = 0;
    reg [7:0] rx_wbyte = 0;

    wire [31:0] a_rx_rdata, b_rx_rdata;
    wire [7:0] a_tx_rbyte, b_tx_rbyte;

    usb_bufs a (.sys_clk(sys_clk), .tx_we(tx_we), .tx_waddr(tx_waddr), .tx_wdata(tx_wdata), .rx_raddr(rx_raddr),
        .rx_rdata(a_rx_rdata), .ulpi_clk(ulpi_clk), .tx_raddr(tx_raddr), .tx_rbyte(a_tx_rbyte), .rx_we(rx_we),
        .rx_waddr(rx_waddr), .rx_wbyte(rx_wbyte));
    usb_bufs_ehls b (.sys_clk(sys_clk), .tx_we(tx_we), .tx_waddr(tx_waddr), .tx_wdata(tx_wdata), .rx_raddr(rx_raddr),
        .rx_rdata(b_rx_rdata), .ulpi_clk(ulpi_clk), .tx_raddr(tx_raddr), .tx_rbyte(b_tx_rbyte), .rx_we(rx_we),
        .rx_waddr(rx_waddr), .rx_wbyte(rx_wbyte));

    reg phase = 0, quiet = 0, comparing = 0;
    integer fill_s = 0, fill_u = 0, seed_s = 1, seed_u = 2, seed_c = 3, regime;
    integer mismatches = 0, sys_cmp = 0, ulpi_cmp = 0, words = 0, partial = 0, bytes = 0, handovers = 0;
    reg [31:0] r;

    // the CPU's side
    always @(posedge sys_clk) begin
        #1;
        r = $random(seed_s);
        if (fill_s < 128) begin
            tx_we = 4'hf; tx_waddr = fill_s; tx_wdata = $random(seed_s);
            fill_s = fill_s + 1;
        end else begin
            tx_we = (quiet || r[31:30] == 2'd0) ? 4'h0 : r[3:0];
            tx_waddr = {phase, r[9:4]};
            tx_wdata = $random(seed_s);
            rx_raddr = {~phase, r[15:10]};
            if (comparing && tx_we != 0) words = words + 1;
            if (comparing && tx_we != 0 && tx_we != 4'hf) partial = partial + 1;
        end
    end

    always @(negedge sys_clk) if (comparing) begin
        sys_cmp = sys_cmp + 1;
        if (a_rx_rdata !== b_rx_rdata) begin
            mismatches = mismatches + 1;
            if (mismatches <= 10)
                $display("MISMATCH rx_rdata at %0t: hand %h ehls %h", $time, a_rx_rdata, b_rx_rdata);
        end
    end

    // the engine's side
    always @(posedge ulpi_clk) begin
        #1;
        r = $random(seed_u);
        if (fill_u < 512) begin
            rx_we = 1; rx_waddr = fill_u; rx_wbyte = $random(seed_u);
            fill_u = fill_u + 1;
        end else begin
            rx_we = !quiet && r[31];
            rx_waddr = {phase, r[7:0]};
            rx_wbyte = r[23:16];
            tx_raddr = {~phase, r[15:8]};
            if (comparing && rx_we) bytes = bytes + 1;
        end
        if (fill_u == 512) begin rx_we = rx_we & !quiet; end
    end

    always @(negedge ulpi_clk) if (comparing) begin
        ulpi_cmp = ulpi_cmp + 1;
        if (a_tx_rbyte !== b_tx_rbyte) begin
            mismatches = mismatches + 1;
            if (mismatches <= 10)
                $display("MISMATCH tx_rbyte at %0t: hand %h ehls %h", $time, a_tx_rbyte, b_tx_rbyte);
        end
    end

    initial begin
        wait (fill_s == 128 && fill_u == 512);
        #200 comparing = 1;
        for (regime = 0; regime < 300; regime = regime + 1) begin
            #(1000 + $unsigned($random(seed_c)) % 20000);
            quiet = 1;
            #200 phase = ~phase;
            handovers = handovers + 1;
            #100 quiet = 0;
        end
        $display("compared %0d sys and %0d ULPI clocks: %0d TX words written (%0d with some byte enables), %0d RX bytes, %0d handovers",
                 sys_cmp, ulpi_cmp, words, partial, bytes, handovers);
        if (mismatches != 0 || words < 1000 || partial < 500 || bytes < 1000)
            $display("FAIL: %0d mismatches", mismatches);
        else
            $display("PASS usb_bufs: usb_bufs_ehls equal in every clock of each side");
        $finish;
    end
endmodule
