// ulpi_link_ehls: EHLS.USBHost.ULPILink.Compare.ulpi_link as one module, written by mix ehls.verilog (elixir-hls); do not edit.
/* Machine-generated using Migen */
module ulpi_link_ehls(
	input clk,
	input [7:0] data_i,
	input dir_i,
	input nxt_i,
	input [5:0] reg_addr,
	input reg_req,
	input [7:0] reg_wdata,
	input reg_we,
	input rst,
	input [7:0] tx_data,
	input tx_last,
	input tx_valid,
	output [7:0] data_o,
	output data_oe,
	output [15:0] dbg,
	output reg_done,
	output [7:0] reg_rdata,
	output rx_active,
	output [7:0] rx_data,
	output rx_end,
	output rx_err,
	output rx_valid,
	output [7:0] rxcmd,
	output stp_o,
	output tx_abort,
	output tx_ack,
	output tx_done
);

wire ehls_d1229dbad0c2ba86_ulpi_clk;
wire ehls_d1229dbad0c2ba86_ulpi_rst;
reg levelwiring_value0 = 1'd1;
reg [7:0] levelwiring_value1 = 8'd0;
reg levelwiring_value2 = 1'd0;
reg levelwiring_value3 = 1'd1;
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
reg [83:0] levelwiring_state = 84'd0;
wire [57:0] levelwiring_value4;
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
wire [63:0] levelwiring36;
wire [63:0] levelwiring37;
wire [63:0] levelwiring38;
wire [63:0] levelwiring39;
wire [47:0] slice_proxy0;
wire [9:0] slice_proxy1;
wire [10:0] slice_proxy2;
wire [15:0] slice_proxy3;
wire [9:0] slice_proxy4;
wire [47:0] slice_proxy5;
wire [9:0] slice_proxy6;
wire [10:0] slice_proxy7;
wire [15:0] slice_proxy8;
wire [9:0] slice_proxy9;
wire [47:0] slice_proxy10;
wire [9:0] slice_proxy11;
wire [10:0] slice_proxy12;
wire [15:0] slice_proxy13;
wire [9:0] slice_proxy14;
wire [47:0] slice_proxy15;
wire [9:0] slice_proxy16;
wire [10:0] slice_proxy17;
wire [15:0] slice_proxy18;
wire [9:0] slice_proxy19;
wire [47:0] slice_proxy20;
wire [9:0] slice_proxy21;
wire [10:0] slice_proxy22;
wire [15:0] slice_proxy23;
wire [9:0] slice_proxy24;
wire [47:0] slice_proxy25;
wire [9:0] slice_proxy26;
wire [10:0] slice_proxy27;
wire [15:0] slice_proxy28;
wire [9:0] slice_proxy29;
wire [47:0] slice_proxy30;
wire [9:0] slice_proxy31;
wire [10:0] slice_proxy32;
wire [15:0] slice_proxy33;
wire [9:0] slice_proxy34;
wire [47:0] slice_proxy35;
wire [9:0] slice_proxy36;
wire [10:0] slice_proxy37;
wire [15:0] slice_proxy38;
wire [9:0] slice_proxy39;
wire [47:0] slice_proxy40;
wire [9:0] slice_proxy41;
wire [10:0] slice_proxy42;
wire [15:0] slice_proxy43;
wire [9:0] slice_proxy44;
wire [47:0] slice_proxy45;
wire [9:0] slice_proxy46;
wire [10:0] slice_proxy47;
wire [15:0] slice_proxy48;
wire [9:0] slice_proxy49;
wire [47:0] slice_proxy50;
wire [9:0] slice_proxy51;
wire [10:0] slice_proxy52;
wire [15:0] slice_proxy53;
wire [9:0] slice_proxy54;
wire [47:0] slice_proxy55;
wire [9:0] slice_proxy56;
wire [10:0] slice_proxy57;
wire [15:0] slice_proxy58;
wire [9:0] slice_proxy59;
wire [47:0] slice_proxy60;
wire [9:0] slice_proxy61;
wire [10:0] slice_proxy62;
wire [15:0] slice_proxy63;
wire [9:0] slice_proxy64;
wire [47:0] slice_proxy65;
wire [9:0] slice_proxy66;
wire [10:0] slice_proxy67;
wire [15:0] slice_proxy68;
wire [9:0] slice_proxy69;
wire [47:0] slice_proxy70;
wire [9:0] slice_proxy71;
wire [10:0] slice_proxy72;
wire [15:0] slice_proxy73;
wire [9:0] slice_proxy74;

// synthesis translate_off
reg dummy_s;
initial dummy_s <= 1'd0;
// synthesis translate_on

assign ehls_d1229dbad0c2ba86_ulpi_clk = clk;
assign ehls_d1229dbad0c2ba86_ulpi_rst = rst;
assign levelwiring_value4 = {levelwiring14[15:0], levelwiring13[0], levelwiring12[0], levelwiring11[0], levelwiring10[7:0], levelwiring9[0], levelwiring8[7:0], levelwiring7[0], levelwiring6[0], levelwiring5[0], levelwiring4[7:0], levelwiring3[0], levelwiring2[0], levelwiring1[0], levelwiring0[7:0]};
assign data_o = levelwiring_value4[7:0];
assign data_oe = levelwiring_value4[8];
assign stp_o = levelwiring_value4[9];
assign reg_done = levelwiring_value4[10];
assign reg_rdata = levelwiring_value4[18:11];
assign tx_ack = levelwiring_value4[19];
assign tx_done = levelwiring_value4[20];
assign tx_abort = levelwiring_value4[21];
assign rxcmd = levelwiring_value4[29:22];
assign rx_active = levelwiring_value4[30];
assign rx_data = levelwiring_value4[38:31];
assign rx_valid = levelwiring_value4[39];
assign rx_end = levelwiring_value4[40];
assign rx_err = levelwiring_value4[41];
assign dbg = levelwiring_value4[57:42];
assign slice_proxy1 = {data_i[7:0], nxt_i, dir_i};
assign slice_proxy2 = {levelwiring_value3, levelwiring_value2, levelwiring_value0, levelwiring_value1[7:0]};
assign slice_proxy3 = {reg_wdata[7:0], reg_addr[5:0], reg_we, reg_req};
assign slice_proxy4 = {tx_last, tx_data[7:0], tx_valid};
assign slice_proxy0 = {rst, slice_proxy4[9:0], slice_proxy3[15:0], slice_proxy2[10:0], slice_proxy1[9:0]};
assign slice_proxy6 = {data_i[7:0], nxt_i, dir_i};
assign slice_proxy7 = {levelwiring_value3, levelwiring_value2, levelwiring_value0, levelwiring_value1[7:0]};
assign slice_proxy8 = {reg_wdata[7:0], reg_addr[5:0], reg_we, reg_req};
assign slice_proxy9 = {tx_last, tx_data[7:0], tx_valid};
assign slice_proxy5 = {rst, slice_proxy9[9:0], slice_proxy8[15:0], slice_proxy7[10:0], slice_proxy6[9:0]};
assign slice_proxy11 = {data_i[7:0], nxt_i, dir_i};
assign slice_proxy12 = {levelwiring_value3, levelwiring_value2, levelwiring_value0, levelwiring_value1[7:0]};
assign slice_proxy13 = {reg_wdata[7:0], reg_addr[5:0], reg_we, reg_req};
assign slice_proxy14 = {tx_last, tx_data[7:0], tx_valid};
assign slice_proxy10 = {rst, slice_proxy14[9:0], slice_proxy13[15:0], slice_proxy12[10:0], slice_proxy11[9:0]};
assign slice_proxy16 = {data_i[7:0], nxt_i, dir_i};
assign slice_proxy17 = {levelwiring_value3, levelwiring_value2, levelwiring_value0, levelwiring_value1[7:0]};
assign slice_proxy18 = {reg_wdata[7:0], reg_addr[5:0], reg_we, reg_req};
assign slice_proxy19 = {tx_last, tx_data[7:0], tx_valid};
assign slice_proxy15 = {rst, slice_proxy19[9:0], slice_proxy18[15:0], slice_proxy17[10:0], slice_proxy16[9:0]};
assign slice_proxy21 = {data_i[7:0], nxt_i, dir_i};
assign slice_proxy22 = {levelwiring_value3, levelwiring_value2, levelwiring_value0, levelwiring_value1[7:0]};
assign slice_proxy23 = {reg_wdata[7:0], reg_addr[5:0], reg_we, reg_req};
assign slice_proxy24 = {tx_last, tx_data[7:0], tx_valid};
assign slice_proxy20 = {rst, slice_proxy24[9:0], slice_proxy23[15:0], slice_proxy22[10:0], slice_proxy21[9:0]};
assign slice_proxy26 = {data_i[7:0], nxt_i, dir_i};
assign slice_proxy27 = {levelwiring_value3, levelwiring_value2, levelwiring_value0, levelwiring_value1[7:0]};
assign slice_proxy28 = {reg_wdata[7:0], reg_addr[5:0], reg_we, reg_req};
assign slice_proxy29 = {tx_last, tx_data[7:0], tx_valid};
assign slice_proxy25 = {rst, slice_proxy29[9:0], slice_proxy28[15:0], slice_proxy27[10:0], slice_proxy26[9:0]};
assign slice_proxy31 = {data_i[7:0], nxt_i, dir_i};
assign slice_proxy32 = {levelwiring_value3, levelwiring_value2, levelwiring_value0, levelwiring_value1[7:0]};
assign slice_proxy33 = {reg_wdata[7:0], reg_addr[5:0], reg_we, reg_req};
assign slice_proxy34 = {tx_last, tx_data[7:0], tx_valid};
assign slice_proxy30 = {rst, slice_proxy34[9:0], slice_proxy33[15:0], slice_proxy32[10:0], slice_proxy31[9:0]};
assign slice_proxy36 = {data_i[7:0], nxt_i, dir_i};
assign slice_proxy37 = {levelwiring_value3, levelwiring_value2, levelwiring_value0, levelwiring_value1[7:0]};
assign slice_proxy38 = {reg_wdata[7:0], reg_addr[5:0], reg_we, reg_req};
assign slice_proxy39 = {tx_last, tx_data[7:0], tx_valid};
assign slice_proxy35 = {rst, slice_proxy39[9:0], slice_proxy38[15:0], slice_proxy37[10:0], slice_proxy36[9:0]};
assign slice_proxy41 = {data_i[7:0], nxt_i, dir_i};
assign slice_proxy42 = {levelwiring_value3, levelwiring_value2, levelwiring_value0, levelwiring_value1[7:0]};
assign slice_proxy43 = {reg_wdata[7:0], reg_addr[5:0], reg_we, reg_req};
assign slice_proxy44 = {tx_last, tx_data[7:0], tx_valid};
assign slice_proxy40 = {rst, slice_proxy44[9:0], slice_proxy43[15:0], slice_proxy42[10:0], slice_proxy41[9:0]};
assign slice_proxy46 = {data_i[7:0], nxt_i, dir_i};
assign slice_proxy47 = {levelwiring_value3, levelwiring_value2, levelwiring_value0, levelwiring_value1[7:0]};
assign slice_proxy48 = {reg_wdata[7:0], reg_addr[5:0], reg_we, reg_req};
assign slice_proxy49 = {tx_last, tx_data[7:0], tx_valid};
assign slice_proxy45 = {rst, slice_proxy49[9:0], slice_proxy48[15:0], slice_proxy47[10:0], slice_proxy46[9:0]};
assign slice_proxy51 = {data_i[7:0], nxt_i, dir_i};
assign slice_proxy52 = {levelwiring_value3, levelwiring_value2, levelwiring_value0, levelwiring_value1[7:0]};
assign slice_proxy53 = {reg_wdata[7:0], reg_addr[5:0], reg_we, reg_req};
assign slice_proxy54 = {tx_last, tx_data[7:0], tx_valid};
assign slice_proxy50 = {rst, slice_proxy54[9:0], slice_proxy53[15:0], slice_proxy52[10:0], slice_proxy51[9:0]};
assign slice_proxy56 = {data_i[7:0], nxt_i, dir_i};
assign slice_proxy57 = {levelwiring_value3, levelwiring_value2, levelwiring_value0, levelwiring_value1[7:0]};
assign slice_proxy58 = {reg_wdata[7:0], reg_addr[5:0], reg_we, reg_req};
assign slice_proxy59 = {tx_last, tx_data[7:0], tx_valid};
assign slice_proxy55 = {rst, slice_proxy59[9:0], slice_proxy58[15:0], slice_proxy57[10:0], slice_proxy56[9:0]};
assign slice_proxy61 = {data_i[7:0], nxt_i, dir_i};
assign slice_proxy62 = {levelwiring_value3, levelwiring_value2, levelwiring_value0, levelwiring_value1[7:0]};
assign slice_proxy63 = {reg_wdata[7:0], reg_addr[5:0], reg_we, reg_req};
assign slice_proxy64 = {tx_last, tx_data[7:0], tx_valid};
assign slice_proxy60 = {rst, slice_proxy64[9:0], slice_proxy63[15:0], slice_proxy62[10:0], slice_proxy61[9:0]};
assign slice_proxy66 = {data_i[7:0], nxt_i, dir_i};
assign slice_proxy67 = {levelwiring_value3, levelwiring_value2, levelwiring_value0, levelwiring_value1[7:0]};
assign slice_proxy68 = {reg_wdata[7:0], reg_addr[5:0], reg_we, reg_req};
assign slice_proxy69 = {tx_last, tx_data[7:0], tx_valid};
assign slice_proxy65 = {rst, slice_proxy69[9:0], slice_proxy68[15:0], slice_proxy67[10:0], slice_proxy66[9:0]};
assign slice_proxy71 = {data_i[7:0], nxt_i, dir_i};
assign slice_proxy72 = {levelwiring_value3, levelwiring_value2, levelwiring_value0, levelwiring_value1[7:0]};
assign slice_proxy73 = {reg_wdata[7:0], reg_addr[5:0], reg_we, reg_req};
assign slice_proxy74 = {tx_last, tx_data[7:0], tx_valid};
assign slice_proxy70 = {rst, slice_proxy74[9:0], slice_proxy73[15:0], slice_proxy72[10:0], slice_proxy71[9:0]};

always @(posedge ehls_d1229dbad0c2ba86_ulpi_clk) begin
	levelwiring_value0 <= dir_i;
	levelwiring_value1 <= data_i;
	levelwiring_value2 <= nxt_i;
	levelwiring_value3 <= levelwiring_value0;
	levelwiring_state <= {levelwiring39[6:0], levelwiring38[0], levelwiring37[0], levelwiring36[0], levelwiring35[0], levelwiring34[7:0], levelwiring33[0], levelwiring32[7:0], levelwiring31[7:0], levelwiring30[7:0], levelwiring29[5:0], levelwiring28[0], levelwiring27[0], levelwiring26[0], levelwiring25[0], levelwiring24[0], levelwiring23[0], levelwiring22[0], levelwiring21[4:0], levelwiring20[0], levelwiring19[7:0], levelwiring18[0], levelwiring17[7:0], levelwiring16[0], levelwiring15[2:0]};
	if (ehls_d1229dbad0c2ba86_ulpi_rst) begin
		levelwiring_state <= 84'd0;
	end
end

ehls_usb_host_ulpi_link_compare_ulpi_link__wire_21 ehls_usb_host_ulpi_link_compare_ulpi_link__wire_21(
	.arg0({63'd0, slice_proxy0[0]}),
	.arg1({63'd0, slice_proxy5[1]}),
	.arg10({56'd0, slice_proxy10[36:29]}),
	.arg11({63'd0, slice_proxy15[37]}),
	.arg12({56'd0, slice_proxy20[45:38]}),
	.arg13({63'd0, slice_proxy25[46]}),
	.arg14({63'd0, slice_proxy30[47]}),
	.arg15({61'd0, levelwiring_state[2:0]}),
	.arg16({63'd0, levelwiring_state[3]}),
	.arg17({56'd0, levelwiring_state[11:4]}),
	.arg18({63'd0, levelwiring_state[12]}),
	.arg19({56'd0, levelwiring_state[20:13]}),
	.arg2({56'd0, slice_proxy35[9:2]}),
	.arg20({63'd0, levelwiring_state[21]}),
	.arg21({59'd0, levelwiring_state[26:22]}),
	.arg22({63'd0, levelwiring_state[27]}),
	.arg23({63'd0, levelwiring_state[28]}),
	.arg24({63'd0, levelwiring_state[29]}),
	.arg25({63'd0, levelwiring_state[30]}),
	.arg26({63'd0, levelwiring_state[31]}),
	.arg27({63'd0, levelwiring_state[32]}),
	.arg28({63'd0, levelwiring_state[33]}),
	.arg29({58'd0, levelwiring_state[39:34]}),
	.arg3({56'd0, slice_proxy40[17:10]}),
	.arg30({56'd0, levelwiring_state[47:40]}),
	.arg31({56'd0, levelwiring_state[55:48]}),
	.arg32({56'd0, levelwiring_state[63:56]}),
	.arg33({63'd0, levelwiring_state[64]}),
	.arg34({56'd0, levelwiring_state[72:65]}),
	.arg35({63'd0, levelwiring_state[73]}),
	.arg36({63'd0, levelwiring_state[74]}),
	.arg37({63'd0, levelwiring_state[75]}),
	.arg38({63'd0, levelwiring_state[76]}),
	.arg39({57'd0, levelwiring_state[83:77]}),
	.arg4({63'd0, slice_proxy45[18]}),
	.arg5({63'd0, slice_proxy50[19]}),
	.arg6({63'd0, slice_proxy55[20]}),
	.arg7({63'd0, slice_proxy60[21]}),
	.arg8({63'd0, slice_proxy65[22]}),
	.arg9({58'd0, slice_proxy70[28:23]}),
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
	.value36(levelwiring36),
	.value37(levelwiring37),
	.value38(levelwiring38),
	.value39(levelwiring39),
	.value4(levelwiring4),
	.value5(levelwiring5),
	.value6(levelwiring6),
	.value7(levelwiring7),
	.value8(levelwiring8),
	.value9(levelwiring9)
);

endmodule


// Generated by CIRCT firtool-1.160.0
module ehls_usb_host_ulpi_link_compare_ulpi_link__wire_21(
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
                value35,
                value36,
                value37,
                value38,
                value39
);

  wire        _GEN = ~(arg0[0]) & ~(arg4[0]);
  wire        _GEN_0 = arg15[2:0] == 3'h0;
  wire        _GEN_1 = _GEN & arg27[0];
  wire        _GEN_2 = _GEN & arg11[0];
  wire        _GEN_3 = _GEN_1 | ~_GEN_2;
  wire        _GEN_4 = arg15[2:0] == 3'h1;
  wire        _GEN_5 = arg1[0] & arg28[0];
  wire        _GEN_6 = arg0[0] | _GEN_5 | ~(arg1[0]);
  wire        _GEN_7 = arg15[2:0] == 3'h2;
  wire        _GEN_8 = arg0[0] | ~(arg1[0]);
  wire        _GEN_9 = ~(arg0[0]) & arg1[0];
  wire        _GEN_10 = arg15[2:0] == 3'h3;
  wire        _GEN_11 = ~(arg1[0]) & (&(arg19[7:0]));
  wire        _GEN_12 = arg1[0] & arg18[0];
  wire        _GEN_13 = _GEN_11 | _GEN_12;
  wire        _GEN_14 = arg15[2:0] == 3'h4;
  wire        _GEN_15 = arg15[2:0] == 3'h5;
  wire        _GEN_16 = ~(arg20[0]) & ~(arg0[0]) & ~(arg4[0]);
  wire        _GEN_17 = arg4[0] & ~(arg6[0]);
  wire        _GEN_18 = _GEN_17 & arg5[0];
  wire        _GEN_19 = arg20[0] & arg4[0] & arg6[0];
  reg  [4:0]  casez_tmp;
  wire [4:0]  _GEN_20 = arg21[4:0] + 5'h1;
  wire [4:0]  _GEN_21 = _GEN_15 & _GEN_16 ? _GEN_20 : arg21[4:0];
  always @(*) begin
    casez (arg15[2:0])
      3'b000:
        casez_tmp = arg21[4:0];
      3'b001:
        casez_tmp = _GEN_6 ? arg21[4:0] : 5'h0;
      3'b010:
        casez_tmp = _GEN_8 ? arg21[4:0] : 5'h0;
      3'b011:
        casez_tmp = arg0[0] | ~_GEN_13 ? arg21[4:0] : 5'h0;
      3'b100:
        casez_tmp = _GEN_20;
      3'b101:
        casez_tmp = _GEN_21;
      3'b110:
        casez_tmp = _GEN_21;
      default:
        casez_tmp = _GEN_21;
    endcase
  end // always @(*)
  wire        _GEN_22 =
    ~_GEN_0 & ~_GEN_4
    & (_GEN_7 ? _GEN_9 : ~_GEN_10 & ~_GEN_14 & _GEN_15 & ~_GEN_18 & ~_GEN_17 & _GEN_19);
  reg  [7:0]  casez_tmp_0;
  wire [7:0]  _GEN_23 =
    _GEN_4 | _GEN_7 | _GEN_10 | _GEN_14 | ~_GEN_15 | _GEN_18 | _GEN_17 | ~_GEN_19
      ? arg31[7:0]
      : arg3[7:0];
  always @(*) begin
    casez (arg15[2:0])
      3'b000:
        casez_tmp_0 = arg31[7:0];
      3'b001:
        casez_tmp_0 = arg31[7:0];
      3'b010:
        casez_tmp_0 = arg31[7:0];
      3'b011:
        casez_tmp_0 = arg31[7:0];
      3'b100:
        casez_tmp_0 = arg31[7:0];
      3'b101:
        casez_tmp_0 = _GEN_23;
      3'b110:
        casez_tmp_0 = _GEN_23;
      default:
        casez_tmp_0 = _GEN_23;
    endcase
  end // always @(*)
  wire        _GEN_24 = arg7[0] & ~(arg27[0]);
  wire        _GEN_25 = _GEN_22 | ~_GEN_24;
  wire        _GEN_26 = &(arg3[5:4]);
  wire        _GEN_27 = arg4[0] & arg6[0] & ~(_GEN_15 & arg20[0]);
  wire        _GEN_28 = _GEN_27 & arg5[0];
  wire        _GEN_29 = _GEN_27 & arg33[0] & ~(arg3[4]) & ~_GEN_26;
  wire        _GEN_30 = _GEN_27 & ~(arg33[0]) & arg3[4];
  wire        _GEN_31 = arg33[0] & ~(arg4[0]) & arg6[0];
  wire [63:0] _GEN_32 = {63'h0, arg33[0]};
  assign value0 = {56'h0, arg17[7:0]};
  assign value1 = {63'h0, arg16[0] & ~(arg0[0]) & ~(arg4[0])};
  assign value2 = {63'h0, arg23[0]};
  assign value3 = {63'h0, arg24[0]};
  assign value4 = {56'h0, arg31[7:0]};
  assign value5 =
    {63'h0,
     ~(arg14[0])
       & (_GEN_0 & _GEN & ~(arg27[0]) & arg11[0] | _GEN_10 & ~(arg0[0]) & arg1[0]
          & ~(arg18[0]))};
  assign value6 = {63'h0, arg25[0]};
  assign value7 = {63'h0, arg26[0]};
  assign value8 = {56'h0, arg32[7:0]};
  assign value9 = _GEN_32;
  assign value10 = {56'h0, arg34[7:0]};
  assign value11 = {63'h0, arg35[0]};
  assign value12 = {63'h0, arg36[0]};
  assign value13 = {63'h0, arg37[0]};
  assign value14 =
    {48'h0,
     {3'h0,
      {1'h0,
       {1'h0,
        {1'h0,
         {1'h0, {1'h0, {1'h0, arg39[6:0]} | {arg22[0], 7'h0}} | {arg33[0], 8'h0}}
           | {arg5[0], 9'h0}} | {arg4[0], 10'h0}} | {arg16[0], 11'h0}}
        | {arg27[0], 12'h0}} | {arg15[2:0], 13'h0}};
  assign value15 =
    {61'h0,
     _GEN_0
       ? {1'h0, _GEN_1 ? 2'h1 : {2{_GEN_2}}}
       : _GEN_4
           ? (arg0[0] ? 3'h0 : _GEN_5 ? 3'h2 : arg1[0] ? 3'h5 : arg15[2:0])
           : _GEN_7
               ? (arg0[0] ? 3'h0 : arg1[0] ? 3'h4 : arg15[2:0])
               : _GEN_10
                   ? (arg0[0] ? 3'h0 : _GEN_13 ? 3'h4 : arg15[2:0])
                   : (_GEN_14
                        ? arg21[4:0] == 5'h11
                        : ~_GEN_15 | _GEN_18 | ~_GEN_17
                          & (_GEN_19 | arg20[0] & ~(arg4[0]) & ~(arg0[0])) | _GEN_16
                          & arg21[4:0] == 5'hF)
                       ? 3'h0
                       : arg15[2:0]};
  assign value16 = {63'h0, _GEN_0 | arg16[0]};
  assign value17 =
    {56'h0,
     _GEN_0
       ? (_GEN_1
            ? {1'h1, ~(arg28[0]), 6'h0} | {2'h0, arg29[5:0]}
            : _GEN_2 ? arg12[7:0] : 8'h0)
       : _GEN_4
           ? (arg0[0] ? arg17[7:0] : _GEN_5 ? arg30[7:0] : arg1[0] ? 8'h0 : arg17[7:0])
           : _GEN_7
               ? (_GEN_8 ? arg17[7:0] : 8'h0)
               : ~_GEN_10 | arg0[0]
                   ? arg17[7:0]
                   : _GEN_13 ? 8'h0 : arg1[0] ? arg12[7:0] : arg17[7:0]};
  assign value18 =
    {63'h0,
     (_GEN_0
        ? _GEN_3
        : _GEN_4 | _GEN_7 | ~_GEN_10 | arg0[0] | _GEN_11 | _GEN_12 | ~(arg1[0]))
       ? arg18[0]
       : arg13[0]};
  assign value19 =
    {56'h0,
     _GEN_0
       ? (_GEN_3 ? arg19[7:0] : 8'h0)
       : _GEN_4 | _GEN_7 | ~_GEN_10 ? arg19[7:0] : arg1[0] ? 8'h0 : arg19[7:0] + 8'h1};
  assign value20 =
    {63'h0,
     _GEN_0
       ? arg20[0]
       : _GEN_4
           ? _GEN_6 & arg20[0]
           : ~_GEN_7 & ~_GEN_10 & ~_GEN_14 & _GEN_15 & ~_GEN_18 & _GEN_17 | arg20[0]};
  assign value21 = {59'h0, casez_tmp};
  assign value22 = {63'h0, ~_GEN_0 & ~_GEN_4 & _GEN_7 & ~(arg0[0]) & arg1[0] | arg22[0]};
  assign value23 =
    {63'h0, ~_GEN_0 & ~_GEN_4 & (_GEN_7 ? _GEN_9 : _GEN_10 & ~(arg0[0]) & _GEN_13)};
  assign value24 = {63'h0, _GEN_22};
  assign value25 =
    {63'h0, ~_GEN_0 & ~_GEN_4 & ~_GEN_7 & _GEN_10 & ~(arg0[0]) & ~_GEN_11 & _GEN_12};
  assign value26 = {63'h0, ~_GEN_0 & ~_GEN_4 & ~_GEN_7 & _GEN_10 & (arg0[0] | _GEN_11)};
  assign value27 = {63'h0, ~_GEN_22 & (_GEN_24 | arg27[0])};
  assign value28 = {63'h0, _GEN_25 ? arg28[0] : arg8[0]};
  assign value29 = {58'h0, _GEN_25 ? arg29[5:0] : arg9[5:0]};
  assign value30 = {56'h0, _GEN_25 ? arg30[7:0] : arg10[7:0]};
  assign value31 = {56'h0, casez_tmp_0};
  assign value32 =
    {56'h0, _GEN_18 | _GEN_28 | ~(_GEN_29 | _GEN_30 | _GEN_27) ? arg32[7:0] : arg3[7:0]};
  assign value33 =
    {63'h0,
     _GEN_18
       | (_GEN_28 ? arg33[0] : ~_GEN_29 & (_GEN_30 | (_GEN_27 | ~_GEN_31) & arg33[0]))};
  assign value34 = {56'h0, _GEN_18 | ~_GEN_28 ? arg34[7:0] : arg3[7:0]};
  assign value35 = {63'h0, ~_GEN_18 & _GEN_28};
  assign value36 =
    {63'h0, ~_GEN_18 & ~_GEN_28 & (_GEN_29 | ~_GEN_30 & ~_GEN_27 & _GEN_31)};
  assign value37 =
    {63'h0,
     ~_GEN_18
       & (_GEN_28 | _GEN_29 ? arg37[0] : ~_GEN_30 & (_GEN_27 & _GEN_26 | arg37[0]))};
  assign value38 = _GEN_32;
  assign value39 = {57'h0, arg33[0] & ~(arg38[0]) ? arg39[6:0] + 7'h1 : arg39[6:0]};
endmodule

