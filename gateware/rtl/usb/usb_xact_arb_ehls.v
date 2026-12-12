// usb_xact_arb_ehls: EHLS.USBHost.XactArb.Compare.usb_xact_arb as one module, written by mix ehls.verilog (elixir-hls); do not edit.
/* Machine-generated using Migen */
module usb_xact_arb_ehls(
	input [6:0] bulk_addr,
	input [3:0] bulk_endp,
	input bulk_req,
	input clk,
	input [6:0] cpu_addr,
	input cpu_data1,
	input [3:0] cpu_endp,
	input [1:0] cpu_kind,
	input [9:0] cpu_len,
	input [22:0] cpu_split,
	input cpu_start,
	input [6:0] iso_addr,
	input [3:0] iso_endp,
	input [9:0] iso_len,
	input iso_req,
	input [22:0] iso_split,
	input rst,
	input x_busy,
	input x_done,
	input x_rx_we,
	output bulk_done,
	output bulk_go,
	output bulk_rx_we,
	output cpu_done,
	output cpu_rx_we,
	output iso_done,
	output iso_go,
	output [6:0] x_addr,
	output x_data1,
	output [3:0] x_endp,
	output x_from_iso,
	output [1:0] x_kind,
	output [9:0] x_len,
	output [22:0] x_split,
	output x_start
);

wire ehls_4b1f08d1703876c4_ulpi_clk;
wire ehls_4b1f08d1703876c4_ulpi_rst;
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
wire [63:0] levelwiring13;
wire [63:0] levelwiring14;
reg [49:0] levelwiring_state = 50'd0;
wire [55:0] levelwiring_value;
wire [63:0] levelwiring15;
wire [63:0] levelwiring16;
wire [63:0] levelwiring17;
wire [63:0] levelwiring18;
wire [63:0] levelwiring19;
wire [63:0] levelwiring20;
wire [63:0] levelwiring21;
wire [63:0] levelwiring22;
wire [108:0] slice_proxy0;
wire [47:0] slice_proxy1;
wire [44:0] slice_proxy2;
wire [11:0] slice_proxy3;
wire [2:0] slice_proxy4;
wire [108:0] slice_proxy5;
wire [47:0] slice_proxy6;
wire [44:0] slice_proxy7;
wire [11:0] slice_proxy8;
wire [2:0] slice_proxy9;
wire [108:0] slice_proxy10;
wire [47:0] slice_proxy11;
wire [44:0] slice_proxy12;
wire [11:0] slice_proxy13;
wire [2:0] slice_proxy14;
wire [108:0] slice_proxy15;
wire [47:0] slice_proxy16;
wire [44:0] slice_proxy17;
wire [11:0] slice_proxy18;
wire [2:0] slice_proxy19;
wire [108:0] slice_proxy20;
wire [47:0] slice_proxy21;
wire [44:0] slice_proxy22;
wire [11:0] slice_proxy23;
wire [2:0] slice_proxy24;
wire [108:0] slice_proxy25;
wire [47:0] slice_proxy26;
wire [44:0] slice_proxy27;
wire [11:0] slice_proxy28;
wire [2:0] slice_proxy29;
wire [108:0] slice_proxy30;
wire [47:0] slice_proxy31;
wire [44:0] slice_proxy32;
wire [11:0] slice_proxy33;
wire [2:0] slice_proxy34;
wire [108:0] slice_proxy35;
wire [47:0] slice_proxy36;
wire [44:0] slice_proxy37;
wire [11:0] slice_proxy38;
wire [2:0] slice_proxy39;
wire [108:0] slice_proxy40;
wire [47:0] slice_proxy41;
wire [44:0] slice_proxy42;
wire [11:0] slice_proxy43;
wire [2:0] slice_proxy44;
wire [108:0] slice_proxy45;
wire [47:0] slice_proxy46;
wire [44:0] slice_proxy47;
wire [11:0] slice_proxy48;
wire [2:0] slice_proxy49;
wire [108:0] slice_proxy50;
wire [47:0] slice_proxy51;
wire [44:0] slice_proxy52;
wire [11:0] slice_proxy53;
wire [2:0] slice_proxy54;
wire [108:0] slice_proxy55;
wire [47:0] slice_proxy56;
wire [44:0] slice_proxy57;
wire [11:0] slice_proxy58;
wire [2:0] slice_proxy59;
wire [108:0] slice_proxy60;
wire [47:0] slice_proxy61;
wire [44:0] slice_proxy62;
wire [11:0] slice_proxy63;
wire [2:0] slice_proxy64;
wire [108:0] slice_proxy65;
wire [47:0] slice_proxy66;
wire [44:0] slice_proxy67;
wire [11:0] slice_proxy68;
wire [2:0] slice_proxy69;
wire [108:0] slice_proxy70;
wire [47:0] slice_proxy71;
wire [44:0] slice_proxy72;
wire [11:0] slice_proxy73;
wire [2:0] slice_proxy74;
wire [108:0] slice_proxy75;
wire [47:0] slice_proxy76;
wire [44:0] slice_proxy77;
wire [11:0] slice_proxy78;
wire [2:0] slice_proxy79;
wire [108:0] slice_proxy80;
wire [47:0] slice_proxy81;
wire [44:0] slice_proxy82;
wire [11:0] slice_proxy83;
wire [2:0] slice_proxy84;
wire [108:0] slice_proxy85;
wire [47:0] slice_proxy86;
wire [44:0] slice_proxy87;
wire [11:0] slice_proxy88;
wire [2:0] slice_proxy89;
wire [108:0] slice_proxy90;
wire [47:0] slice_proxy91;
wire [44:0] slice_proxy92;
wire [11:0] slice_proxy93;
wire [2:0] slice_proxy94;

// synthesis translate_off
reg dummy_s;
initial dummy_s <= 1'd0;
// synthesis translate_on

assign ehls_4b1f08d1703876c4_ulpi_clk = clk;
assign ehls_4b1f08d1703876c4_ulpi_rst = rst;
assign levelwiring_value = {levelwiring14[0], levelwiring13[0], levelwiring12[0], levelwiring11[0], levelwiring10[0], levelwiring9[0], levelwiring8[0], levelwiring7[0], levelwiring6[22:0], levelwiring5[9:0], levelwiring4[0], levelwiring3[3:0], levelwiring2[6:0], levelwiring1[1:0], levelwiring0[0]};
assign x_start = levelwiring_value[0];
assign x_kind = levelwiring_value[2:1];
assign x_addr = levelwiring_value[9:3];
assign x_endp = levelwiring_value[13:10];
assign x_data1 = levelwiring_value[14];
assign x_len = levelwiring_value[24:15];
assign x_split = levelwiring_value[47:25];
assign bulk_go = levelwiring_value[48];
assign iso_go = levelwiring_value[49];
assign iso_done = levelwiring_value[50];
assign x_from_iso = levelwiring_value[51];
assign cpu_done = levelwiring_value[52];
assign bulk_done = levelwiring_value[53];
assign cpu_rx_we = levelwiring_value[54];
assign bulk_rx_we = levelwiring_value[55];
assign slice_proxy1 = {cpu_split[22:0], cpu_len[9:0], cpu_data1, cpu_endp[3:0], cpu_addr[6:0], cpu_kind[1:0], cpu_start};
assign slice_proxy2 = {iso_split[22:0], iso_len[9:0], iso_endp[3:0], iso_addr[6:0], iso_req};
assign slice_proxy3 = {bulk_endp[3:0], bulk_addr[6:0], bulk_req};
assign slice_proxy4 = {x_rx_we, x_done, x_busy};
assign slice_proxy0 = {slice_proxy4[2:0], slice_proxy3[11:0], slice_proxy2[44:0], slice_proxy1[47:0], rst};
assign slice_proxy6 = {cpu_split[22:0], cpu_len[9:0], cpu_data1, cpu_endp[3:0], cpu_addr[6:0], cpu_kind[1:0], cpu_start};
assign slice_proxy7 = {iso_split[22:0], iso_len[9:0], iso_endp[3:0], iso_addr[6:0], iso_req};
assign slice_proxy8 = {bulk_endp[3:0], bulk_addr[6:0], bulk_req};
assign slice_proxy9 = {x_rx_we, x_done, x_busy};
assign slice_proxy5 = {slice_proxy9[2:0], slice_proxy8[11:0], slice_proxy7[44:0], slice_proxy6[47:0], rst};
assign slice_proxy11 = {cpu_split[22:0], cpu_len[9:0], cpu_data1, cpu_endp[3:0], cpu_addr[6:0], cpu_kind[1:0], cpu_start};
assign slice_proxy12 = {iso_split[22:0], iso_len[9:0], iso_endp[3:0], iso_addr[6:0], iso_req};
assign slice_proxy13 = {bulk_endp[3:0], bulk_addr[6:0], bulk_req};
assign slice_proxy14 = {x_rx_we, x_done, x_busy};
assign slice_proxy10 = {slice_proxy14[2:0], slice_proxy13[11:0], slice_proxy12[44:0], slice_proxy11[47:0], rst};
assign slice_proxy16 = {cpu_split[22:0], cpu_len[9:0], cpu_data1, cpu_endp[3:0], cpu_addr[6:0], cpu_kind[1:0], cpu_start};
assign slice_proxy17 = {iso_split[22:0], iso_len[9:0], iso_endp[3:0], iso_addr[6:0], iso_req};
assign slice_proxy18 = {bulk_endp[3:0], bulk_addr[6:0], bulk_req};
assign slice_proxy19 = {x_rx_we, x_done, x_busy};
assign slice_proxy15 = {slice_proxy19[2:0], slice_proxy18[11:0], slice_proxy17[44:0], slice_proxy16[47:0], rst};
assign slice_proxy21 = {cpu_split[22:0], cpu_len[9:0], cpu_data1, cpu_endp[3:0], cpu_addr[6:0], cpu_kind[1:0], cpu_start};
assign slice_proxy22 = {iso_split[22:0], iso_len[9:0], iso_endp[3:0], iso_addr[6:0], iso_req};
assign slice_proxy23 = {bulk_endp[3:0], bulk_addr[6:0], bulk_req};
assign slice_proxy24 = {x_rx_we, x_done, x_busy};
assign slice_proxy20 = {slice_proxy24[2:0], slice_proxy23[11:0], slice_proxy22[44:0], slice_proxy21[47:0], rst};
assign slice_proxy26 = {cpu_split[22:0], cpu_len[9:0], cpu_data1, cpu_endp[3:0], cpu_addr[6:0], cpu_kind[1:0], cpu_start};
assign slice_proxy27 = {iso_split[22:0], iso_len[9:0], iso_endp[3:0], iso_addr[6:0], iso_req};
assign slice_proxy28 = {bulk_endp[3:0], bulk_addr[6:0], bulk_req};
assign slice_proxy29 = {x_rx_we, x_done, x_busy};
assign slice_proxy25 = {slice_proxy29[2:0], slice_proxy28[11:0], slice_proxy27[44:0], slice_proxy26[47:0], rst};
assign slice_proxy31 = {cpu_split[22:0], cpu_len[9:0], cpu_data1, cpu_endp[3:0], cpu_addr[6:0], cpu_kind[1:0], cpu_start};
assign slice_proxy32 = {iso_split[22:0], iso_len[9:0], iso_endp[3:0], iso_addr[6:0], iso_req};
assign slice_proxy33 = {bulk_endp[3:0], bulk_addr[6:0], bulk_req};
assign slice_proxy34 = {x_rx_we, x_done, x_busy};
assign slice_proxy30 = {slice_proxy34[2:0], slice_proxy33[11:0], slice_proxy32[44:0], slice_proxy31[47:0], rst};
assign slice_proxy36 = {cpu_split[22:0], cpu_len[9:0], cpu_data1, cpu_endp[3:0], cpu_addr[6:0], cpu_kind[1:0], cpu_start};
assign slice_proxy37 = {iso_split[22:0], iso_len[9:0], iso_endp[3:0], iso_addr[6:0], iso_req};
assign slice_proxy38 = {bulk_endp[3:0], bulk_addr[6:0], bulk_req};
assign slice_proxy39 = {x_rx_we, x_done, x_busy};
assign slice_proxy35 = {slice_proxy39[2:0], slice_proxy38[11:0], slice_proxy37[44:0], slice_proxy36[47:0], rst};
assign slice_proxy41 = {cpu_split[22:0], cpu_len[9:0], cpu_data1, cpu_endp[3:0], cpu_addr[6:0], cpu_kind[1:0], cpu_start};
assign slice_proxy42 = {iso_split[22:0], iso_len[9:0], iso_endp[3:0], iso_addr[6:0], iso_req};
assign slice_proxy43 = {bulk_endp[3:0], bulk_addr[6:0], bulk_req};
assign slice_proxy44 = {x_rx_we, x_done, x_busy};
assign slice_proxy40 = {slice_proxy44[2:0], slice_proxy43[11:0], slice_proxy42[44:0], slice_proxy41[47:0], rst};
assign slice_proxy46 = {cpu_split[22:0], cpu_len[9:0], cpu_data1, cpu_endp[3:0], cpu_addr[6:0], cpu_kind[1:0], cpu_start};
assign slice_proxy47 = {iso_split[22:0], iso_len[9:0], iso_endp[3:0], iso_addr[6:0], iso_req};
assign slice_proxy48 = {bulk_endp[3:0], bulk_addr[6:0], bulk_req};
assign slice_proxy49 = {x_rx_we, x_done, x_busy};
assign slice_proxy45 = {slice_proxy49[2:0], slice_proxy48[11:0], slice_proxy47[44:0], slice_proxy46[47:0], rst};
assign slice_proxy51 = {cpu_split[22:0], cpu_len[9:0], cpu_data1, cpu_endp[3:0], cpu_addr[6:0], cpu_kind[1:0], cpu_start};
assign slice_proxy52 = {iso_split[22:0], iso_len[9:0], iso_endp[3:0], iso_addr[6:0], iso_req};
assign slice_proxy53 = {bulk_endp[3:0], bulk_addr[6:0], bulk_req};
assign slice_proxy54 = {x_rx_we, x_done, x_busy};
assign slice_proxy50 = {slice_proxy54[2:0], slice_proxy53[11:0], slice_proxy52[44:0], slice_proxy51[47:0], rst};
assign slice_proxy56 = {cpu_split[22:0], cpu_len[9:0], cpu_data1, cpu_endp[3:0], cpu_addr[6:0], cpu_kind[1:0], cpu_start};
assign slice_proxy57 = {iso_split[22:0], iso_len[9:0], iso_endp[3:0], iso_addr[6:0], iso_req};
assign slice_proxy58 = {bulk_endp[3:0], bulk_addr[6:0], bulk_req};
assign slice_proxy59 = {x_rx_we, x_done, x_busy};
assign slice_proxy55 = {slice_proxy59[2:0], slice_proxy58[11:0], slice_proxy57[44:0], slice_proxy56[47:0], rst};
assign slice_proxy61 = {cpu_split[22:0], cpu_len[9:0], cpu_data1, cpu_endp[3:0], cpu_addr[6:0], cpu_kind[1:0], cpu_start};
assign slice_proxy62 = {iso_split[22:0], iso_len[9:0], iso_endp[3:0], iso_addr[6:0], iso_req};
assign slice_proxy63 = {bulk_endp[3:0], bulk_addr[6:0], bulk_req};
assign slice_proxy64 = {x_rx_we, x_done, x_busy};
assign slice_proxy60 = {slice_proxy64[2:0], slice_proxy63[11:0], slice_proxy62[44:0], slice_proxy61[47:0], rst};
assign slice_proxy66 = {cpu_split[22:0], cpu_len[9:0], cpu_data1, cpu_endp[3:0], cpu_addr[6:0], cpu_kind[1:0], cpu_start};
assign slice_proxy67 = {iso_split[22:0], iso_len[9:0], iso_endp[3:0], iso_addr[6:0], iso_req};
assign slice_proxy68 = {bulk_endp[3:0], bulk_addr[6:0], bulk_req};
assign slice_proxy69 = {x_rx_we, x_done, x_busy};
assign slice_proxy65 = {slice_proxy69[2:0], slice_proxy68[11:0], slice_proxy67[44:0], slice_proxy66[47:0], rst};
assign slice_proxy71 = {cpu_split[22:0], cpu_len[9:0], cpu_data1, cpu_endp[3:0], cpu_addr[6:0], cpu_kind[1:0], cpu_start};
assign slice_proxy72 = {iso_split[22:0], iso_len[9:0], iso_endp[3:0], iso_addr[6:0], iso_req};
assign slice_proxy73 = {bulk_endp[3:0], bulk_addr[6:0], bulk_req};
assign slice_proxy74 = {x_rx_we, x_done, x_busy};
assign slice_proxy70 = {slice_proxy74[2:0], slice_proxy73[11:0], slice_proxy72[44:0], slice_proxy71[47:0], rst};
assign slice_proxy76 = {cpu_split[22:0], cpu_len[9:0], cpu_data1, cpu_endp[3:0], cpu_addr[6:0], cpu_kind[1:0], cpu_start};
assign slice_proxy77 = {iso_split[22:0], iso_len[9:0], iso_endp[3:0], iso_addr[6:0], iso_req};
assign slice_proxy78 = {bulk_endp[3:0], bulk_addr[6:0], bulk_req};
assign slice_proxy79 = {x_rx_we, x_done, x_busy};
assign slice_proxy75 = {slice_proxy79[2:0], slice_proxy78[11:0], slice_proxy77[44:0], slice_proxy76[47:0], rst};
assign slice_proxy81 = {cpu_split[22:0], cpu_len[9:0], cpu_data1, cpu_endp[3:0], cpu_addr[6:0], cpu_kind[1:0], cpu_start};
assign slice_proxy82 = {iso_split[22:0], iso_len[9:0], iso_endp[3:0], iso_addr[6:0], iso_req};
assign slice_proxy83 = {bulk_endp[3:0], bulk_addr[6:0], bulk_req};
assign slice_proxy84 = {x_rx_we, x_done, x_busy};
assign slice_proxy80 = {slice_proxy84[2:0], slice_proxy83[11:0], slice_proxy82[44:0], slice_proxy81[47:0], rst};
assign slice_proxy86 = {cpu_split[22:0], cpu_len[9:0], cpu_data1, cpu_endp[3:0], cpu_addr[6:0], cpu_kind[1:0], cpu_start};
assign slice_proxy87 = {iso_split[22:0], iso_len[9:0], iso_endp[3:0], iso_addr[6:0], iso_req};
assign slice_proxy88 = {bulk_endp[3:0], bulk_addr[6:0], bulk_req};
assign slice_proxy89 = {x_rx_we, x_done, x_busy};
assign slice_proxy85 = {slice_proxy89[2:0], slice_proxy88[11:0], slice_proxy87[44:0], slice_proxy86[47:0], rst};
assign slice_proxy91 = {cpu_split[22:0], cpu_len[9:0], cpu_data1, cpu_endp[3:0], cpu_addr[6:0], cpu_kind[1:0], cpu_start};
assign slice_proxy92 = {iso_split[22:0], iso_len[9:0], iso_endp[3:0], iso_addr[6:0], iso_req};
assign slice_proxy93 = {bulk_endp[3:0], bulk_addr[6:0], bulk_req};
assign slice_proxy94 = {x_rx_we, x_done, x_busy};
assign slice_proxy90 = {slice_proxy94[2:0], slice_proxy93[11:0], slice_proxy92[44:0], slice_proxy91[47:0], rst};

always @(posedge ehls_4b1f08d1703876c4_ulpi_clk) begin
	levelwiring_state <= {levelwiring22[22:0], levelwiring21[9:0], levelwiring20[0], levelwiring19[3:0], levelwiring18[6:0], levelwiring17[1:0], levelwiring16[0], levelwiring15[1:0]};
	if (ehls_4b1f08d1703876c4_ulpi_rst) begin
	end
end

ehls_usb_host_xact_arb_compare_usb_xact_arb__wire_25 ehls_usb_host_xact_arb_compare_usb_xact_arb__wire_25(
	.arg0({63'd0, slice_proxy0[0]}),
	.arg1({63'd0, slice_proxy5[1]}),
	.arg10({60'd0, slice_proxy10[60:57]}),
	.arg11({54'd0, slice_proxy15[70:61]}),
	.arg12({41'd0, slice_proxy20[93:71]}),
	.arg13({63'd0, slice_proxy25[94]}),
	.arg14({57'd0, slice_proxy30[101:95]}),
	.arg15({60'd0, slice_proxy35[105:102]}),
	.arg16({63'd0, slice_proxy40[106]}),
	.arg17({63'd0, slice_proxy45[107]}),
	.arg18({63'd0, slice_proxy50[108]}),
	.arg19({62'd0, levelwiring_state[1:0]}),
	.arg2({62'd0, slice_proxy55[3:2]}),
	.arg20({63'd0, levelwiring_state[2]}),
	.arg21({62'd0, levelwiring_state[4:3]}),
	.arg22({57'd0, levelwiring_state[11:5]}),
	.arg23({60'd0, levelwiring_state[15:12]}),
	.arg24({63'd0, levelwiring_state[16]}),
	.arg25({54'd0, levelwiring_state[26:17]}),
	.arg26({41'd0, levelwiring_state[49:27]}),
	.arg3({57'd0, slice_proxy60[10:4]}),
	.arg4({60'd0, slice_proxy65[14:11]}),
	.arg5({63'd0, slice_proxy70[15]}),
	.arg6({54'd0, slice_proxy75[25:16]}),
	.arg7({41'd0, slice_proxy80[48:26]}),
	.arg8({63'd0, slice_proxy85[49]}),
	.arg9({57'd0, slice_proxy90[56:50]}),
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
module ehls_usb_host_xact_arb_compare_usb_xact_arb__wire_25(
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
                value22
);

  wire _GEN = arg19[1:0] == 2'h0 & ~(arg16[0]);
  wire _GEN_0 = _GEN & arg8[0];
  wire _GEN_1 = _GEN & ~(arg8[0]);
  wire _GEN_2 = _GEN_1 & arg20[0];
  wire _GEN_3 = _GEN_1 & ~(arg20[0]) & ~(arg1[0]) & arg13[0];
  wire _GEN_4 = &(arg19[1:0]);
  wire _GEN_5 = arg19[1:0] == 2'h1;
  wire _GEN_6 = arg19[1:0] == 2'h2;
  wire _GEN_7 = arg0[0] | ~(arg1[0]);
  assign value0 = {63'h0, _GEN_0 | _GEN_2 | _GEN_3};
  assign value1 = {62'h0, _GEN_0 ? 2'h1 : _GEN_2 ? arg21[1:0] : 2'h2};
  assign value2 = {57'h0, _GEN_0 ? arg9[6:0] : _GEN_2 ? arg22[6:0] : arg14[6:0]};
  assign value3 = {60'h0, _GEN_0 ? arg10[3:0] : _GEN_2 ? arg23[3:0] : arg15[3:0]};
  assign value4 = {63'h0, ~_GEN_0 & _GEN_2 & arg24[0]};
  assign value5 = {54'h0, _GEN_0 ? arg11[9:0] : _GEN_2 ? arg25[9:0] : 10'h0};
  assign value6 = {41'h0, _GEN_0 ? arg12[22:0] : _GEN_2 ? arg26[22:0] : 23'h0};
  assign value7 = {63'h0, _GEN_3};
  assign value8 = {63'h0, _GEN_0};
  assign value9 = {63'h0, arg17[0] & _GEN_4};
  assign value10 = {63'h0, _GEN_4};
  assign value11 = {63'h0, arg17[0] & _GEN_5};
  assign value12 = {63'h0, arg17[0] & _GEN_6};
  assign value13 = {63'h0, arg18[0] & _GEN_5};
  assign value14 = {63'h0, arg18[0] & _GEN_6};
  assign value15 =
    {62'h0,
     arg0[0] | arg17[0]
       ? 2'h0
       : _GEN_0 ? 2'h3 : _GEN_2 ? 2'h1 : _GEN_3 ? 2'h2 : arg19[1:0]};
  assign value16 = {63'h0, ~(arg0[0]) & (_GEN_0 | ~_GEN_2) & (arg1[0] | arg20[0])};
  assign value17 = {62'h0, _GEN_7 ? arg21[1:0] : arg2[1:0]};
  assign value18 = {57'h0, _GEN_7 ? arg22[6:0] : arg3[6:0]};
  assign value19 = {60'h0, _GEN_7 ? arg23[3:0] : arg4[3:0]};
  assign value20 = {63'h0, _GEN_7 ? arg24[0] : arg5[0]};
  assign value21 = {54'h0, _GEN_7 ? arg25[9:0] : arg6[9:0]};
  assign value22 = {41'h0, _GEN_7 ? arg26[22:0] : arg7[22:0]};
endmodule

