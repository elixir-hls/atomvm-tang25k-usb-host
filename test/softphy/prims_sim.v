// Behavioural stand-ins for the Gowin primitives and the two PLL wrappers the soft PHY instantiates, for Icarus
// only: enough to run the soft PHY's logic as on the device (clocks from one VCO, the dividers' edges coinciding,
// 16 samples per pclk, 4 line bits per pclk), not models of the primitives' timing. Both PHYs of the comparison
// (test/softphy/run.sh) run on the same stand-ins.
`timescale 1ps/1ps

// the 50 MHz -> 60 MHz PLL: only its lock is used
module pll_usb60 (input wire clkin, output wire clkout, output reg lock = 1'b0);
    assign clkout = 1'b0;
    initial #300000 lock = 1'b1;
endmodule

// 960 / 480 MHz from one VCO, rising edges together from t = 0 (480 MHz: every other 960 MHz rising edge)
module pll_hs960 (output reg lock, output reg clkout0, output reg clkout1, input wire clkin);
    initial begin lock = 1'b0; #600000 lock = 1'b1; end
    initial begin clkout0 = 1'b1; forever #521 clkout0 = ~clkout0; end
    initial begin clkout1 = 1'b1; forever #1042 clkout1 = ~clkout1; end
endmodule

// a clock gate: the enable taken on the input's rising edge, so the gated clock starts with a whole rising edge
module DHCE (input wire CLKIN, input wire CEN, output wire CLKOUT);
    reg en = 1'b0;
    always @(posedge CLKIN) en <= ~CEN;
    assign CLKOUT = CLKIN & en;
endmodule

// divide by 8, the first rising edge on the first input edge after reset
// (+clk60_lead_ps=N: clk60 N ps ahead of pclk, +clk60_lag_ps=N behind: the two dividers leave reset up to one
// 480 MHz period apart on the device; the divider of the 960 MHz input is pclk's, of the 480 MHz one clk60's)
module CLKDIV (input wire HCLKIN, input wire RESETN, input wire CALIB, output reg CLKOUT = 1'b0);
    parameter DIV_MODE = "8";
    reg [1:0] cnt = 2'd3;
    reg div = 1'b0;
    integer lead = 0, lag = 0, skew = 0;
    time last = 0, period = 0;
    initial begin
        if (!$value$plusargs("clk60_lead_ps=%d", lead)) lead = 0;
        if (!$value$plusargs("clk60_lag_ps=%d", lag)) lag = 0;
    end
    always @(posedge HCLKIN) begin
        period = $time - last; last = $time;
        skew = period > 1500 ? lag : lead;      // the 480 MHz input: clk60's divider, delayed to lag
    end
    always @(posedge HCLKIN or negedge RESETN)
        if (!RESETN) begin cnt <= 2'd3; div <= 1'b0; end
        else begin cnt <= cnt + 2'd1; if (cnt == 2'd3) div <= ~div; end
    always @(div) CLKOUT <= #(skew) div;
endmodule

// 16 samples per PCLK, on both FCLK edges, Q0 the earliest
module IDES16 (input wire D, input wire FCLK, input wire PCLK, input wire CALIB, input wire RESET,
               output reg Q0, Q1, Q2, Q3, Q4, Q5, Q6, Q7, Q8, Q9, Q10, Q11, Q12, Q13, Q14, Q15);
    reg [15:0] sh = 16'h0, word = 16'h0;
    reg [3:0]  n = 4'd0;
    always @(posedge FCLK or negedge FCLK or posedge RESET)
        if (RESET) n <= 4'd0;
        else begin
            sh <= {D, sh[15:1]};
            n <= n + 4'd1;
            if (n == 4'd15) word <= {D, sh[15:1]};
        end
    // (the outputs 0 from the start, as the device's registers: no X into what samples them before the first word)
    initial {Q15, Q14, Q13, Q12, Q11, Q10, Q9, Q8, Q7, Q6, Q5, Q4, Q3, Q2, Q1, Q0} = 16'h0;
    always @(posedge PCLK) {Q15, Q14, Q13, Q12, Q11, Q10, Q9, Q8, Q7, Q6, Q5, Q4, Q3, Q2, Q1, Q0} <= word;
endmodule

// 16 bits per PCLK out on both FCLK edges, D0 first
module OSER16 (input wire D0, D1, D2, D3, D4, D5, D6, D7, D8, D9, D10, D11, D12, D13, D14, D15,
               input wire FCLK, input wire PCLK, input wire RESET, output wire Q);
    reg [15:0] pend = 16'h0, sh = 16'h0;
    reg [3:0]  n = 4'd0;
    always @(posedge PCLK) pend <= {D15, D14, D13, D12, D11, D10, D9, D8, D7, D6, D5, D4, D3, D2, D1, D0};
    always @(posedge FCLK or negedge FCLK or posedge RESET)
        if (RESET) n <= 4'd0;
        else begin
            n <= n + 4'd1;
            sh <= (n == 4'd15) ? pend : {1'b0, sh[15:1]};
        end
    assign Q = sh[0];
endmodule

// the emulated-differential bidirectional pair: drives I / ~I with OEN low; its receiver is IO - IOB
module ELVDS_IOBUF (output wire O, inout wire IO, inout wire IOB, input wire I, input wire OEN);
    assign IO  = OEN ? 1'bz : I;
    assign IOB = OEN ? 1'bz : ~I;
    assign O = IO & ~IOB;
endmodule

module TLVDS_IBUF (input wire I, input wire IB, output wire O);
    assign O = I & ~IB;
endmodule
