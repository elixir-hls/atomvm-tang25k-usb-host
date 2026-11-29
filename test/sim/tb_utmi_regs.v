// tb_utmi_regs.v: utmi_host_link's Function Control Reset (a pulse on a write or set with Reset only, never
// kept), and the gap counter wide enough for POST_STP (sh run.sh).
`timescale 1ns/1ps
module tb;
  reg clk = 0; always #8 clk = ~clk;
  reg rst = 1, req = 0, we = 0; reg [5:0] a = 0; reg [7:0] d = 0;
  wire done; wire [7:0] rd; wire phy_reset; integer pulses = 0, err = 0;
  reg pr_d = 0; always @(posedge clk) begin pr_d <= phy_reset; if (phy_reset && !pr_d && !rst) pulses = pulses + 1; end
  utmi_host_link #(.POST_STP(100)) u(.clk(clk), .rst(rst), .reg_req(req), .reg_we(we), .reg_addr(a), .reg_wdata(d),
    .reg_done(done), .reg_rdata(rd), .tx_valid(1'b0), .tx_data(8'h0), .tx_last(1'b0),
    .utmi_txready(1'b0), .utmi_data_in(8'h0), .utmi_rxactive(1'b0), .utmi_rxvalid(1'b0), .utmi_rxerror(1'b0),
    .utmi_linestate(2'b01), .phy_reset(phy_reset));
  task acc(input w, input [5:0] ad, input [7:0] v); begin
    @(posedge clk) begin req <= 1; we <= w; a <= ad; d <= v; end
    @(posedge clk) req <= 0; @(posedge done); repeat (20) @(posedge clk); end endtask
  initial begin
    repeat (4) @(posedge clk); rst <= 0; repeat (4) @(posedge clk);
    acc(1, 6'h04, 8'h60);                      // Reset + SuspendM: one pulse
    if (pulses != 1) begin $display("FAIL write Reset: %0d pulses", pulses); err = err + 1; end
    acc(1, 6'h05, 8'h08); acc(1, 6'h06, 8'h01);  // set / clear without Reset: no pulse
    if (pulses != 1) begin $display("FAIL set/clear re-pulsed: %0d", pulses); err = err + 1; end
    acc(0, 6'h04, 0); if (rd != 8'h48) begin $display("FAIL readback %h", rd); err = err + 1; end
    acc(1, 6'h05, 8'h20);                      // set with Reset: a pulse
    if (pulses != 2) begin $display("FAIL set Reset: %0d", pulses); err = err + 1; end
    if ($bits(u.gap) < 7) begin $display("FAIL gap width %0d", $bits(u.gap)); err = err + 1; end
    if (err) $display("FAIL"); else $display("PASS"); $finish;
  end
endmodule
