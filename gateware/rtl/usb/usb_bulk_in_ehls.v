// usb_bulk_in_ehls: EHLS.USBHost.BulkIn.Compare.usb_bulk_in as one module, written by mix ehls.verilog (elixir-hls); do not edit.
/* Machine-generated using Migen */
module usb_bulk_in_ehls(
	input [6:0] addr,
	input clk,
	input en,
	input [3:0] endp,
	input init_toggle,
	input m_ready,
	input [15:0] nak_gap,
	input rst,
	input [8:0] rx_waddr,
	input [7:0] rx_wbyte,
	input rx_we,
	input xdone,
	input [5:0] xflags,
	input xgo,
	input [9:0] xlen,
	input [7:0] xpid,
	output [15:0] dups,
	output [15:0] errs,
	output [7:0] m_data,
	output m_valid,
	output [31:0] naks,
	output [31:0] pkts,
	output toggle,
	output xreq
);

wire ehls_0f40fe9a4af687af_ulpi_clk;
wire ehls_0f40fe9a4af687af_ulpi_rst;
wire [63:0] levelwiring0;
wire [63:0] levelwiring1;
wire [63:0] levelwiring2;
wire [63:0] levelwiring3;
wire [63:0] levelwiring4;
wire [63:0] levelwiring5;
wire [63:0] levelwiring6;
wire [63:0] levelwiring7;
reg [176:0] levelwiring_stored = 177'd0;
wire [106:0] levelwiring_value;
wire [63:0] levelwiring8;
wire [63:0] levelwiring9;
wire [63:0] levelwiring10;
wire [63:0] levelwiring11;
wire [63:0] levelwiring12;
wire [63:0] levelwiring13;
wire [63:0] levelwiring14;
wire [63:0] levelwiring15;
wire [63:0] levelwiring16;
wire [63:0] levelwiring17;
wire [63:0] levelwiring18;
wire [63:0] levelwiring19;
wire [63:0] levelwiring20;
wire [63:0] levelwiring21;
wire [63:0] levelwiring22;
wire [63:0] levelwiring23;
wire [63:0] levelwiring24;
wire [63:0] levelwiring25;
wire [63:0] levelwiring26;
wire [63:0] levelwiring27;
wire [63:0] levelwiring28;
wire [63:0] levelwiring29;
wire [9:0] levelwiring_address;
wire [9:0] levelwiring_port_adr;
wire [7:0] levelwiring_port_dat_r;
wire [9:0] levelwiring_wport_adr;
wire [7:0] levelwiring_wport_dat_r;
wire levelwiring_wport_we;
wire [7:0] levelwiring_wport_dat_w;
reg levelwiring_started = 1'd0;
wire [7:0] levelwiring_out;
wire [9:0] f_slice_proxy0;
wire [195:0] f_slice_proxy1;
wire [195:0] f_slice_proxy2;
wire [195:0] f_slice_proxy3;
wire [195:0] f_slice_proxy4;
wire [74:0] expr_slice_proxy0;
wire [74:0] expr_slice_proxy1;
wire [74:0] expr_slice_proxy2;
wire [74:0] expr_slice_proxy3;
wire [74:0] expr_slice_proxy4;
wire [74:0] expr_slice_proxy5;
wire [74:0] expr_slice_proxy6;
wire [195:0] expr_slice_proxy7;
wire [195:0] expr_slice_proxy8;
wire [195:0] expr_slice_proxy9;
wire [195:0] expr_slice_proxy10;
wire [195:0] expr_slice_proxy11;
wire [74:0] expr_slice_proxy12;
wire [195:0] expr_slice_proxy13;
wire [195:0] expr_slice_proxy14;
wire [195:0] expr_slice_proxy15;
wire [195:0] expr_slice_proxy16;
wire [195:0] expr_slice_proxy17;
wire [195:0] expr_slice_proxy18;
wire [195:0] expr_slice_proxy19;
wire [195:0] expr_slice_proxy20;
wire [195:0] expr_slice_proxy21;
wire [195:0] expr_slice_proxy22;
wire [74:0] expr_slice_proxy23;
wire [195:0] expr_slice_proxy24;
wire [195:0] expr_slice_proxy25;
wire [195:0] expr_slice_proxy26;
wire [195:0] expr_slice_proxy27;
wire [195:0] expr_slice_proxy28;
wire [195:0] expr_slice_proxy29;
wire [195:0] expr_slice_proxy30;
wire [74:0] expr_slice_proxy31;
wire [74:0] expr_slice_proxy32;
wire [74:0] expr_slice_proxy33;
wire [74:0] expr_slice_proxy34;
wire [74:0] expr_slice_proxy35;
wire [74:0] expr_slice_proxy36;

// synthesis translate_off
reg dummy_s;
initial dummy_s <= 1'd0;
// synthesis translate_on

assign ehls_0f40fe9a4af687af_ulpi_clk = clk;
assign ehls_0f40fe9a4af687af_ulpi_rst = rst;
assign levelwiring_address = f_slice_proxy0[9:0];
assign levelwiring_port_adr = levelwiring_address[9:0];
assign levelwiring_wport_adr = f_slice_proxy2[187:178];
assign levelwiring_wport_dat_w = f_slice_proxy3[195:188];
assign levelwiring_wport_we = f_slice_proxy4[177];
assign levelwiring_out = (levelwiring_started ? levelwiring_port_dat_r : 1'd0);
assign levelwiring_value = {levelwiring7[0], levelwiring6[15:0], levelwiring5[15:0], levelwiring4[31:0], levelwiring3[31:0], levelwiring2[7:0], levelwiring1[0], levelwiring0[0]};
assign xreq = levelwiring_value[0];
assign m_valid = levelwiring_value[1];
assign m_data = levelwiring_value[9:2];
assign pkts = levelwiring_value[41:10];
assign naks = levelwiring_value[73:42];
assign errs = levelwiring_value[89:74];
assign dups = levelwiring_value[105:90];
assign toggle = levelwiring_value[106];
assign f_slice_proxy1 = {levelwiring29[7:0], levelwiring28[9:0], levelwiring27[0], levelwiring26[0], levelwiring25[15:0], levelwiring24[15:0], levelwiring23[31:0], levelwiring22[31:0], levelwiring21[7:0], levelwiring20[0], levelwiring19[0], levelwiring18[9:0], levelwiring17[0], levelwiring16[15:0], levelwiring15[0], levelwiring14[0], levelwiring13[9:0], levelwiring12[9:0], levelwiring11[1:0], levelwiring10[0], levelwiring9[7:0], levelwiring8[9:0]};
assign f_slice_proxy0 = f_slice_proxy1[9:0];
assign f_slice_proxy2 = {levelwiring29[7:0], levelwiring28[9:0], levelwiring27[0], levelwiring26[0], levelwiring25[15:0], levelwiring24[15:0], levelwiring23[31:0], levelwiring22[31:0], levelwiring21[7:0], levelwiring20[0], levelwiring19[0], levelwiring18[9:0], levelwiring17[0], levelwiring16[15:0], levelwiring15[0], levelwiring14[0], levelwiring13[9:0], levelwiring12[9:0], levelwiring11[1:0], levelwiring10[0], levelwiring9[7:0], levelwiring8[9:0]};
assign f_slice_proxy3 = {levelwiring29[7:0], levelwiring28[9:0], levelwiring27[0], levelwiring26[0], levelwiring25[15:0], levelwiring24[15:0], levelwiring23[31:0], levelwiring22[31:0], levelwiring21[7:0], levelwiring20[0], levelwiring19[0], levelwiring18[9:0], levelwiring17[0], levelwiring16[15:0], levelwiring15[0], levelwiring14[0], levelwiring13[9:0], levelwiring12[9:0], levelwiring11[1:0], levelwiring10[0], levelwiring9[7:0], levelwiring8[9:0]};
assign f_slice_proxy4 = {levelwiring29[7:0], levelwiring28[9:0], levelwiring27[0], levelwiring26[0], levelwiring25[15:0], levelwiring24[15:0], levelwiring23[31:0], levelwiring22[31:0], levelwiring21[7:0], levelwiring20[0], levelwiring19[0], levelwiring18[9:0], levelwiring17[0], levelwiring16[15:0], levelwiring15[0], levelwiring14[0], levelwiring13[9:0], levelwiring12[9:0], levelwiring11[1:0], levelwiring10[0], levelwiring9[7:0], levelwiring8[9:0]};
assign expr_slice_proxy0 = {m_ready, rx_wbyte[7:0], rx_waddr[8:0], rx_we, xlen[9:0], xflags[5:0], xpid[7:0], xdone, xgo, nak_gap[15:0], endp[3:0], addr[6:0], init_toggle, en, rst};
assign expr_slice_proxy1 = {m_ready, rx_wbyte[7:0], rx_waddr[8:0], rx_we, xlen[9:0], xflags[5:0], xpid[7:0], xdone, xgo, nak_gap[15:0], endp[3:0], addr[6:0], init_toggle, en, rst};
assign expr_slice_proxy2 = {m_ready, rx_wbyte[7:0], rx_waddr[8:0], rx_we, xlen[9:0], xflags[5:0], xpid[7:0], xdone, xgo, nak_gap[15:0], endp[3:0], addr[6:0], init_toggle, en, rst};
assign expr_slice_proxy3 = {m_ready, rx_wbyte[7:0], rx_waddr[8:0], rx_we, xlen[9:0], xflags[5:0], xpid[7:0], xdone, xgo, nak_gap[15:0], endp[3:0], addr[6:0], init_toggle, en, rst};
assign expr_slice_proxy4 = {m_ready, rx_wbyte[7:0], rx_waddr[8:0], rx_we, xlen[9:0], xflags[5:0], xpid[7:0], xdone, xgo, nak_gap[15:0], endp[3:0], addr[6:0], init_toggle, en, rst};
assign expr_slice_proxy5 = {m_ready, rx_wbyte[7:0], rx_waddr[8:0], rx_we, xlen[9:0], xflags[5:0], xpid[7:0], xdone, xgo, nak_gap[15:0], endp[3:0], addr[6:0], init_toggle, en, rst};
assign expr_slice_proxy6 = {m_ready, rx_wbyte[7:0], rx_waddr[8:0], rx_we, xlen[9:0], xflags[5:0], xpid[7:0], xdone, xgo, nak_gap[15:0], endp[3:0], addr[6:0], init_toggle, en, rst};
assign expr_slice_proxy7 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy8 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy9 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy10 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy11 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy12 = {m_ready, rx_wbyte[7:0], rx_waddr[8:0], rx_we, xlen[9:0], xflags[5:0], xpid[7:0], xdone, xgo, nak_gap[15:0], endp[3:0], addr[6:0], init_toggle, en, rst};
assign expr_slice_proxy13 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy14 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy15 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy16 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy17 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy18 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy19 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy20 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy21 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy22 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy23 = {m_ready, rx_wbyte[7:0], rx_waddr[8:0], rx_we, xlen[9:0], xflags[5:0], xpid[7:0], xdone, xgo, nak_gap[15:0], endp[3:0], addr[6:0], init_toggle, en, rst};
assign expr_slice_proxy24 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy25 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy26 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy27 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy28 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy29 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy30 = {8'd0, 10'd0, 1'd0, levelwiring_stored[176], levelwiring_stored[175:160], levelwiring_stored[159:144], levelwiring_stored[143:112], levelwiring_stored[111:80], levelwiring_stored[79:72], levelwiring_stored[71], levelwiring_stored[70], levelwiring_stored[69:60], levelwiring_stored[59], levelwiring_stored[58:43], levelwiring_stored[42], levelwiring_stored[41], levelwiring_stored[40:31], levelwiring_stored[30:21], levelwiring_stored[20:19], levelwiring_stored[18], levelwiring_stored[17:10], levelwiring_stored[9:0]};
assign expr_slice_proxy31 = {m_ready, rx_wbyte[7:0], rx_waddr[8:0], rx_we, xlen[9:0], xflags[5:0], xpid[7:0], xdone, xgo, nak_gap[15:0], endp[3:0], addr[6:0], init_toggle, en, rst};
assign expr_slice_proxy32 = {m_ready, rx_wbyte[7:0], rx_waddr[8:0], rx_we, xlen[9:0], xflags[5:0], xpid[7:0], xdone, xgo, nak_gap[15:0], endp[3:0], addr[6:0], init_toggle, en, rst};
assign expr_slice_proxy33 = {m_ready, rx_wbyte[7:0], rx_waddr[8:0], rx_we, xlen[9:0], xflags[5:0], xpid[7:0], xdone, xgo, nak_gap[15:0], endp[3:0], addr[6:0], init_toggle, en, rst};
assign expr_slice_proxy34 = {m_ready, rx_wbyte[7:0], rx_waddr[8:0], rx_we, xlen[9:0], xflags[5:0], xpid[7:0], xdone, xgo, nak_gap[15:0], endp[3:0], addr[6:0], init_toggle, en, rst};
assign expr_slice_proxy35 = {m_ready, rx_wbyte[7:0], rx_waddr[8:0], rx_we, xlen[9:0], xflags[5:0], xpid[7:0], xdone, xgo, nak_gap[15:0], endp[3:0], addr[6:0], init_toggle, en, rst};
assign expr_slice_proxy36 = {m_ready, rx_wbyte[7:0], rx_waddr[8:0], rx_we, xlen[9:0], xflags[5:0], xpid[7:0], xdone, xgo, nak_gap[15:0], endp[3:0], addr[6:0], init_toggle, en, rst};

always @(posedge ehls_0f40fe9a4af687af_ulpi_clk) begin
	levelwiring_started <= 1'd1;
	levelwiring_stored <= {levelwiring26[0], levelwiring25[15:0], levelwiring24[15:0], levelwiring23[31:0], levelwiring22[31:0], levelwiring21[7:0], levelwiring20[0], levelwiring19[0], levelwiring18[9:0], levelwiring17[0], levelwiring16[15:0], levelwiring15[0], levelwiring14[0], levelwiring13[9:0], levelwiring12[9:0], levelwiring11[1:0], levelwiring10[0], levelwiring9[7:0], levelwiring8[9:0]};
	if (ehls_0f40fe9a4af687af_ulpi_rst) begin
	end
end

reg [7:0] ehls_0f40fe9a4af687af_rom_bank[0:1023];
reg [9:0] memadr;
reg [9:0] memadr_1;
always @(posedge ehls_0f40fe9a4af687af_ulpi_clk) begin
	memadr <= levelwiring_port_adr;
end

always @(posedge ehls_0f40fe9a4af687af_ulpi_clk) begin
	if (levelwiring_wport_we)
		ehls_0f40fe9a4af687af_rom_bank[levelwiring_wport_adr] <= levelwiring_wport_dat_w;
	memadr_1 <= levelwiring_wport_adr;
end

assign levelwiring_port_dat_r = ehls_0f40fe9a4af687af_rom_bank[memadr];
assign levelwiring_wport_dat_r = ehls_0f40fe9a4af687af_rom_bank[memadr_1];

initial begin
	begin : ehls_0f40fe9a4af687af_rom_bank_init
		integer i;
		for (i = 0; i < 1024; i = i + 1) ehls_0f40fe9a4af687af_rom_bank[i] = 0;
	end
end

ehls_usb_host_bulk_in_compare_usb_bulk_in__wire_17 ehls_usb_host_bulk_in_compare_usb_bulk_in__wire_17(
	.arg0({63'd0, expr_slice_proxy0[0]}),
	.arg1({63'd0, expr_slice_proxy1[1]}),
	.arg10({54'd0, expr_slice_proxy2[55:46]}),
	.arg11({63'd0, expr_slice_proxy3[56]}),
	.arg12({55'd0, expr_slice_proxy4[65:57]}),
	.arg13({56'd0, expr_slice_proxy5[73:66]}),
	.arg14({63'd0, expr_slice_proxy6[74]}),
	.arg15({54'd0, expr_slice_proxy7[9:0]}),
	.arg16({56'd0, expr_slice_proxy8[17:10]}),
	.arg17({63'd0, expr_slice_proxy9[18]}),
	.arg18({62'd0, expr_slice_proxy10[20:19]}),
	.arg19({54'd0, expr_slice_proxy11[30:21]}),
	.arg2({63'd0, expr_slice_proxy12[2]}),
	.arg20({54'd0, expr_slice_proxy13[40:31]}),
	.arg21({63'd0, expr_slice_proxy14[41]}),
	.arg22({63'd0, expr_slice_proxy15[42]}),
	.arg23({48'd0, expr_slice_proxy16[58:43]}),
	.arg24({63'd0, expr_slice_proxy17[59]}),
	.arg25({54'd0, expr_slice_proxy18[69:60]}),
	.arg26({63'd0, expr_slice_proxy19[70]}),
	.arg27({63'd0, expr_slice_proxy20[71]}),
	.arg28({56'd0, expr_slice_proxy21[79:72]}),
	.arg29({32'd0, expr_slice_proxy22[111:80]}),
	.arg3({57'd0, expr_slice_proxy23[9:3]}),
	.arg30({32'd0, expr_slice_proxy24[143:112]}),
	.arg31({48'd0, expr_slice_proxy25[159:144]}),
	.arg32({48'd0, expr_slice_proxy26[175:160]}),
	.arg33({63'd0, expr_slice_proxy27[176]}),
	.arg34({63'd0, expr_slice_proxy28[177]}),
	.arg35({54'd0, expr_slice_proxy29[187:178]}),
	.arg36({56'd0, expr_slice_proxy30[195:188]}),
	.arg37({56'd0, levelwiring_out}),
	.arg4({60'd0, expr_slice_proxy31[13:10]}),
	.arg5({48'd0, expr_slice_proxy32[29:14]}),
	.arg6({63'd0, expr_slice_proxy33[30]}),
	.arg7({63'd0, expr_slice_proxy34[31]}),
	.arg8({56'd0, expr_slice_proxy35[39:32]}),
	.arg9({58'd0, expr_slice_proxy36[45:40]}),
	.value0(levelwiring0),
	.value1(levelwiring1),
	.value10(levelwiring10),
	.value11(levelwiring11),
	.value12(levelwiring12),
	.value13(levelwiring13),
	.value14(levelwiring14),
	.value15(levelwiring15),
	.value16(levelwiring16),
	.value17(levelwiring17),
	.value18(levelwiring18),
	.value19(levelwiring19),
	.value2(levelwiring2),
	.value20(levelwiring20),
	.value21(levelwiring21),
	.value22(levelwiring22),
	.value23(levelwiring23),
	.value24(levelwiring24),
	.value25(levelwiring25),
	.value26(levelwiring26),
	.value27(levelwiring27),
	.value28(levelwiring28),
	.value29(levelwiring29),
	.value3(levelwiring3),
	.value4(levelwiring4),
	.value5(levelwiring5),
	.value6(levelwiring6),
	.value7(levelwiring7),
	.value8(levelwiring8),
	.value9(levelwiring9)
);

endmodule


// Generated by CIRCT firtool-1.160.0
module ehls_usb_host_bulk_in_compare_usb_bulk_in__wire_17(
  input  [63:0] arg0,
                arg1,
                arg2,
                arg3,
                arg4,
                arg5,
                arg6,
                arg7,
                arg8,
                arg9,
                arg10,
                arg11,
                arg12,
                arg13,
                arg14,
                arg15,
                arg16,
                arg17,
                arg18,
                arg19,
                arg20,
                arg21,
                arg22,
                arg23,
                arg24,
                arg25,
                arg26,
                arg27,
                arg28,
                arg29,
                arg30,
                arg31,
                arg32,
                arg33,
                arg34,
                arg35,
                arg36,
                arg37,
  output [63:0] value0,
                value1,
                value2,
                value3,
                value4,
                value5,
                value6,
                value7,
                value8,
                value9,
                value10,
                value11,
                value12,
                value13,
                value14,
                value15,
                value16,
                value17,
                value18,
                value19,
                value20,
                value21,
                value22,
                value23,
                value24,
                value25,
                value26,
                value27,
                value28,
                value29
);

  wire       _GEN = arg24[0] ? arg18[1] : arg18[0];
  wire [9:0] _GEN_0 = arg24[0] ? arg20[9:0] : arg19[9:0];
  wire       _GEN_1 = arg9[5:0] == 6'h0;
  wire       _GEN_2 = arg8[7:0] == 8'h4B;
  wire       _GEN_3 = arg7[0] & arg21[0];
  wire       _GEN_4 = _GEN_3 & _GEN_1 & (arg8[7:0] == 8'hC3 | _GEN_2);
  wire       _GEN_5 = _GEN_4 & _GEN_2 == arg33[0];
  wire       _GEN_6 = _GEN & ~(arg26[0]) & ~(arg27[0]) & arg25[9:0] == _GEN_0;
  wire       _GEN_7 = _GEN_5 & (|(arg10[9:0]));
  wire       _GEN_8 = _GEN_3 & _GEN_1 & arg8[7:0] == 8'h5A;
  wire       _GEN_9 = _GEN_7 | _GEN_5;
  wire [9:0] _GEN_10 = arg26[0] ? arg25[9:0] + 10'h1 : arg25[9:0];
  wire       _GEN_11 = _GEN_6 ^ arg24[0];
  assign value0 =
    {63'h0,
     arg1[0] & ~(arg21[0]) & ~(arg17[0] ? arg18[1] : arg18[0]) & arg23[15:0] == 16'h0};
  assign value1 = {63'h0, arg27[0]};
  assign value2 = {56'h0, arg28[7:0]};
  assign value3 = {32'h0, arg29[31:0]};
  assign value4 = {32'h0, arg30[31:0]};
  assign value5 = {48'h0, arg31[15:0]};
  assign value6 = {48'h0, arg32[15:0]};
  assign value7 = {63'h0, arg33[0]};
  assign value8 =
    {54'h0, arg0[0] ? 10'h0 : {_GEN_11, 9'h0} | {1'h0, _GEN_6 ? 9'h0 : _GEN_10[8:0]}};
  assign value9 = {56'h0, arg37[7:0]};
  assign value10 = {63'h0, ~(arg0[0]) & (_GEN_7 ^ arg17[0])};
  assign value11 =
    {62'h0,
     arg0[0]
       ? 2'h0
       : (arg18[1:0] | (_GEN_7 ? (arg17[0] ? 2'h2 : 2'h1) : 2'h0)) & 2'h3
         - (_GEN_6 ? (arg24[0] ? 2'h2 : 2'h1) : 2'h0)};
  assign value12 = {54'h0, arg0[0] | ~_GEN_7 | arg17[0] ? arg19[9:0] : arg10[9:0]};
  assign value13 = {54'h0, arg0[0] | ~(_GEN_7 & arg17[0]) ? arg20[9:0] : arg10[9:0]};
  assign value14 =
    {63'h0,
     ~(arg0[0]) & ~_GEN_7 & ~_GEN_5 & ~_GEN_4 & ~_GEN_8 & ~_GEN_3 & (arg6[0] | arg21[0])};
  assign value15 = {63'h0, arg1[0]};
  assign value16 =
    {48'h0,
     arg0[0]
       ? arg23[15:0]
       : _GEN_7 | _GEN_5 | _GEN_4 | ~_GEN_8
           ? ((|(arg23[15:0])) ? arg23[15:0] - 16'h1 : arg23[15:0])
           : arg5[15:0]};
  assign value17 = {63'h0, ~(arg0[0]) & _GEN_11};
  assign value18 = {54'h0, arg0[0] | _GEN_6 ? 10'h0 : _GEN_10};
  assign value19 =
    {63'h0,
     ~(arg0[0]) & ~(arg26[0]) & _GEN & arg25[9:0] != _GEN_0 & (~(arg27[0]) | arg14[0])};
  assign value20 = {63'h0, ~(arg0[0]) & (arg26[0] | ~(arg27[0] & arg14[0]) & arg27[0])};
  assign value21 = {56'h0, arg0[0] | ~(arg26[0]) ? arg28[7:0] : arg16[7:0]};
  assign value22 = {32'h0, arg0[0] | ~_GEN_9 ? arg29[31:0] : arg29[31:0] + 32'h1};
  assign value23 =
    {32'h0,
     arg0[0] | _GEN_7 | _GEN_5 | _GEN_4 | ~_GEN_8 ? arg30[31:0] : arg30[31:0] + 32'h1};
  assign value24 =
    {48'h0,
     arg0[0] | _GEN_7 | _GEN_5 | _GEN_4 | _GEN_8 | ~_GEN_3
       ? arg31[15:0]
       : arg31[15:0] + 16'h1};
  assign value25 =
    {48'h0, arg0[0] | _GEN_7 | _GEN_5 | ~_GEN_4 ? arg32[15:0] : arg32[15:0] + 16'h1};
  assign value26 =
    {63'h0,
     arg0[0]
       ? arg33[0]
       : _GEN_9 ? ~(arg33[0]) : arg1[0] & ~(arg22[0]) ? arg2[0] : arg33[0]};
  assign value27 = {63'h0, arg11[0] | arg34[0]};
  assign value28 = {54'h0, arg11[0] ? {arg17[0], 9'h0} | {1'h0, arg12[8:0]} : arg35[9:0]};
  assign value29 = {56'h0, arg11[0] ? arg13[7:0] : arg36[7:0]};
endmodule

