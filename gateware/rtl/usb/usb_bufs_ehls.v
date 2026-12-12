// usb_bufs_ehls: EHLS.USBHost.Bufs.Compare.usb_bufs as one module, written by mix ehls.verilog (elixir-hls); do not edit.
/* Machine-generated using Migen */
module usb_bufs_ehls(
	input [6:0] rx_raddr,
	output [31:0] rx_rdata,
	input [6:0] tx_waddr,
	input [31:0] tx_wdata,
	input [3:0] tx_we,
	input [8:0] rx_waddr,
	input [7:0] rx_wbyte,
	input rx_we,
	input [8:0] tx_raddr,
	input ulpi_clk,
	output [7:0] tx_rbyte,
	input sys_clk
);

wire [6:0] memory0_adr;
wire [31:0] memory0_dat_r;
wire [6:0] memory1_adr;
wire [31:0] memory1_dat_r;
wire memory1_we;
wire [31:0] memory1_dat_w;
wire ehls_3ad8cec9ea69ce0b_ulpi_clk;
wire [63:0] levelwiring0;
reg levelwiring_ready = 1'd0;
reg [8:0] levelwiring_stored = 9'd0;
reg [7:0] levelwiring_value;
wire [63:0] levelwiring1;
wire [63:0] levelwiring2;
wire [63:0] levelwiring3;
wire [63:0] levelwiring4;
wire [63:0] levelwiring5;
wire [63:0] levelwiring6;
wire [63:0] levelwiring7;
wire [8:0] levelwiring_address;
wire [6:0] levelwiring_memory1_adr;
wire [31:0] levelwiring_memory1_dat_r;
reg [7:0] levelwiring_out;
reg [1:0] levelwiring_lane = 2'd0;
reg levelwiring_started = 1'd0;
wire [7:0] levelwiring_word;
wire [6:0] levelwiring_memory0_adr;
wire [31:0] levelwiring_memory0_dat_r;
wire [3:0] levelwiring_memory0_we;
wire [31:0] levelwiring_memory0_dat_w;
reg levelwiring_updated = 1'd0;
wire [8:0] f_complexslicelowerer_complexslicelowerer_slice_proxy0;
wire [44:0] f_complexslicelowerer_complexslicelowerer_rhs_slice_proxy0;
wire [8:0] f_complexslicelowerer_complexslicelowerer_slice_proxy1;
wire [44:0] f_complexslicelowerer_complexslicelowerer_rhs_slice_proxy1;
wire [8:0] f_slice_proxy;
wire [44:0] f_rhs_slice_proxy;
wire [7:0] f_complexslicelowerer_slice_proxy;
wire [44:0] f_complexslicelowerer_rhs_slice_proxy;
wire [44:0] f_complexslicelowerer_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy0;
wire [8:0] f_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy0;
wire [44:0] f_complexslicelowerer_complexslicelowerer_complexslicelowerer_rhs_slice_proxy0;
wire [44:0] f_complexslicelowerer_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy1;
wire [8:0] f_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy1;
wire [44:0] f_complexslicelowerer_complexslicelowerer_complexslicelowerer_rhs_slice_proxy1;
wire [44:0] f_complexslicelowerer_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy2;
wire [8:0] f_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy2;
wire [44:0] f_complexslicelowerer_complexslicelowerer_complexslicelowerer_rhs_slice_proxy2;
wire [44:0] f_complexslicelowerer_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy3;
wire [8:0] f_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy3;
wire [44:0] f_complexslicelowerer_complexslicelowerer_complexslicelowerer_rhs_slice_proxy3;
wire [26:0] expr_slice_proxy0;
wire [26:0] expr_slice_proxy1;
wire [44:0] expr_slice_proxy2;
wire [26:0] expr_slice_proxy3;
wire [26:0] expr_slice_proxy4;
wire [44:0] expr_slice_proxy5;
wire [44:0] expr_slice_proxy6;
wire [44:0] expr_slice_proxy7;
wire [44:0] expr_slice_proxy8;
wire [44:0] expr_slice_proxy9;
wire [44:0] expr_slice_proxy10;

// synthesis translate_off
reg dummy_s;
initial dummy_s <= 1'd0;
// synthesis translate_on

assign memory0_adr = rx_raddr;
assign rx_rdata = memory0_dat_r;
assign memory1_adr = tx_waddr;
assign memory1_dat_w = tx_wdata;
assign memory1_we = (tx_we != 1'd0);
assign ehls_3ad8cec9ea69ce0b_ulpi_clk = ulpi_clk;
assign levelwiring_address = (1'd0 ? 1'd0 : (levelwiring_ready ? f_complexslicelowerer_complexslicelowerer_slice_proxy0[8:0] : f_complexslicelowerer_complexslicelowerer_slice_proxy1[8:0]));
assign levelwiring_memory1_adr = levelwiring_address[8:2];

// synthesis translate_off
reg dummy_d;
// synthesis translate_on
always @(*) begin
	levelwiring_out <= 8'd0;
	case (levelwiring_lane)
		1'd0: begin
			levelwiring_out <= levelwiring_memory1_dat_r[7:0];
		end
		1'd1: begin
			levelwiring_out <= levelwiring_memory1_dat_r[15:8];
		end
		2'd2: begin
			levelwiring_out <= levelwiring_memory1_dat_r[23:16];
		end
		2'd3: begin
			levelwiring_out <= levelwiring_memory1_dat_r[31:24];
		end
	endcase
// synthesis translate_off
	dummy_d <= dummy_s;
// synthesis translate_on
end
assign levelwiring_word = (levelwiring_started ? levelwiring_out : 1'd0);
assign levelwiring_memory0_adr = f_slice_proxy[8:2];
assign levelwiring_memory0_dat_w = {4{f_complexslicelowerer_slice_proxy[7:0]}};
assign levelwiring_memory0_we = {(((f_complexslicelowerer_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy3[27] & levelwiring_ready) & (~1'd0)) & (f_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy3[1:0] == 2'd3)), (((f_complexslicelowerer_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy2[27] & levelwiring_ready) & (~1'd0)) & (f_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy2[1:0] == 2'd2)), (((f_complexslicelowerer_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy1[27] & levelwiring_ready) & (~1'd0)) & (f_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy1[1:0] == 1'd1)), (((f_complexslicelowerer_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy0[27] & levelwiring_ready) & (~1'd0)) & (f_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy0[1:0] == 1'd0))};

// synthesis translate_off
reg dummy_d_1;
// synthesis translate_on
always @(*) begin
	levelwiring_value <= 8'd0;
	if (levelwiring_ready) begin
		levelwiring_value <= {levelwiring0[7:0]};
	end else begin
		levelwiring_value <= 1'd0;
	end
// synthesis translate_off
	dummy_d_1 <= dummy_s;
// synthesis translate_on
end
assign tx_rbyte = levelwiring_value;
assign f_complexslicelowerer_complexslicelowerer_rhs_slice_proxy0 = {levelwiring7[7:0], levelwiring6[8:0], levelwiring5[0], levelwiring4[7:0], levelwiring3[8:0], levelwiring2[0], levelwiring1[8:0]};
assign f_complexslicelowerer_complexslicelowerer_slice_proxy0 = f_complexslicelowerer_complexslicelowerer_rhs_slice_proxy0[8:0];
assign f_complexslicelowerer_complexslicelowerer_rhs_slice_proxy1 = {8'd0, 9'd0, 1'd0, 8'd0, 9'd0, 1'd0, levelwiring_stored[8:0]};
assign f_complexslicelowerer_complexslicelowerer_slice_proxy1 = f_complexslicelowerer_complexslicelowerer_rhs_slice_proxy1[8:0];
assign f_rhs_slice_proxy = {levelwiring7[7:0], levelwiring6[8:0], levelwiring5[0], levelwiring4[7:0], levelwiring3[8:0], levelwiring2[0], levelwiring1[8:0]};
assign f_slice_proxy = f_rhs_slice_proxy[36:28];
assign f_complexslicelowerer_rhs_slice_proxy = {levelwiring7[7:0], levelwiring6[8:0], levelwiring5[0], levelwiring4[7:0], levelwiring3[8:0], levelwiring2[0], levelwiring1[8:0]};
assign f_complexslicelowerer_slice_proxy = f_complexslicelowerer_rhs_slice_proxy[44:37];
assign f_complexslicelowerer_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy0 = {levelwiring7[7:0], levelwiring6[8:0], levelwiring5[0], levelwiring4[7:0], levelwiring3[8:0], levelwiring2[0], levelwiring1[8:0]};
assign f_complexslicelowerer_complexslicelowerer_complexslicelowerer_rhs_slice_proxy0 = {levelwiring7[7:0], levelwiring6[8:0], levelwiring5[0], levelwiring4[7:0], levelwiring3[8:0], levelwiring2[0], levelwiring1[8:0]};
assign f_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy0 = f_complexslicelowerer_complexslicelowerer_complexslicelowerer_rhs_slice_proxy0[36:28];
assign f_complexslicelowerer_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy1 = {levelwiring7[7:0], levelwiring6[8:0], levelwiring5[0], levelwiring4[7:0], levelwiring3[8:0], levelwiring2[0], levelwiring1[8:0]};
assign f_complexslicelowerer_complexslicelowerer_complexslicelowerer_rhs_slice_proxy1 = {levelwiring7[7:0], levelwiring6[8:0], levelwiring5[0], levelwiring4[7:0], levelwiring3[8:0], levelwiring2[0], levelwiring1[8:0]};
assign f_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy1 = f_complexslicelowerer_complexslicelowerer_complexslicelowerer_rhs_slice_proxy1[36:28];
assign f_complexslicelowerer_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy2 = {levelwiring7[7:0], levelwiring6[8:0], levelwiring5[0], levelwiring4[7:0], levelwiring3[8:0], levelwiring2[0], levelwiring1[8:0]};
assign f_complexslicelowerer_complexslicelowerer_complexslicelowerer_rhs_slice_proxy2 = {levelwiring7[7:0], levelwiring6[8:0], levelwiring5[0], levelwiring4[7:0], levelwiring3[8:0], levelwiring2[0], levelwiring1[8:0]};
assign f_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy2 = f_complexslicelowerer_complexslicelowerer_complexslicelowerer_rhs_slice_proxy2[36:28];
assign f_complexslicelowerer_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy3 = {levelwiring7[7:0], levelwiring6[8:0], levelwiring5[0], levelwiring4[7:0], levelwiring3[8:0], levelwiring2[0], levelwiring1[8:0]};
assign f_complexslicelowerer_complexslicelowerer_complexslicelowerer_rhs_slice_proxy3 = {levelwiring7[7:0], levelwiring6[8:0], levelwiring5[0], levelwiring4[7:0], levelwiring3[8:0], levelwiring2[0], levelwiring1[8:0]};
assign f_complexslicelowerer_complexslicelowerer_complexslicelowerer_slice_proxy3 = f_complexslicelowerer_complexslicelowerer_complexslicelowerer_rhs_slice_proxy3[36:28];
assign expr_slice_proxy0 = {rx_wbyte[7:0], rx_waddr[8:0], rx_we, tx_raddr[8:0]};
assign expr_slice_proxy1 = {rx_wbyte[7:0], rx_waddr[8:0], rx_we, tx_raddr[8:0]};
assign expr_slice_proxy2 = {8'd0, 9'd0, 1'd0, 8'd0, 9'd0, 1'd0, levelwiring_stored[8:0]};
assign expr_slice_proxy3 = {rx_wbyte[7:0], rx_waddr[8:0], rx_we, tx_raddr[8:0]};
assign expr_slice_proxy4 = {rx_wbyte[7:0], rx_waddr[8:0], rx_we, tx_raddr[8:0]};
assign expr_slice_proxy5 = {8'd0, 9'd0, 1'd0, 8'd0, 9'd0, 1'd0, levelwiring_stored[8:0]};
assign expr_slice_proxy6 = {8'd0, 9'd0, 1'd0, 8'd0, 9'd0, 1'd0, levelwiring_stored[8:0]};
assign expr_slice_proxy7 = {8'd0, 9'd0, 1'd0, 8'd0, 9'd0, 1'd0, levelwiring_stored[8:0]};
assign expr_slice_proxy8 = {8'd0, 9'd0, 1'd0, 8'd0, 9'd0, 1'd0, levelwiring_stored[8:0]};
assign expr_slice_proxy9 = {8'd0, 9'd0, 1'd0, 8'd0, 9'd0, 1'd0, levelwiring_stored[8:0]};
assign expr_slice_proxy10 = {8'd0, 9'd0, 1'd0, 8'd0, 9'd0, 1'd0, levelwiring_stored[8:0]};

always @(posedge ehls_3ad8cec9ea69ce0b_ulpi_clk) begin
	levelwiring_ready <= 1'd1;
	levelwiring_lane <= levelwiring_address[1:0];
	levelwiring_started <= 1'd1;
	if (levelwiring_ready) begin
		levelwiring_stored <= {levelwiring1[8:0]};
	end
	if (levelwiring_ready) begin
		levelwiring_updated <= 1'd1;
	end
end

reg [31:0] usb_bufs_rx_buf[0:127];
reg [6:0] memadr;
reg [6:0] memadr_1;
always @(posedge sys_clk) begin
	memadr <= memory0_adr;
end

always @(posedge ehls_3ad8cec9ea69ce0b_ulpi_clk) begin
	if (levelwiring_memory0_we[0])
		usb_bufs_rx_buf[levelwiring_memory0_adr][7:0] <= levelwiring_memory0_dat_w[7:0];
	if (levelwiring_memory0_we[1])
		usb_bufs_rx_buf[levelwiring_memory0_adr][15:8] <= levelwiring_memory0_dat_w[15:8];
	if (levelwiring_memory0_we[2])
		usb_bufs_rx_buf[levelwiring_memory0_adr][23:16] <= levelwiring_memory0_dat_w[23:16];
	if (levelwiring_memory0_we[3])
		usb_bufs_rx_buf[levelwiring_memory0_adr][31:24] <= levelwiring_memory0_dat_w[31:24];
	memadr_1 <= levelwiring_memory0_adr;
end

assign memory0_dat_r = usb_bufs_rx_buf[memadr];
assign levelwiring_memory0_dat_r = usb_bufs_rx_buf[memadr_1];

initial begin
	begin : usb_bufs_rx_buf_init
		integer i;
		for (i = 0; i < 128; i = i + 1) usb_bufs_rx_buf[i] = 0;
	end
end

reg [31:0] usb_bufs_tx_buf[0:127];
reg [6:0] memadr_2;
reg [6:0] memadr_3;
always @(posedge sys_clk) begin
	if (memory1_we)
		usb_bufs_tx_buf[memory1_adr] <= memory1_dat_w;
	memadr_2 <= memory1_adr;
end

always @(posedge ehls_3ad8cec9ea69ce0b_ulpi_clk) begin
	memadr_3 <= levelwiring_memory1_adr;
end

assign memory1_dat_r = usb_bufs_tx_buf[memadr_2];
assign levelwiring_memory1_dat_r = usb_bufs_tx_buf[memadr_3];

initial begin
	begin : usb_bufs_tx_buf_init
		integer i;
		for (i = 0; i < 128; i = i + 1) usb_bufs_tx_buf[i] = 0;
	end
end

ehls_usb_host_bufs_compare_usb_bufs__wire_6 ehls_usb_host_bufs_compare_usb_bufs__wire_6(
	.arg0({55'd0, expr_slice_proxy0[8:0]}),
	.arg1({63'd0, expr_slice_proxy1[9]}),
	.arg10({56'd0, expr_slice_proxy2[44:37]}),
	.arg11({56'd0, levelwiring_word}),
	.arg2({55'd0, expr_slice_proxy3[18:10]}),
	.arg3({56'd0, expr_slice_proxy4[26:19]}),
	.arg4({55'd0, expr_slice_proxy5[8:0]}),
	.arg5({63'd0, expr_slice_proxy6[9]}),
	.arg6({55'd0, expr_slice_proxy7[18:10]}),
	.arg7({56'd0, expr_slice_proxy8[26:19]}),
	.arg8({63'd0, expr_slice_proxy9[27]}),
	.arg9({55'd0, expr_slice_proxy10[36:28]}),
	.value0(levelwiring0),
	.value1(levelwiring1),
	.value2(levelwiring2),
	.value3(levelwiring3),
	.value4(levelwiring4),
	.value5(levelwiring5),
	.value6(levelwiring6),
	.value7(levelwiring7)
);

endmodule


// Generated by CIRCT firtool-1.160.0
module ehls_usb_host_bufs_compare_usb_bufs__wire_6(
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
  output [63:0] value0,
                value1,
                value2,
                value3,
                value4,
                value5,
                value6,
                value7
);

  assign value0 = {56'h0, arg11[7:0]};
  assign value1 = {55'h0, arg0[8:0]};
  assign value2 = {63'h0, arg5[0]};
  assign value3 = {55'h0, arg6[8:0]};
  assign value4 = {56'h0, arg7[7:0]};
  assign value5 = {63'h0, arg1[0] | arg8[0]};
  assign value6 = {55'h0, arg1[0] ? arg2[8:0] : arg9[8:0]};
  assign value7 = {56'h0, arg1[0] ? arg3[7:0] : arg10[7:0]};
endmodule

