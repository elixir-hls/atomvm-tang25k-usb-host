// The whole host, as the driver drives it, on ulpi_phy_model.v: top.v from gen_bench.py (`define PKG for the package
// EHLS.USBHost, else gateware/usbh.py's host), its CSRs from csr.vh. The CPU's steps are those of the driver
// (lib/usb_host_driver.ex: a PHY register access, the bus reset with shorter waits, a transaction, the bulk IN
// engine's start / stop); what they read, and
// what the device saw on the bus, go to the log (+log=<file>) without times: run.sh compares the two hosts' logs.
`timescale 1ns / 1ps
`include "csr.vh"

module tb_host_bench;
    reg sys_clk = 1'b0;
    always #10 sys_clk = ~sys_clk;              // 50 MHz
    reg osc = 1'b0;
    always #8.333 osc = ~osc;                   // 60 MHz, the PHY's
    reg osc_en = 1'b1;                          // 0: CLKOUT stopped without a reset (changed while osc is low)
    reg sys_rst = 1'b1;

    reg  [29:0] wb_adr = 30'd0;
    reg  [31:0] wb_dat_w = 32'd0;
    wire [31:0] wb_dat_r;
    reg  [3:0]  wb_sel = 4'd0;
    reg         wb_cyc = 1'b0, wb_stb = 1'b0, wb_we = 1'b0;
    wire        wb_ack;

    wire [7:0] data;
    wire       dir, nxt, stp, phy_rst, ulpi_clk;
    reg [31:0] log;
    reg [31:0] phy_log;                         // the PHY model's log: log, or 0 (nothing) where the hosts may differ

`ifdef PKG
    top dut (.sys_clk(sys_clk), .sys_rst(sys_rst),
             .usbh_ulpi_clk(ulpi_clk), .usbh_data(data), .usbh_dir(dir), .usbh_nxt(nxt), .usbh_stp(stp),
             .usbh_rst(phy_rst),
             .wb_adr(wb_adr), .wb_dat_w(wb_dat_w), .wb_dat_r(wb_dat_r), .wb_sel(wb_sel), .wb_cyc(wb_cyc),
             .wb_stb(wb_stb), .wb_ack(wb_ack), .wb_we(wb_we));
`else
    top dut (.sys_clk(sys_clk), .sys_rst(sys_rst),
             .ulpi_clk(ulpi_clk), .ulpi_data(data), .ulpi_dir(dir), .ulpi_nxt(nxt), .ulpi_stp(stp),
             .ulpi_rst(phy_rst),
             .wb_adr(wb_adr), .wb_dat_w(wb_dat_w), .wb_dat_r(wb_dat_r), .wb_sel(wb_sel), .wb_cyc(wb_cyc),
             .wb_stb(wb_stb), .wb_ack(wb_ack), .wb_we(wb_we));
`endif

    ulpi_phy_model #(.DEV_ADDR(0), .BULK_PACKETS(6)) phy (
        .clk_free(osc & osc_en), .reset(phy_rst), .clk(ulpi_clk), .data(data), .dir(dir), .nxt(nxt), .stp(stp), .log(phy_log));

    // ---- the CPU's bus ----
    task wb_write(input [31:0] a, input [31:0] d);
        begin
            @(posedge sys_clk);
            wb_adr <= a[31:2]; wb_dat_w <= d; wb_sel <= 4'hf; wb_we <= 1'b1; wb_cyc <= 1'b1; wb_stb <= 1'b1;
            @(posedge sys_clk);
            while (!wb_ack) @(posedge sys_clk);
            wb_cyc <= 1'b0; wb_stb <= 1'b0; wb_we <= 1'b0;
        end
    endtask

    task wb_read(input [31:0] a, output [31:0] d);
        begin
            @(posedge sys_clk);
            wb_adr <= a[31:2]; wb_sel <= 4'hf; wb_we <= 1'b0; wb_cyc <= 1'b1; wb_stb <= 1'b1;
            @(posedge sys_clk);
            while (!wb_ack) @(posedge sys_clk);
            d = wb_dat_r;
            wb_cyc <= 1'b0; wb_stb <= 1'b0;
        end
    endtask

    task wait_sys(input integer n);
        integer k;
        for (k = 0; k < n; k = k + 1) @(posedge sys_clk);
    endtask

    // ---- the PHY's registers ----
    task ulpi_access(input [5:0] a, input we, input [7:0] wdata, output [7:0] rdata);
        reg [31:0] st;
        integer t;
        begin
            wb_write(`CSR_REG_CMD, a | (we << 8) | (wdata << 16));
            st = 0;
            for (t = 0; t < 2000 && !st[8]; t = t + 1) wb_read(`CSR_REG_STAT, st);
            if (!st[8]) $fdisplay(log, "ulpi %h timeout", a);
            rdata = st[7:0];
            if (!we) $fdisplay(log, "cpu ulpi read %h = %h", a, rdata);
        end
    endtask

    task ulpi_write(input [5:0] a, input [7:0] v);
        reg [7:0] dummy;
        ulpi_access(a, 1'b1, v, dummy);
    endtask

    task ulpi_read(input [5:0] a);
        reg [7:0] v;
        ulpi_access(a, 1'b0, 8'd0, v);
    endtask

    // ---- transactions ----
    // where the transaction's data is in the buffers: the package's xfer_off; usbh.py has none (0)
    reg [8:0] xoff = 0;
    function [31:0] buf_off(input [8:0] o);
`ifdef PKG
        buf_off = o;
`else
        buf_off = 0;
`endif
    endfunction

    task xact(input [1:0] kind, input [6:0] addr, input [3:0] endp, input data1, input [9:0] len);
        reg [31:0] st, w;
        integer t, k;
        begin
            wb_write(`CSR_XFER_SPLIT, 32'd0);
`ifdef PKG
            wb_write(`CSR_XFER_OFF, xoff);
`endif
            wb_write(`CSR_XFER_CMD, kind | (data1 << 2) | (endp << 4) | (addr << 8) | (len << 16));
            st = 0;
            for (t = 0; t < 5000 && !st[0]; t = t + 1) wb_read(`CSR_XFER_STAT, st);
            if (!st[0]) $fdisplay(log, "cpu xact timeout");
            else begin
                $fwrite(log, "cpu xact kind %0d endp %0d: pid %h flags %h len %0d", kind, endp, st[15:8], st[21:16],
                        st[31:22]);
                if (kind == 2 && st[31:22] != 0) begin
                    $fwrite(log, " data");
                    for (k = 0; k < st[31:22] && k < 64; k = k + 4) begin
                        wb_read(`USBH_BUF + 32'h800 + ((buf_off(xoff) + k) & 32'h1ff), w);
                        $fwrite(log, " %h", w);
                    end
                end
                $fdisplay(log, "");
            end
        end
    endtask

    reg [31:0] v, w0, w1, w2;
    integer t;

    // progress on stdout, the log flushed, and a limit (20 ms of simulated time)
    always #1000000 begin
        $display("%0t us", $time / 1000);
        $fflush(log);
    end
    initial begin
        #40000000;
        $fdisplay(log, "watchdog");
        $fclose(log);
        $finish;
    end

    reg [8*256-1:0] logname;
    initial begin
        if (!$value$plusargs("log=%s", logname)) logname = "bench.log";
        log = $fopen(logname, "w");
        phy_log = log;

        wait_sys(20);
        sys_rst = 1'b0;
        wait_sys(100);

        // the PHY's reset (nif_phy_reset: 10 ms after the release here 40 us)
        wb_write(`CSR_CTRL, 1);
        wait_sys(200);
        wb_write(`CSR_CTRL, 0);
        wait_sys(2000);
        ulpi_read(6'h00); ulpi_read(6'h01); ulpi_read(6'h02); ulpi_read(6'h03);

        // ---- the bus reset ----
        wb_write(`CSR_SOF_CTRL, 0);
        wb_write(`CSR_CHIRP_CTRL, (3 << 4) | (300 << 16));
        ulpi_write(6'h04, 8'h45);
        ulpi_write(6'h0a, 8'h26);
        ulpi_read(6'h0a);
        wait_sys(500);
        ulpi_read(6'h15);
        // bus reset with the HS handshake: the device's K (2000 clocks), the host's K-J pairs of 300 clocks;
        // SE0 120 us, high speed 30 us after the chirp
`ifdef PKG
        // the package's bus reset: the same steps on the ULPI clock, then SOF from frame 0
        // SE0 1100 us here: 66,000 clocks, over 16 bits
        wb_write(`CSR_RESET_CMD, 1100 | (30 << 16));
        wb_read(`CSR_RESET_STAT, v);
        $fdisplay(log, "cpu bus reset under way: done %0d", v[0]);
        for (t = 0; t < 100000 && !v[0]; t = t + 1) wb_read(`CSR_RESET_STAT, v);
`else
        $fdisplay(log, "cpu bus reset under way: done 0");
        wb_write(`CSR_CHIRP_CTRL, 1 | (3 << 4) | (300 << 16));
        ulpi_write(6'h04, 8'h50);
        wait_sys(6000);
        wb_write(`CSR_CHIRP_CTRL, (3 << 4) | (300 << 16));
        wait_sys(1500);
        ulpi_write(6'h04, 8'h40);
        wb_write(`CSR_SOF_FRAME, 0);
        wait_sys(100);
        wb_write(`CSR_SOF_CTRL, 1);
`endif
        // three microframes of SOF
        wait_sys(19000);
        wb_read(`CSR_CHIRP_STAT, v);
        $fdisplay(log, "cpu chirp fires %0d k_seen %0d aborted %0d busy %0d", v[7:0], v[8], v[9], v[10]);
        ulpi_read(6'h04);
        wb_read(`CSR_SOF_STAT, v);
        $fdisplay(log, "cpu sof running %0d", v[31:16] >= 2);

        // ---- a control transfer: GET_DESCRIPTOR (device), its data, the status ----
        wb_write(`USBH_BUF + 0, 32'h01000680);
        wb_write(`USBH_BUF + 4, 32'h00120000);
        xact(2'd0, 7'd0, 4'd0, 1'b0, 10'd8);
        xact(2'd2, 7'd0, 4'd0, 1'b1, 10'd64);
        xact(2'd1, 7'd0, 4'd0, 1'b1, 10'd0);
        // NAK, then data, into rx_buf at 0x104 (the package)
        xoff = 9'h104;
        xact(2'd2, 7'd0, 4'd2, 1'b0, 10'd64);
        xact(2'd2, 7'd0, 4'd2, 1'b0, 10'd64);
        // PING, and an OUT of 5 bytes from tx_buf at 0x1fc, across its end (the package)
        xoff = 0;
        xact(2'd3, 7'd0, 4'd1, 1'b0, 10'd0);
        xoff = 9'h1fc;
        wb_write(`USBH_BUF + buf_off(xoff), 32'h44332211);
        wb_write(`USBH_BUF + ((buf_off(xoff) + 4) & 32'h1ff), 32'h00000055);
        xact(2'd1, 7'd0, 4'd3, 1'b0, 10'd5);
        xoff = 0;

        // ---- the bulk IN engine (usbh_bulk_in_start / stop): six packets, then NAKs ----
        wb_write(`CSR_BULK_CTRL, (1 << 4) | (0 << 8) | (200 << 16));
        wb_write(`CSR_BULK_CTRL, 1 | (1 << 4) | (0 << 8) | (200 << 16));
        v = 0;
        for (t = 0; t < 4000 && v < 6; t = t + 1) begin
            wait_sys(100);
            wb_read(`CSR_BULK_PKTS, v);
        end
        wait_sys(2000);
        wb_write(`CSR_BULK_CTRL, (1 << 4) | (0 << 8) | (200 << 16));
        wait_sys(2000);
        wb_read(`CSR_BULK_PKTS, v);
        $fdisplay(log, "cpu bulk packets %0d", v);
        wb_read(`CSR_BULK_ERR, v);
        $fdisplay(log, "cpu bulk errors %0d dups %0d", v[15:0], v[31:16]);
        wb_read(`CSR_BULK_NAKS, v);
        $fdisplay(log, "cpu bulk naks some %0d", v != 0);

        // ---- the ULPI clock's frequency: three and a half "seconds" (2 ms each here, see gen_bench.py) after the PHY's
        // reset: the package's meter takes the two ticks after a reset as where the next second starts ----
        wait_sys(700000);
        wb_read(`CSR_ULPI_FREQ_VALUE, v);
        $fdisplay(log, "cpu ulpi freq 60 MHz %0d", v >= 119990 && v <= 120010);
        if (!(v >= 119990 && v <= 120010)) $display("ulpi_freq_value %0d", v);

        // ---- two register reads written while CLKOUT is stopped (no reset): when it is back the CPU gets the
        // newest one's answer (usbh.py runs the newest alone; the package may run an older one first, answered with
        // its own number, so the bus is not logged here) ----
        phy_log = 0;
        @(negedge osc) osc_en = 1'b0;
        wb_write(`CSR_REG_CMD, 32'h00);
        wait_sys(50);
        wb_write(`CSR_REG_CMD, 32'h01);
        wait_sys(50);
        @(negedge osc) osc_en = 1'b1;
        v = 0;
        for (t = 0; t < 2000 && !v[8]; t = t + 1) wb_read(`CSR_REG_STAT, v);
        $fdisplay(log, "cpu ulpi newest of two reads while stopped: done %0d data %h", v[8], v[7:0]);
        wait_sys(2000);
        wb_read(`CSR_REG_STAT, v);
        $fdisplay(log, "cpu ulpi after it: done %0d data %h", v[8], v[7:0]);
        phy_log = log;

        // ---- a register read written while the PHY is in reset: it runs once the reset is released ----
        wb_write(`CSR_CTRL, 1);
        wait_sys(200);
        wb_write(`CSR_REG_CMD, 32'h02);
        wait_sys(50);
        wb_write(`CSR_CTRL, 0);
        v = 0;
        for (t = 0; t < 2000 && !v[8]; t = t + 1) wb_read(`CSR_REG_STAT, v);
        $fdisplay(log, "cpu ulpi read written in the reset: done %0d data %h", v[8], v[7:0]);

`ifdef PKG
        // ---- the package's bus reset (no line in the log unless it fails; the PHY's writes not logged) ----
        phy_log = 0;
        // a second reset_cmd written while the first is under way: it runs after it, then done
        wb_write(`CSR_RESET_CMD, 40 | (10 << 16));
        wait_sys(1000);
        wb_read(`CSR_RESET_STAT, v);
        if (v[0]) $fdisplay(log, "pkg: reset_stat done during a bus reset");
        wb_write(`CSR_RESET_CMD, 40 | (10 << 16));
        for (t = 0; t < 100000 && !v[0]; t = t + 1) wb_read(`CSR_RESET_STAT, v);
        if (!v[0]) $fdisplay(log, "pkg: the second reset_cmd never done");
        // a sof_ctrl written during a bus reset does not turn SOF on before its end
        wb_write(`CSR_SOF_CTRL, 0);
        wait_sys(100);
        wb_read(`CSR_SOF_STAT, w0);
        wb_write(`CSR_RESET_CMD, 300 | (10 << 16));
        wb_write(`CSR_SOF_CTRL, 1);
        wait_sys(12500);
        wb_read(`CSR_SOF_STAT, v);
        if (v[31:16] != w0[31:16]) $fdisplay(log, "pkg: SOF sent during a bus reset");
        v = 0;
        for (t = 0; t < 100000 && !v[0]; t = t + 1) wb_read(`CSR_RESET_STAT, v);
        // done kept through the PHY's reset
        wb_write(`CSR_CTRL, 1);
        wait_sys(200);
        wb_write(`CSR_CTRL, 0);
        wait_sys(500);
        wb_read(`CSR_RESET_STAT, v);
        if (!v[0]) $fdisplay(log, "pkg: reset_stat not done after the PHY's reset");
        wait_sys(2000);
        wb_read(`CSR_RESET_STAT, v);
        if (!v[0]) $fdisplay(log, "pkg: reset_stat not done after the PHY's reset");
        // uframe counts microframes (6250 sys clocks) with SOF off, and as SOF does with it on
        wb_write(`CSR_SOF_CTRL, 0);
        wait_sys(100);
        wb_read(`CSR_UFRAME, w0);
        wait_sys(3 * 6250);
        wb_read(`CSR_UFRAME, v);
        if (v[15:0] - w0[15:0] < 2 || v[15:0] - w0[15:0] > 4)
            $fdisplay(log, "pkg: uframe %0d in 3 microframes with SOF off", v[15:0] - w0[15:0]);
        wb_write(`CSR_SOF_CTRL, 1);
        wait_sys(200);
        wb_read(`CSR_UFRAME, w0);
        wb_read(`CSR_SOF_STAT, w1);
        wait_sys(4 * 6250);
        wb_read(`CSR_UFRAME, v);
        wb_read(`CSR_SOF_STAT, w2);
        if ((v[15:0] - w0[15:0]) - (w2[31:16] - w1[31:16]) > 1 && (w2[31:16] - w1[31:16]) - (v[15:0] - w0[15:0]) > 1)
            $fdisplay(log, "pkg: uframe %0d, SOF %0d in 4 microframes", v[15:0] - w0[15:0], w2[31:16] - w1[31:16]);
        phy_log = log;
`endif

        $fdisplay(log, "end");
        $fclose(log);
        $finish;
    end
endmodule
