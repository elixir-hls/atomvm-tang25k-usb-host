// usb_xact_ehls: EHLS.USBHost.Xact.Compare.usb_xact as one module, written by mix ehls.verilog (elixir-hls); do not edit.
/* Machine-generated using Migen */
module usb_xact_ehls(
	input [6:0] addr,
	input [7:0] buf_tx_rbyte,
	input clk,
	input data1,
	input [3:0] endp,
	input [1:0] kind,
	input [9:0] len,
	input rst,
	input rx_active,
	input [7:0] rx_data,
	input rx_end,
	input rx_err,
	input rx_valid,
	input sof_en,
	input [22:0] split,
	input start,
	input tx_abort,
	input tx_ack,
	input tx_done,
	input [15:0] uf_timer,
	output [8:0] buf_rx_waddr,
	output [7:0] buf_rx_wbyte,
	output buf_rx_we,
	output [8:0] buf_tx_raddr,
	output busy,
	output [15:0] count,
	output done,
	output [5:0] flags,
	output [7:0] pid,
	output [9:0] rx_len,
	output [7:0] tx_data,
	output tx_last,
	output tx_valid
);

wire ehls_a0528d897f495830_ulpi_clk;
wire ehls_a0528d897f495830_ulpi_rst;
wire [63:0] levelwiring0;
wire [63:0] levelwiring1;
wire [63:0] levelwiring2;
wire [63:0] levelwiring3;
wire [63:0] levelwiring4;
wire [63:0] levelwiring5;
wire [63:0] levelwiring6;
wire [63:0] levelwiring7;
wire [63:0] levelwiring8;
wire [63:0] levelwiring9;
wire [63:0] levelwiring10;
wire [63:0] levelwiring11;
wire [63:0] levelwiring12;
reg [177:0] levelwiring_state = 178'd664603856687958337459909195380817920;
wire [78:0] levelwiring_value;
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
wire [63:0] levelwiring30;
wire [63:0] levelwiring31;
wire [63:0] levelwiring32;
wire [63:0] levelwiring33;
wire [63:0] levelwiring34;
wire [63:0] levelwiring35;
wire [88:0] slice_proxy0;
wire [47:0] slice_proxy1;
wire [2:0] slice_proxy2;
wire [11:0] slice_proxy3;
wire [88:0] slice_proxy4;
wire [47:0] slice_proxy5;
wire [2:0] slice_proxy6;
wire [11:0] slice_proxy7;
wire [88:0] slice_proxy8;
wire [47:0] slice_proxy9;
wire [2:0] slice_proxy10;
wire [11:0] slice_proxy11;
wire [88:0] slice_proxy12;
wire [47:0] slice_proxy13;
wire [2:0] slice_proxy14;
wire [11:0] slice_proxy15;
wire [88:0] slice_proxy16;
wire [47:0] slice_proxy17;
wire [2:0] slice_proxy18;
wire [11:0] slice_proxy19;
wire [88:0] slice_proxy20;
wire [47:0] slice_proxy21;
wire [2:0] slice_proxy22;
wire [11:0] slice_proxy23;
wire [88:0] slice_proxy24;
wire [47:0] slice_proxy25;
wire [2:0] slice_proxy26;
wire [11:0] slice_proxy27;
wire [88:0] slice_proxy28;
wire [47:0] slice_proxy29;
wire [2:0] slice_proxy30;
wire [11:0] slice_proxy31;
wire [88:0] slice_proxy32;
wire [47:0] slice_proxy33;
wire [2:0] slice_proxy34;
wire [11:0] slice_proxy35;
wire [88:0] slice_proxy36;
wire [47:0] slice_proxy37;
wire [2:0] slice_proxy38;
wire [11:0] slice_proxy39;
wire [88:0] slice_proxy40;
wire [47:0] slice_proxy41;
wire [2:0] slice_proxy42;
wire [11:0] slice_proxy43;
wire [88:0] slice_proxy44;
wire [47:0] slice_proxy45;
wire [2:0] slice_proxy46;
wire [11:0] slice_proxy47;
wire [88:0] slice_proxy48;
wire [47:0] slice_proxy49;
wire [2:0] slice_proxy50;
wire [11:0] slice_proxy51;
wire [88:0] slice_proxy52;
wire [47:0] slice_proxy53;
wire [2:0] slice_proxy54;
wire [11:0] slice_proxy55;
wire [88:0] slice_proxy56;
wire [47:0] slice_proxy57;
wire [2:0] slice_proxy58;
wire [11:0] slice_proxy59;
wire [88:0] slice_proxy60;
wire [47:0] slice_proxy61;
wire [2:0] slice_proxy62;
wire [11:0] slice_proxy63;
wire [88:0] slice_proxy64;
wire [47:0] slice_proxy65;
wire [2:0] slice_proxy66;
wire [11:0] slice_proxy67;
wire [88:0] slice_proxy68;
wire [47:0] slice_proxy69;
wire [2:0] slice_proxy70;
wire [11:0] slice_proxy71;
wire [88:0] slice_proxy72;
wire [47:0] slice_proxy73;
wire [2:0] slice_proxy74;
wire [11:0] slice_proxy75;

// synthesis translate_off
reg dummy_s;
initial dummy_s <= 1'd0;
// synthesis translate_on

assign ehls_a0528d897f495830_ulpi_clk = clk;
assign ehls_a0528d897f495830_ulpi_rst = rst;
assign levelwiring_value = {levelwiring12[15:0], levelwiring11[5:0], levelwiring10[9:0], levelwiring9[7:0], levelwiring8[0], levelwiring7[7:0], levelwiring6[8:0], levelwiring5[0], levelwiring4[0], levelwiring3[8:0], levelwiring2[0], levelwiring1[7:0], levelwiring0[0]};
assign tx_valid = levelwiring_value[0];
assign tx_data = levelwiring_value[8:1];
assign tx_last = levelwiring_value[9];
assign buf_tx_raddr = levelwiring_value[18:10];
assign busy = levelwiring_value[19];
assign buf_rx_we = levelwiring_value[20];
assign buf_rx_waddr = levelwiring_value[29:21];
assign buf_rx_wbyte = levelwiring_value[37:30];
assign done = levelwiring_value[38];
assign pid = levelwiring_value[46:39];
assign rx_len = levelwiring_value[56:47];
assign flags = levelwiring_value[62:57];
assign count = levelwiring_value[78:63];
assign slice_proxy1 = {split[22:0], len[9:0], data1, endp[3:0], addr[6:0], kind[1:0], start};
assign slice_proxy2 = {tx_abort, tx_done, tx_ack};
assign slice_proxy3 = {rx_err, rx_end, rx_data[7:0], rx_valid, rx_active};
assign slice_proxy0 = {buf_tx_rbyte[7:0], slice_proxy3[11:0], slice_proxy2[2:0], uf_timer[15:0], sof_en, slice_proxy1[47:0], rst};
assign slice_proxy5 = {split[22:0], len[9:0], data1, endp[3:0], addr[6:0], kind[1:0], start};
assign slice_proxy6 = {tx_abort, tx_done, tx_ack};
assign slice_proxy7 = {rx_err, rx_end, rx_data[7:0], rx_valid, rx_active};
assign slice_proxy4 = {buf_tx_rbyte[7:0], slice_proxy7[11:0], slice_proxy6[2:0], uf_timer[15:0], sof_en, slice_proxy5[47:0], rst};
assign slice_proxy9 = {split[22:0], len[9:0], data1, endp[3:0], addr[6:0], kind[1:0], start};
assign slice_proxy10 = {tx_abort, tx_done, tx_ack};
assign slice_proxy11 = {rx_err, rx_end, rx_data[7:0], rx_valid, rx_active};
assign slice_proxy8 = {buf_tx_rbyte[7:0], slice_proxy11[11:0], slice_proxy10[2:0], uf_timer[15:0], sof_en, slice_proxy9[47:0], rst};
assign slice_proxy13 = {split[22:0], len[9:0], data1, endp[3:0], addr[6:0], kind[1:0], start};
assign slice_proxy14 = {tx_abort, tx_done, tx_ack};
assign slice_proxy15 = {rx_err, rx_end, rx_data[7:0], rx_valid, rx_active};
assign slice_proxy12 = {buf_tx_rbyte[7:0], slice_proxy15[11:0], slice_proxy14[2:0], uf_timer[15:0], sof_en, slice_proxy13[47:0], rst};
assign slice_proxy17 = {split[22:0], len[9:0], data1, endp[3:0], addr[6:0], kind[1:0], start};
assign slice_proxy18 = {tx_abort, tx_done, tx_ack};
assign slice_proxy19 = {rx_err, rx_end, rx_data[7:0], rx_valid, rx_active};
assign slice_proxy16 = {buf_tx_rbyte[7:0], slice_proxy19[11:0], slice_proxy18[2:0], uf_timer[15:0], sof_en, slice_proxy17[47:0], rst};
assign slice_proxy21 = {split[22:0], len[9:0], data1, endp[3:0], addr[6:0], kind[1:0], start};
assign slice_proxy22 = {tx_abort, tx_done, tx_ack};
assign slice_proxy23 = {rx_err, rx_end, rx_data[7:0], rx_valid, rx_active};
assign slice_proxy20 = {buf_tx_rbyte[7:0], slice_proxy23[11:0], slice_proxy22[2:0], uf_timer[15:0], sof_en, slice_proxy21[47:0], rst};
assign slice_proxy25 = {split[22:0], len[9:0], data1, endp[3:0], addr[6:0], kind[1:0], start};
assign slice_proxy26 = {tx_abort, tx_done, tx_ack};
assign slice_proxy27 = {rx_err, rx_end, rx_data[7:0], rx_valid, rx_active};
assign slice_proxy24 = {buf_tx_rbyte[7:0], slice_proxy27[11:0], slice_proxy26[2:0], uf_timer[15:0], sof_en, slice_proxy25[47:0], rst};
assign slice_proxy29 = {split[22:0], len[9:0], data1, endp[3:0], addr[6:0], kind[1:0], start};
assign slice_proxy30 = {tx_abort, tx_done, tx_ack};
assign slice_proxy31 = {rx_err, rx_end, rx_data[7:0], rx_valid, rx_active};
assign slice_proxy28 = {buf_tx_rbyte[7:0], slice_proxy31[11:0], slice_proxy30[2:0], uf_timer[15:0], sof_en, slice_proxy29[47:0], rst};
assign slice_proxy33 = {split[22:0], len[9:0], data1, endp[3:0], addr[6:0], kind[1:0], start};
assign slice_proxy34 = {tx_abort, tx_done, tx_ack};
assign slice_proxy35 = {rx_err, rx_end, rx_data[7:0], rx_valid, rx_active};
assign slice_proxy32 = {buf_tx_rbyte[7:0], slice_proxy35[11:0], slice_proxy34[2:0], uf_timer[15:0], sof_en, slice_proxy33[47:0], rst};
assign slice_proxy37 = {split[22:0], len[9:0], data1, endp[3:0], addr[6:0], kind[1:0], start};
assign slice_proxy38 = {tx_abort, tx_done, tx_ack};
assign slice_proxy39 = {rx_err, rx_end, rx_data[7:0], rx_valid, rx_active};
assign slice_proxy36 = {buf_tx_rbyte[7:0], slice_proxy39[11:0], slice_proxy38[2:0], uf_timer[15:0], sof_en, slice_proxy37[47:0], rst};
assign slice_proxy41 = {split[22:0], len[9:0], data1, endp[3:0], addr[6:0], kind[1:0], start};
assign slice_proxy42 = {tx_abort, tx_done, tx_ack};
assign slice_proxy43 = {rx_err, rx_end, rx_data[7:0], rx_valid, rx_active};
assign slice_proxy40 = {buf_tx_rbyte[7:0], slice_proxy43[11:0], slice_proxy42[2:0], uf_timer[15:0], sof_en, slice_proxy41[47:0], rst};
assign slice_proxy45 = {split[22:0], len[9:0], data1, endp[3:0], addr[6:0], kind[1:0], start};
assign slice_proxy46 = {tx_abort, tx_done, tx_ack};
assign slice_proxy47 = {rx_err, rx_end, rx_data[7:0], rx_valid, rx_active};
assign slice_proxy44 = {buf_tx_rbyte[7:0], slice_proxy47[11:0], slice_proxy46[2:0], uf_timer[15:0], sof_en, slice_proxy45[47:0], rst};
assign slice_proxy49 = {split[22:0], len[9:0], data1, endp[3:0], addr[6:0], kind[1:0], start};
assign slice_proxy50 = {tx_abort, tx_done, tx_ack};
assign slice_proxy51 = {rx_err, rx_end, rx_data[7:0], rx_valid, rx_active};
assign slice_proxy48 = {buf_tx_rbyte[7:0], slice_proxy51[11:0], slice_proxy50[2:0], uf_timer[15:0], sof_en, slice_proxy49[47:0], rst};
assign slice_proxy53 = {split[22:0], len[9:0], data1, endp[3:0], addr[6:0], kind[1:0], start};
assign slice_proxy54 = {tx_abort, tx_done, tx_ack};
assign slice_proxy55 = {rx_err, rx_end, rx_data[7:0], rx_valid, rx_active};
assign slice_proxy52 = {buf_tx_rbyte[7:0], slice_proxy55[11:0], slice_proxy54[2:0], uf_timer[15:0], sof_en, slice_proxy53[47:0], rst};
assign slice_proxy57 = {split[22:0], len[9:0], data1, endp[3:0], addr[6:0], kind[1:0], start};
assign slice_proxy58 = {tx_abort, tx_done, tx_ack};
assign slice_proxy59 = {rx_err, rx_end, rx_data[7:0], rx_valid, rx_active};
assign slice_proxy56 = {buf_tx_rbyte[7:0], slice_proxy59[11:0], slice_proxy58[2:0], uf_timer[15:0], sof_en, slice_proxy57[47:0], rst};
assign slice_proxy61 = {split[22:0], len[9:0], data1, endp[3:0], addr[6:0], kind[1:0], start};
assign slice_proxy62 = {tx_abort, tx_done, tx_ack};
assign slice_proxy63 = {rx_err, rx_end, rx_data[7:0], rx_valid, rx_active};
assign slice_proxy60 = {buf_tx_rbyte[7:0], slice_proxy63[11:0], slice_proxy62[2:0], uf_timer[15:0], sof_en, slice_proxy61[47:0], rst};
assign slice_proxy65 = {split[22:0], len[9:0], data1, endp[3:0], addr[6:0], kind[1:0], start};
assign slice_proxy66 = {tx_abort, tx_done, tx_ack};
assign slice_proxy67 = {rx_err, rx_end, rx_data[7:0], rx_valid, rx_active};
assign slice_proxy64 = {buf_tx_rbyte[7:0], slice_proxy67[11:0], slice_proxy66[2:0], uf_timer[15:0], sof_en, slice_proxy65[47:0], rst};
assign slice_proxy69 = {split[22:0], len[9:0], data1, endp[3:0], addr[6:0], kind[1:0], start};
assign slice_proxy70 = {tx_abort, tx_done, tx_ack};
assign slice_proxy71 = {rx_err, rx_end, rx_data[7:0], rx_valid, rx_active};
assign slice_proxy68 = {buf_tx_rbyte[7:0], slice_proxy71[11:0], slice_proxy70[2:0], uf_timer[15:0], sof_en, slice_proxy69[47:0], rst};
assign slice_proxy73 = {split[22:0], len[9:0], data1, endp[3:0], addr[6:0], kind[1:0], start};
assign slice_proxy74 = {tx_abort, tx_done, tx_ack};
assign slice_proxy75 = {rx_err, rx_end, rx_data[7:0], rx_valid, rx_active};
assign slice_proxy72 = {buf_tx_rbyte[7:0], slice_proxy75[11:0], slice_proxy74[2:0], uf_timer[15:0], sof_en, slice_proxy73[47:0], rst};

always @(posedge ehls_a0528d897f495830_ulpi_clk) begin
	levelwiring_state <= {levelwiring35[15:0], levelwiring34[5:0], levelwiring33[9:0], levelwiring32[7:0], levelwiring31[0], levelwiring30[7:0], levelwiring29[8:0], levelwiring28[0], levelwiring27[15:0], levelwiring26[10:0], levelwiring25[0], levelwiring24[11:0], levelwiring23[0], levelwiring22[15:0], levelwiring21[9:0], levelwiring20[1:0], levelwiring19[22:0], levelwiring18[9:0], levelwiring17[0], levelwiring16[3:0], levelwiring15[6:0], levelwiring14[1:0], levelwiring13[2:0]};
	if (ehls_a0528d897f495830_ulpi_rst) begin
	end
end

ehls_usb_host_xact_compare_usb_xact__wire_24 ehls_usb_host_xact_compare_usb_xact__wire_24(
	.arg0({63'd0, slice_proxy0[0]}),
	.arg1({63'd0, slice_proxy4[1]}),
	.arg10({63'd0, slice_proxy8[66]}),
	.arg11({63'd0, slice_proxy12[67]}),
	.arg12({63'd0, slice_proxy16[68]}),
	.arg13({63'd0, slice_proxy20[69]}),
	.arg14({63'd0, slice_proxy24[70]}),
	.arg15({56'd0, slice_proxy28[78:71]}),
	.arg16({63'd0, slice_proxy32[79]}),
	.arg17({63'd0, slice_proxy36[80]}),
	.arg18({56'd0, slice_proxy40[88:81]}),
	.arg19({61'd0, levelwiring_state[2:0]}),
	.arg2({62'd0, slice_proxy44[3:2]}),
	.arg20({62'd0, levelwiring_state[4:3]}),
	.arg21({57'd0, levelwiring_state[11:5]}),
	.arg22({60'd0, levelwiring_state[15:12]}),
	.arg23({63'd0, levelwiring_state[16]}),
	.arg24({54'd0, levelwiring_state[26:17]}),
	.arg25({41'd0, levelwiring_state[49:27]}),
	.arg26({62'd0, levelwiring_state[51:50]}),
	.arg27({54'd0, levelwiring_state[61:52]}),
	.arg28({48'd0, levelwiring_state[77:62]}),
	.arg29({63'd0, levelwiring_state[78]}),
	.arg3({57'd0, slice_proxy48[10:4]}),
	.arg30({52'd0, levelwiring_state[90:79]}),
	.arg31({63'd0, levelwiring_state[91]}),
	.arg32({53'd0, levelwiring_state[102:92]}),
	.arg33({48'd0, levelwiring_state[118:103]}),
	.arg34({63'd0, levelwiring_state[119]}),
	.arg35({55'd0, levelwiring_state[128:120]}),
	.arg36({56'd0, levelwiring_state[136:129]}),
	.arg37({63'd0, levelwiring_state[137]}),
	.arg38({56'd0, levelwiring_state[145:138]}),
	.arg39({54'd0, levelwiring_state[155:146]}),
	.arg4({60'd0, slice_proxy52[14:11]}),
	.arg40({58'd0, levelwiring_state[161:156]}),
	.arg41({48'd0, levelwiring_state[177:162]}),
	.arg5({63'd0, slice_proxy56[15]}),
	.arg6({54'd0, slice_proxy60[25:16]}),
	.arg7({41'd0, slice_proxy64[48:26]}),
	.arg8({63'd0, slice_proxy68[49]}),
	.arg9({48'd0, slice_proxy72[65:50]}),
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
	.value30(levelwiring30),
	.value31(levelwiring31),
	.value32(levelwiring32),
	.value33(levelwiring33),
	.value34(levelwiring34),
	.value35(levelwiring35),
	.value4(levelwiring4),
	.value5(levelwiring5),
	.value6(levelwiring6),
	.value7(levelwiring7),
	.value8(levelwiring8),
	.value9(levelwiring9)
);

endmodule


// Generated by CIRCT firtool-1.160.0
module ehls_usb_host_xact_compare_usb_xact__wire_24(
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
                arg38,
                arg39,
                arg40,
                arg41,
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
                value29,
                value30,
                value31,
                value32,
                value33,
                value34,
                value35
);

  wire        _GEN = &(arg19[2:0]);
  wire        _GEN_0 = _GEN & ~(arg29[0]);
  wire        _GEN_1 = arg19[2:0] == 3'h2;
  wire        _GEN_2 = _GEN_1 & ~(arg29[0]);
  wire        _GEN_3 = arg19[2:0] == 3'h3;
  wire        _GEN_4 = _GEN_3 & ~(arg29[0]);
  wire        _GEN_5 = arg19[2:0] == 3'h5;
  wire        _GEN_6 = _GEN_5 & ~(arg29[0]);
  wire [15:0] _GEN_7 = ~(arg28[15:0]);
  wire        _GEN_8 = arg26[1:0] == 2'h0;
  wire        _GEN_9 = arg26[1:0] == 2'h1;
  wire        _GEN_10 = arg26[1:0] == 2'h2;
  reg  [7:0]  casez_tmp;
  wire [18:0] _GEN_11 =
    {arg25[21:18], 15'h0} | {4'h0, arg25[17:11], 8'h0} | {11'h0, arg25[1], 7'h0}
    | {12'h0, arg25[10:4]};
  wire [4:0]  _GEN_12 = ~(_GEN_11[0]) ? 5'h1B : 5'h1E;
  wire [4:0]  _GEN_13 =
    _GEN_12[4] ^ _GEN_11[1] ? {_GEN_12[3:0] ^ 4'h2, 1'h1} : {_GEN_12[3:0], 1'h0};
  wire [4:0]  _GEN_14 =
    _GEN_13[4] ^ _GEN_11[2] ? {_GEN_13[3:0] ^ 4'h2, 1'h1} : {_GEN_13[3:0], 1'h0};
  wire [4:0]  _GEN_15 =
    _GEN_14[4] ^ _GEN_11[3] ? {_GEN_14[3:0] ^ 4'h2, 1'h1} : {_GEN_14[3:0], 1'h0};
  wire [4:0]  _GEN_16 =
    _GEN_15[4] ^ _GEN_11[4] ? {_GEN_15[3:0] ^ 4'h2, 1'h1} : {_GEN_15[3:0], 1'h0};
  wire [4:0]  _GEN_17 =
    _GEN_16[4] ^ _GEN_11[5] ? {_GEN_16[3:0] ^ 4'h2, 1'h1} : {_GEN_16[3:0], 1'h0};
  wire [4:0]  _GEN_18 =
    _GEN_17[4] ^ _GEN_11[6] ? {_GEN_17[3:0] ^ 4'h2, 1'h1} : {_GEN_17[3:0], 1'h0};
  wire [4:0]  _GEN_19 =
    _GEN_18[4] ^ _GEN_11[7] ? {_GEN_18[3:0] ^ 4'h2, 1'h1} : {_GEN_18[3:0], 1'h0};
  wire [4:0]  _GEN_20 =
    _GEN_19[4] ^ _GEN_11[8] ? {_GEN_19[3:0] ^ 4'h2, 1'h1} : {_GEN_19[3:0], 1'h0};
  wire [4:0]  _GEN_21 =
    _GEN_20[4] ^ _GEN_11[9] ? {_GEN_20[3:0] ^ 4'h2, 1'h1} : {_GEN_20[3:0], 1'h0};
  wire [4:0]  _GEN_22 =
    _GEN_21[4] ^ _GEN_11[10] ? {_GEN_21[3:0] ^ 4'h2, 1'h1} : {_GEN_21[3:0], 1'h0};
  wire [4:0]  _GEN_23 =
    _GEN_22[4] ^ _GEN_11[11] ? {_GEN_22[3:0] ^ 4'h2, 1'h1} : {_GEN_22[3:0], 1'h0};
  wire [4:0]  _GEN_24 =
    _GEN_23[4] ^ _GEN_11[12] ? {_GEN_23[3:0] ^ 4'h2, 1'h1} : {_GEN_23[3:0], 1'h0};
  wire [4:0]  _GEN_25 =
    _GEN_24[4] ^ _GEN_11[13] ? {_GEN_24[3:0] ^ 4'h2, 1'h1} : {_GEN_24[3:0], 1'h0};
  wire [4:0]  _GEN_26 =
    _GEN_25[4] ^ _GEN_11[14] ? {_GEN_25[3:0] ^ 4'h2, 1'h1} : {_GEN_25[3:0], 1'h0};
  wire [4:0]  _GEN_27 =
    _GEN_26[4] ^ _GEN_11[15] ? {_GEN_26[3:0] ^ 4'h2, 1'h1} : {_GEN_26[3:0], 1'h0};
  wire [4:0]  _GEN_28 =
    _GEN_27[4] ^ _GEN_11[16] ? {_GEN_27[3:0] ^ 4'h2, 1'h1} : {_GEN_27[3:0], 1'h0};
  wire [4:0]  _GEN_29 =
    _GEN_28[4] ^ _GEN_11[17] ? {_GEN_28[3:0] ^ 4'h2, 1'h1} : {_GEN_28[3:0], 1'h0};
  wire [4:0]  _GEN_30 =
    _GEN_29[4] ^ _GEN_11[18] ? {_GEN_29[3:0] ^ 4'h2, 1'h1} : {_GEN_29[3:0], 1'h0};
  always @(*) begin
    casez (arg26[1:0])
      2'b00:
        casez_tmp = 8'h48;
      2'b01:
        casez_tmp = _GEN_11[7:0];
      2'b10:
        casez_tmp = _GEN_11[15:8];
      default:
        casez_tmp =
          {~({_GEN_30[0], 4'h0} | {1'h0, _GEN_30[1], 3'h0} | {2'h0, _GEN_30[2], 2'h0}
             | {3'h0, _GEN_30[3], 1'h0} | {4'h0, _GEN_30[4]}),
           3'h0} | {5'h0, _GEN_11[18:16]};
    endcase
  end // always @(*)
  wire        _GEN_31 = arg20[1:0] == 2'h2;
  reg  [7:0]  casez_tmp_0;
  always @(*) begin
    casez (arg20[1:0])
      2'b00:
        casez_tmp_0 = 8'h2D;
      2'b01:
        casez_tmp_0 = 8'hE1;
      2'b10:
        casez_tmp_0 = 8'h69;
      default:
        casez_tmp_0 = 8'hB4;
    endcase
  end // always @(*)
  wire [10:0] _GEN_32 = {arg22[3:0], 7'h0} | {4'h0, arg21[6:0]};
  wire [4:0]  _GEN_33 = ~(_GEN_32[0]) ? 5'h1B : 5'h1E;
  wire [4:0]  _GEN_34 =
    _GEN_33[4] ^ _GEN_32[1] ? {_GEN_33[3:0] ^ 4'h2, 1'h1} : {_GEN_33[3:0], 1'h0};
  wire [4:0]  _GEN_35 =
    _GEN_34[4] ^ _GEN_32[2] ? {_GEN_34[3:0] ^ 4'h2, 1'h1} : {_GEN_34[3:0], 1'h0};
  wire [4:0]  _GEN_36 =
    _GEN_35[4] ^ _GEN_32[3] ? {_GEN_35[3:0] ^ 4'h2, 1'h1} : {_GEN_35[3:0], 1'h0};
  wire [4:0]  _GEN_37 =
    _GEN_36[4] ^ _GEN_32[4] ? {_GEN_36[3:0] ^ 4'h2, 1'h1} : {_GEN_36[3:0], 1'h0};
  wire [4:0]  _GEN_38 =
    _GEN_37[4] ^ _GEN_32[5] ? {_GEN_37[3:0] ^ 4'h2, 1'h1} : {_GEN_37[3:0], 1'h0};
  wire [4:0]  _GEN_39 =
    _GEN_38[4] ^ _GEN_32[6] ? {_GEN_38[3:0] ^ 4'h2, 1'h1} : {_GEN_38[3:0], 1'h0};
  wire [4:0]  _GEN_40 =
    _GEN_39[4] ^ _GEN_32[7] ? {_GEN_39[3:0] ^ 4'h2, 1'h1} : {_GEN_39[3:0], 1'h0};
  wire [4:0]  _GEN_41 =
    _GEN_40[4] ^ _GEN_32[8] ? {_GEN_40[3:0] ^ 4'h2, 1'h1} : {_GEN_40[3:0], 1'h0};
  wire [4:0]  _GEN_42 =
    _GEN_41[4] ^ _GEN_32[9] ? {_GEN_41[3:0] ^ 4'h2, 1'h1} : {_GEN_41[3:0], 1'h0};
  wire [4:0]  _GEN_43 =
    _GEN_42[4] ^ _GEN_32[10] ? {_GEN_42[3:0] ^ 4'h2, 1'h1} : {_GEN_42[3:0], 1'h0};
  wire [10:0] _GEN_44 = {1'h0, arg24[9:0]};
  wire [10:0] _GEN_45 = {1'h0, arg27[9:0]};
  wire        _GEN_46 = _GEN_45 == _GEN_44 + 11'h2;
  wire        _GEN_47 = arg27[9:0] <= arg24[9:0];
  wire [9:0]  _GEN_48 = arg27[9:0] + 10'h1;
  wire        _GEN_49 = (|(arg32[10:0])) & arg38[7:4] == ~(arg38[3:0]);
  wire        _GEN_50 =
    arg38[7:0] == 8'hC3 | arg38[7:0] == 8'h4B | arg38[7:0] == 8'h87 | arg38[7:0] == 8'hF;
  wire        _GEN_51 = arg19[2:0] == 3'h0;
  wire        _GEN_52 = _GEN_51 & arg1[0];
  wire        _GEN_53 = arg19[2:0] == 3'h1;
  wire        _GEN_54 = _GEN_53 & (~(arg8[0]) | (|(arg9[15:6])) & arg9[15:0] < 16'h1770);
  wire        _GEN_55 = _GEN | _GEN_1;
  wire        _GEN_56 = arg11[0] & _GEN;
  wire        _GEN_57 = arg25[0] & arg25[1];
  wire        _GEN_58 = arg11[0] & (arg20[1:0] == 2'h0 | arg20[1:0] == 2'h1) & ~_GEN_57;
  wire        _GEN_59 = arg12[0] | _GEN_56 | ~_GEN_58;
  wire        _GEN_60 = arg12[0] | _GEN_56 | _GEN_58 | ~(arg11[0]);
  wire [15:0] _GEN_61 = arg28[15:0] ^ {8'h0, arg18[7:0]};
  wire [15:0] _GEN_62 =
    _GEN_61[0] ? {1'h1, _GEN_61[15:1] ^ 15'h2001} : {1'h0, _GEN_61[15:1]};
  wire [15:0] _GEN_63 =
    _GEN_62[0] ? {1'h1, _GEN_62[15:1] ^ 15'h2001} : {1'h0, _GEN_62[15:1]};
  wire [15:0] _GEN_64 =
    _GEN_63[0] ? {1'h1, _GEN_63[15:1] ^ 15'h2001} : {1'h0, _GEN_63[15:1]};
  wire [15:0] _GEN_65 =
    _GEN_64[0] ? {1'h1, _GEN_64[15:1] ^ 15'h2001} : {1'h0, _GEN_64[15:1]};
  wire [15:0] _GEN_66 =
    _GEN_65[0] ? {1'h1, _GEN_65[15:1] ^ 15'h2001} : {1'h0, _GEN_65[15:1]};
  wire [15:0] _GEN_67 =
    _GEN_66[0] ? {1'h1, _GEN_66[15:1] ^ 15'h2001} : {1'h0, _GEN_66[15:1]};
  wire [15:0] _GEN_68 =
    _GEN_67[0] ? {1'h1, _GEN_67[15:1] ^ 15'h2001} : {1'h0, _GEN_67[15:1]};
  wire        _GEN_69 = arg12[0] | ~(arg11[0]);
  wire        _GEN_70 = arg19[2:0] == 3'h4;
  wire        _GEN_71 = ~(arg31[0]) & ~(arg13[0]) & ~(arg14[0]);
  wire        _GEN_72 = _GEN_71 & arg30[11:0] == 12'h190;
  wire        _GEN_73 = arg14[0] & arg32[10:0] == 11'h0;
  wire        _GEN_74 = arg14[0] & arg32[10:0] < 11'h201;
  wire [15:0] _GEN_75 = arg33[15:0] ^ {8'h0, arg15[7:0]};
  wire [15:0] _GEN_76 =
    _GEN_75[0] ? {1'h1, _GEN_75[15:1] ^ 15'h2001} : {1'h0, _GEN_75[15:1]};
  wire [15:0] _GEN_77 =
    _GEN_76[0] ? {1'h1, _GEN_76[15:1] ^ 15'h2001} : {1'h0, _GEN_76[15:1]};
  wire [15:0] _GEN_78 =
    _GEN_77[0] ? {1'h1, _GEN_77[15:1] ^ 15'h2001} : {1'h0, _GEN_77[15:1]};
  wire [15:0] _GEN_79 =
    _GEN_78[0] ? {1'h1, _GEN_78[15:1] ^ 15'h2001} : {1'h0, _GEN_78[15:1]};
  wire [15:0] _GEN_80 =
    _GEN_79[0] ? {1'h1, _GEN_79[15:1] ^ 15'h2001} : {1'h0, _GEN_79[15:1]};
  wire [15:0] _GEN_81 =
    _GEN_80[0] ? {1'h1, _GEN_80[15:1] ^ 15'h2001} : {1'h0, _GEN_80[15:1]};
  wire [15:0] _GEN_82 =
    _GEN_81[0] ? {1'h1, _GEN_81[15:1] ^ 15'h2001} : {1'h0, _GEN_81[15:1]};
  wire        _GEN_83 = arg14[0] & arg32[10:0] > 11'h202;
  wire        _GEN_84 = _GEN_74 | _GEN_83 | arg14[0];
  wire        _GEN_85 =
    _GEN_50 & (arg32[10:0] < 11'h3 | arg33[15:0] != 16'hB001 | arg17[0]);
  wire        _GEN_86 = _GEN_50 & ~_GEN_57;
  reg  [2:0]  casez_tmp_1;
  wire [2:0]  _GEN_87 =
    arg12[0] ? 3'h6 : _GEN_56 ? 3'h2 : _GEN_58 ? 3'h3 : arg11[0] ? 3'h4 : arg19[2:0];
  always @(*) begin
    casez (arg19[2:0])
      3'b000:
        casez_tmp_1 = 3'h0;
      3'b001:
        casez_tmp_1 = arg19[2:0];
      3'b010:
        casez_tmp_1 = _GEN_87;
      3'b011:
        casez_tmp_1 =
          arg12[0] ? 3'h6 : arg11[0] ? {1'h1, arg25[0] & arg25[22], 1'h0} : arg19[2:0];
      3'b100:
        casez_tmp_1 =
          arg16[0]
            ? (~_GEN_31 | ~_GEN_49 | _GEN_85 | ~_GEN_86 ? 3'h6 : 3'h5)
            : {1'h1, _GEN_72, 1'h0};
      3'b101:
        casez_tmp_1 = arg12[0] | arg11[0] ? 3'h6 : arg19[2:0];
      3'b110:
        casez_tmp_1 = 3'h0;
      default:
        casez_tmp_1 = _GEN_87;
    endcase
  end // always @(*)
  reg         casez_tmp_2;
  wire        _GEN_88 =
    (arg12[0] | ~_GEN_56 & ~_GEN_58 & ~(arg11[0]))
    & (arg10[0] & arg26[1:0] == {1'h1, _GEN} | arg29[0]);
  wire        _GEN_89 = _GEN_5 & arg10[0] | arg29[0];
  always @(*) begin
    casez (arg19[2:0])
      3'b000:
        casez_tmp_2 = _GEN_89;
      3'b001:
        casez_tmp_2 = arg29[0];
      3'b010:
        casez_tmp_2 = _GEN_88;
      3'b011:
        casez_tmp_2 = _GEN_69 & (arg10[0] & _GEN_46 | arg29[0]);
      3'b100:
        casez_tmp_2 = (~(arg16[0]) | ~_GEN_31 | ~_GEN_49 | _GEN_85 | ~_GEN_86) & arg29[0];
      3'b101:
        casez_tmp_2 = _GEN_89;
      3'b110:
        casez_tmp_2 = _GEN_89;
      default:
        casez_tmp_2 = _GEN_88;
    endcase
  end // always @(*)
  reg  [10:0] casez_tmp_3;
  wire [10:0] _GEN_90 = _GEN_60 ? arg32[10:0] : 11'h0;
  always @(*) begin
    casez (arg19[2:0])
      3'b000:
        casez_tmp_3 = arg32[10:0];
      3'b001:
        casez_tmp_3 = arg32[10:0];
      3'b010:
        casez_tmp_3 = _GEN_90;
      3'b011:
        casez_tmp_3 = _GEN_69 ? arg32[10:0] : 11'h0;
      3'b100:
        casez_tmp_3 = _GEN_73 ? 11'h1 : _GEN_84 ? arg32[10:0] + 11'h1 : arg32[10:0];
      3'b101:
        casez_tmp_3 = arg32[10:0];
      3'b110:
        casez_tmp_3 = arg32[10:0];
      default:
        casez_tmp_3 = _GEN_90;
    endcase
  end // always @(*)
  reg  [5:0]  casez_tmp_4;
  wire [5:0]  _GEN_91 =
    {6{~_GEN_73}} & {6{~_GEN_74}} & {1'h0, _GEN_83, 4'h0} | {5'h0, _GEN_72} | arg40[5:0];
  wire [5:0]  _GEN_92 = {2'h0, arg17[0], 3'h0} | _GEN_91;
  wire [5:0]  _GEN_93 = {4'h0, arg12[0], 1'h0};
  wire [5:0]  _GEN_94 = _GEN_93 | arg40[5:0];
  wire [5:0]  _GEN_95 = {6{_GEN_5}} & _GEN_93 | arg40[5:0];
  always @(*) begin
    casez (arg19[2:0])
      3'b000:
        casez_tmp_4 = _GEN_95;
      3'b001:
        casez_tmp_4 = arg40[5:0];
      3'b010:
        casez_tmp_4 = _GEN_94;
      3'b011:
        casez_tmp_4 = _GEN_94;
      3'b100:
        casez_tmp_4 =
          arg16[0]
            ? (_GEN_31
                 ? (~_GEN_49 ? _GEN_92 | 6'h20 : {3'h0, _GEN_85, 2'h0} | _GEN_92)
                 : {~_GEN_49 | arg32[10:0] != 11'h1, 5'h0} | _GEN_92)
            : _GEN_91;
      3'b101:
        casez_tmp_4 = _GEN_95;
      3'b110:
        casez_tmp_4 = _GEN_95;
      default:
        casez_tmp_4 = _GEN_94;
    endcase
  end // always @(*)
  reg  [15:0] casez_tmp_5;
  wire [15:0] _GEN_96 = arg41[15:0] + 16'h1;
  always @(*) begin
    casez (arg19[2:0])
      3'b000:
        casez_tmp_5 = _GEN_96;
      3'b001:
        casez_tmp_5 = arg41[15:0];
      3'b010:
        casez_tmp_5 = arg41[15:0];
      3'b011:
        casez_tmp_5 = arg41[15:0];
      3'b100:
        casez_tmp_5 = arg41[15:0];
      3'b101:
        casez_tmp_5 = arg41[15:0];
      3'b110:
        casez_tmp_5 = _GEN_96;
      default:
        casez_tmp_5 = arg41[15:0];
    endcase
  end // always @(*)
  wire        _GEN_97 = arg0[0] | ~_GEN_52;
  wire        _GEN_98 = arg0[0] | _GEN_52 | _GEN_51;
  wire        _GEN_99 = arg0[0] | _GEN_52 | _GEN_51 | _GEN_54 | _GEN_53;
  wire        _GEN_100 = arg0[0] | _GEN_52 | _GEN_51 | _GEN_54;
  wire        _GEN_101 =
    arg0[0] | _GEN_52 | _GEN_51 | _GEN_54 | _GEN_53 | _GEN_55 | _GEN_3 | ~_GEN_70
    | _GEN_73 | ~_GEN_74;
  assign value0 = {63'h0, _GEN_0 | _GEN_2 | _GEN_4 | _GEN_6};
  assign value1 =
    {56'h0,
     _GEN_0
       ? casez_tmp
       : _GEN_2
           ? (_GEN_8
                ? {4'h4, casez_tmp_0[3:0]}
                : _GEN_9
                    ? {arg22[0], 7'h0} | {1'h0, arg21[6:0]}
                    : {~({_GEN_43[0], 4'h0} | {1'h0, _GEN_43[1], 3'h0}
                         | {2'h0, _GEN_43[2], 2'h0} | {3'h0, _GEN_43[3], 1'h0}
                         | {4'h0, _GEN_43[4]}),
                       3'h0} | {5'h0, arg22[3:1]})
           : _GEN_4
               ? (arg27[9:0] == 10'h0
                    ? {4'h4, arg23[0], 3'h3}
                    : _GEN_47
                        ? arg18[7:0]
                        : _GEN_45 == _GEN_44 + 11'h1 ? _GEN_7[7:0] : _GEN_7[15:8])
               : {1'h0, _GEN_6 ? 7'h42 : 7'h0}};
  assign value2 =
    {63'h0,
     _GEN_0
       ? ~_GEN_8 & ~_GEN_9 & ~_GEN_10
       : _GEN_2 ? ~_GEN_8 & ~_GEN_9 & _GEN_10 : _GEN_4 ? _GEN_46 : _GEN_6};
  assign value3 = {55'h0, (_GEN_4 & arg10[0] ? _GEN_48[8:0] : arg27[8:0]) - 9'h1};
  assign value4 = {63'h0, |(arg19[2:0])};
  assign value5 = {63'h0, arg34[0]};
  assign value6 = {55'h0, arg35[8:0]};
  assign value7 = {56'h0, arg36[7:0]};
  assign value8 = {63'h0, arg37[0]};
  assign value9 = {56'h0, arg38[7:0]};
  assign value10 = {54'h0, arg39[9:0]};
  assign value11 = {58'h0, arg40[5:0]};
  assign value12 = {48'h0, arg41[15:0]};
  assign value13 =
    {61'h0,
     arg0[0]
       ? 3'h0
       : _GEN_52
           ? 3'h1
           : _GEN_51 ? arg19[2:0] : _GEN_54 ? (arg25[0] ? 3'h7 : 3'h2) : casez_tmp_1};
  assign value14 = {62'h0, _GEN_97 ? arg20[1:0] : arg2[1:0]};
  assign value15 = {57'h0, _GEN_97 ? arg21[6:0] : arg3[6:0]};
  assign value16 = {60'h0, _GEN_97 ? arg22[3:0] : arg4[3:0]};
  assign value17 = {63'h0, _GEN_97 ? arg23[0] : arg5[0]};
  assign value18 =
    {54'h0, _GEN_97 ? arg24[9:0] : arg6[9:0] > 10'h200 ? 10'h200 : arg6[9:0]};
  assign value19 = {41'h0, _GEN_97 ? arg25[22:0] : arg7[22:0]};
  assign value20 =
    {62'h0,
     _GEN_98
       ? arg26[1:0]
       : _GEN_54
           ? 2'h0
           : _GEN_53 | ~_GEN_55
               ? arg26[1:0]
               : arg12[0] | ~_GEN_56
                   ? (arg10[0] ? arg26[1:0] + 2'h1 : arg26[1:0])
                   : 2'h0};
  assign value21 =
    {54'h0,
     _GEN_99
       ? arg27[9:0]
       : _GEN_55
           ? (_GEN_59 ? arg27[9:0] : 10'h0)
           : _GEN_3 & arg10[0] ? _GEN_48 : arg27[9:0]};
  assign value22 =
    {48'h0,
     _GEN_99
       ? arg28[15:0]
       : _GEN_55
           ? (_GEN_59 ? arg28[15:0] : 16'hFFFF)
           : _GEN_3 & arg10[0] & (|(arg27[9:0])) & _GEN_47
               ? (_GEN_68[0] ? {1'h1, _GEN_68[15:1] ^ 15'h2001} : {1'h0, _GEN_68[15:1]})
               : arg28[15:0]};
  assign value23 = {63'h0, _GEN_98 ? arg29[0] : ~_GEN_54 & casez_tmp_2};
  assign value24 =
    {52'h0,
     _GEN_99
       ? arg30[11:0]
       : _GEN_55
           ? (_GEN_60 ? arg30[11:0] : 12'h0)
           : _GEN_3
               ? (_GEN_69 ? arg30[11:0] : 12'h0)
               : _GEN_70 & _GEN_71 ? arg30[11:0] + 12'h1 : arg30[11:0]};
  assign value25 =
    {63'h0,
     _GEN_99
       ? arg31[0]
       : _GEN_55
           ? _GEN_60 & arg31[0]
           : _GEN_3 ? _GEN_69 & arg31[0] : _GEN_70 & (arg13[0] | arg14[0]) | arg31[0]};
  assign value26 = {53'h0, _GEN_100 ? arg32[10:0] : casez_tmp_3};
  assign value27 =
    {48'h0,
     _GEN_99
       ? arg33[15:0]
       : _GEN_55
           ? (_GEN_60 ? arg33[15:0] : 16'hFFFF)
           : _GEN_3
               ? (_GEN_69 ? arg33[15:0] : 16'hFFFF)
               : ~_GEN_70 | _GEN_73 | ~_GEN_84
                   ? arg33[15:0]
                   : _GEN_82[0]
                       ? {1'h1, _GEN_82[15:1] ^ 15'h2001}
                       : {1'h0, _GEN_82[15:1]}};
  assign value28 =
    {63'h0,
     ~(arg0[0]) & ~_GEN_52 & ~_GEN_51 & ~_GEN_54 & ~_GEN_53 & ~_GEN_55 & ~_GEN_3 & _GEN_70
       & ~_GEN_73 & _GEN_74};
  assign value29 = {55'h0, _GEN_101 ? arg35[8:0] : arg32[8:0] - 9'h1};
  assign value30 = {56'h0, _GEN_101 ? arg36[7:0] : arg15[7:0]};
  assign value31 =
    {63'h0,
     ~(arg0[0]) & ~_GEN_52 & ~_GEN_51 & ~_GEN_54 & ~_GEN_53 & ~_GEN_55 & ~_GEN_3
       & ~_GEN_70 & ~_GEN_5};
  assign value32 =
    {56'h0,
     arg0[0]
       ? arg38[7:0]
       : _GEN_52
           ? 8'h0
           : _GEN_51 | _GEN_54 | _GEN_53 | _GEN_55 | _GEN_3 | ~(_GEN_70 & _GEN_73)
               ? arg38[7:0]
               : arg15[7:0]};
  assign value33 =
    {54'h0,
     arg0[0]
       ? arg39[9:0]
       : _GEN_52
           ? 10'h0
           : _GEN_51 | _GEN_54 | _GEN_53 | _GEN_55 | _GEN_3
             | ~(_GEN_70 & arg16[0] & _GEN_31)
               ? arg39[9:0]
               : arg32[10:0] > 11'h2 ? arg32[9:0] - 10'h3 : 10'h0};
  assign value34 =
    {58'h0,
     arg0[0]
       ? arg40[5:0]
       : _GEN_52 ? 6'h0 : _GEN_51 | _GEN_54 ? arg40[5:0] : casez_tmp_4};
  assign value35 = {48'h0, _GEN_100 ? arg41[15:0] : casez_tmp_5};
endmodule

