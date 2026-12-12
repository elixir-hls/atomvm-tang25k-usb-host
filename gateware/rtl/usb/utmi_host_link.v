// utmi_host_link.v: the USB host's link for a PHY with a UTMI (a PHY in the FPGA, no ULPI): the client
// ports of ulpi_link.v (register access, transmit packet port, RX CMD / receive) on the PHY's UTMI.
// The Python host at the tag python-reference (gateware/usbh.py, USBHost(..., link="utmi")) placed it in place
// of ulpi_link.
//
// Registers (the ones the host's driver uses, as the USB3300 has them, so the driver runs unchanged):
// 0x00-0x03 vendor / product ID 0424:0004 (RO), Function Control 0x04 (+1 set, +2 clear), Interface
// Control 0x07-0x09, OTG Control 0x0A-0x0C, USB Interrupt Status 0x13 (VbusValid, SessValid), Debug 0x15
// (LineState), Scratch 0x16-0x18. Function Control drives the UTMI XcvrSelect / TermSelect / OpMode and
// Reset (a PHY reset pulse); OTG Control drives DrvVbus and the D+ / D- pull-downs.
//
// RX CMD: {0, 0, RxActive / RxError (01 / 11), VbusState 11, LineState}, with rxcmd_valid whenever it
// changes. A LineState change alone is not reported in HS operation (OpMode 00, HS, TermSelect 0): the
// squelch closes ~200 ns after a packet and the host does not use it there.
//
// Transmit: the client's bytes go through a FIFO, so tx_ack does not depend on the PHY's TxReady (a
// long combinational path in the SoC otherwise). Byte 0 is the TXCMD: 0x40 | PID[3:0] becomes the PID
// byte {~PID, PID}; 0x40 alone (NOPID, the chirp) is dropped and the data go out as they are (OpMode RAW
// is set through Function Control). The UTMI packet starts once the FIFO holds START bytes or the last
// one (tx_last), and the client keeps up (one byte per clock, as ulpi_link's source must). tx_done
// pulses when the PHY took the last byte; then no packet starts for POST_STP clocks (the inter-packet
// gap, as ulpi_link's POST_STP). tx_abort never pulses (nothing takes the bus from the link).
//
// Not as on the USB3300: no HostDisconnect in the RX CMD (and no LineState change in HS operation, above),
// USB Interrupt Status reads VbusValid / SessValid always, tx_done comes before the PHY's EOP (the PHY
// took the last byte), and a register request while one is running is dropped (the host's CmdHandshake
// never sends one then).
module utmi_host_link #(
    parameter POST_STP = 18,           // the gap after a packet (ulpi_link's parameter name)
    parameter START    = 3
) (
    input  wire       clk,
    input  wire       rst,

    // register access
    input  wire       reg_req,
    input  wire       reg_we,
    input  wire [5:0] reg_addr,
    input  wire [7:0] reg_wdata,
    output reg        reg_done = 1'b0,
    output reg  [7:0] reg_rdata = 8'h00,

    // packet transmit
    input  wire       tx_valid,
    input  wire [7:0] tx_data,
    input  wire       tx_last,
    output wire       tx_ack,
    output reg        tx_done = 1'b0,
    output reg        tx_abort = 1'b0,

    // receive
    output reg  [7:0] rxcmd = 8'h00,
    output reg        rxcmd_valid = 1'b0,
    output reg        rx_active = 1'b0,
    output reg  [7:0] rx_data = 8'h00,
    output reg        rx_valid = 1'b0,
    output reg        rx_end = 1'b0,
    output reg        rx_err = 1'b0,

    output wire       busy,
    output wire [15:0] dbg,

    // UTMI (to the PHY)
    output wire [7:0] utmi_data_out,
    output wire       utmi_txvalid,
    input  wire       utmi_txready,
    input  wire [7:0] utmi_data_in,
    input  wire       utmi_rxactive,
    input  wire       utmi_rxvalid,
    input  wire       utmi_rxerror,
    input  wire [1:0] utmi_linestate,
    output wire [1:0] utmi_opmode,
    output wire [1:0] utmi_xcvrselect,
    output wire       utmi_termselect,
    output wire       phy_reset,       // Function Control Reset (and rst)
    output wire       drv_vbus,        // OTG Control DrvVbus
    output wire [1:0] pulldowns        // OTG Control {DmPulldown, DpPulldown}
);
    // ---------------- registers ----------------
    reg [7:0] func_ctrl = 8'h41;       // XcvrSelect FS, SuspendM (USB3300 reset value)
    reg [7:0] iface_ctrl = 8'h00, otg_ctrl = 8'h06, scratch = 8'h00;
    reg [3:0] rst_pulse = 4'd0;
    assign utmi_xcvrselect = func_ctrl[1:0];
    assign utmi_termselect = func_ctrl[2];
    assign utmi_opmode     = func_ctrl[4:3];
    assign phy_reset       = rst | (rst_pulse != 4'd0);
    assign drv_vbus        = otg_ctrl[5];
    assign pulldowns       = otg_ctrl[2:1];
    wire hs_quiet = (func_ctrl[4:3] == 2'b00) && (func_ctrl[1:0] == 2'b00) && !func_ctrl[2];

    function [7:0] upd(input [7:0] cur, input [1:0] mode, input [7:0] d);   // write / set / clear
        upd = (mode == 2'd0) ? d : (mode == 2'd1) ? (cur | d) : (mode == 2'd2) ? (cur & ~d) : cur;
    endfunction
    reg [2:0] reg_wait = 3'd0;         // a register access takes a few clocks, as on ULPI
    always @(posedge clk) begin
        reg_done <= 1'b0;
        if (rst_pulse != 4'd0) rst_pulse <= rst_pulse - 1'b1;
        if (rst) begin
            func_ctrl <= 8'h41; iface_ctrl <= 8'h00; otg_ctrl <= 8'h06; scratch <= 8'h00; reg_wait <= 3'd0;
        end else if (reg_wait != 3'd0) begin
            reg_wait <= reg_wait - 1'b1;
            if (reg_wait == 3'd1) reg_done <= 1'b1;
        end else if (reg_req) begin
            reg_wait <= 3'd4;
            if (reg_we) begin
                case (reg_addr)
                6'h04, 6'h05, 6'h06: begin
                    func_ctrl <= upd(func_ctrl, reg_addr[1:0] - 2'd0, reg_wdata) & 8'h5f;   // Reset not kept
                    if (upd(func_ctrl, reg_addr[1:0] - 2'd0, reg_wdata) & 8'h20) rst_pulse <= 4'd15;
                end
                6'h07, 6'h08, 6'h09: iface_ctrl <= upd(iface_ctrl, reg_addr[1:0] - 2'd3, reg_wdata);
                6'h0a, 6'h0b, 6'h0c: otg_ctrl <= upd(otg_ctrl, reg_addr[1:0] - 2'd2, reg_wdata);
                6'h16, 6'h17, 6'h18: scratch <= upd(scratch, reg_addr[1:0] - 2'd2, reg_wdata);
                default: ;
                endcase
            end else begin
                case (reg_addr)
                6'h00: reg_rdata <= 8'h24;   // USB3300's IDs (0424:0004)
                6'h01: reg_rdata <= 8'h04;
                6'h02: reg_rdata <= 8'h04;
                6'h03: reg_rdata <= 8'h00;
                6'h04, 6'h05, 6'h06: reg_rdata <= func_ctrl & 8'h5f;   // Reset reads 0
                6'h07, 6'h08, 6'h09: reg_rdata <= iface_ctrl;
                6'h0a, 6'h0b, 6'h0c: reg_rdata <= otg_ctrl;
                6'h13: reg_rdata <= 8'h06;   // SessValid, VbusValid
                6'h15: reg_rdata <= {6'd0, utmi_linestate};
                6'h16, 6'h17, 6'h18: reg_rdata <= scratch;
                default: reg_rdata <= 8'h00;
                endcase
            end
        end
    end
    // (the Reset bit self-clears: the stored value never keeps it, so only a write or set with it pulses)

    // ---------------- receive / RX CMD ----------------
    reg [1:0] ls_rep = 2'b00;          // as rxcmd's reset value: a line already in J is reported
    reg       rxa_d = 1'b0;
    always @(posedge clk) begin
        rxcmd_valid <= 1'b0;
        rx_valid    <= 1'b0;
        rx_end      <= 1'b0;
        rxa_d       <= utmi_rxactive;
        if (rst) begin
            rx_active <= 1'b0; rx_err <= 1'b0; ls_rep <= 2'b00; rxcmd <= 8'h00;
        end else begin
            if (utmi_rxactive && !rxa_d) begin rx_active <= 1'b1; rx_err <= 1'b0; end
            if (utmi_rxvalid && utmi_rxactive) begin rx_data <= utmi_data_in; rx_valid <= 1'b1; end
            if (utmi_rxerror && utmi_rxactive) rx_err <= 1'b1;
            if (!utmi_rxactive && rxa_d) begin rx_active <= 1'b0; rx_end <= 1'b1; end
            // RX CMD view: RxActive / RxError, VbusValid, LineState
            if ((utmi_rxactive != rxa_d) || (utmi_rxerror && utmi_rxactive) ||
                ((utmi_linestate != ls_rep) && !hs_quiet && !utmi_rxactive)) begin
                rxcmd <= {2'b00, utmi_rxactive ? (utmi_rxerror ? 2'b11 : 2'b01) : 2'b00, 2'b11, utmi_linestate};
                rxcmd_valid <= 1'b1;
                ls_rep <= utmi_linestate;
            end
        end
    end

    // ---------------- transmit ----------------
    reg  [8:0] mem [0:7] /* synthesis syn_ramstyle = "registers" */;   // {last, byte}
    reg  [3:0] wp = 4'd0, rp = 4'd0;
    wire [3:0] cnt = wp - rp;
    reg        cmd = 1'b1;              // the next client byte is a TXCMD
    reg        in_pkt = 1'b0;           // client side: within a packet (TXCMD taken, last not yet)
    reg        have_last = 1'b0;        // the packet's last byte is in the FIFO
    reg        u_on = 1'b0;             // UTMI TxValid
    localparam GW = $clog2(POST_STP + 2);
    reg  [GW-1:0] gap = 0;
    // client: TXCMD taken at once (when no packet is in progress and the gap is over), data while room
    assign tx_ack = !rst && tx_valid && (cmd ? (!in_pkt && !u_on && gap == 0 && cnt == 4'd0)
                                             : (in_pkt && cnt < 4'd7));
    wire [8:0] head = mem[rp[2:0]];
    assign utmi_txvalid  = u_on;
    assign utmi_data_out = head[7:0];
    wire u_take = u_on && utmi_txready && cnt != 4'd0;   // an underrun (the client fell behind) holds rp
    reg  [7:0] pkts = 8'd0;
    always @(posedge clk) begin
        tx_done  <= 1'b0;
        tx_abort <= 1'b0;
        if (rst) begin
            wp <= 4'd0; rp <= 4'd0; cmd <= 1'b1; in_pkt <= 1'b0; have_last <= 1'b0; u_on <= 1'b0; gap <= 0;
        end else begin
            if (gap != 0) gap <= gap - 1'b1;
            if (tx_ack) begin
                if (cmd) begin
                    cmd <= tx_last;                         // a TXCMD-only packet ends here (none in practice)
                    if (tx_data[3:0] != 4'h0) begin         // Transmit with PID: the PID byte goes first
                        mem[wp[2:0]] <= {tx_last, ~tx_data[3:0], tx_data[3:0]};
                        wp <= wp + 1'b1;
                        if (tx_last) have_last <= 1'b1;
                    end
                    in_pkt <= !tx_last;
                end else begin
                    mem[wp[2:0]] <= {tx_last, tx_data};
                    wp <= wp + 1'b1;
                    if (tx_last) begin in_pkt <= 1'b0; cmd <= 1'b1; have_last <= 1'b1; end
                end
            end
            // UTMI side
            if (!u_on && (cnt >= START || (have_last && cnt != 4'd0))) u_on <= 1'b1;
            if (u_take) begin
                rp <= rp + 1'b1;
                if (head[8]) begin
                    u_on <= 1'b0; have_last <= 1'b0; tx_done <= 1'b1; gap <= POST_STP; pkts <= pkts + 1'b1;
                end
            end
        end
    end
    assign busy = in_pkt | u_on | (cnt != 4'd0) | (reg_wait != 3'd0);
    assign dbg = {cmd, in_pkt, have_last, u_on, cnt, pkts};
endmodule
