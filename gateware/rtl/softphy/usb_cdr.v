// UsbCdr (pmod-usb-host): a small clock/data recovery for the soft PHY's 4x oversampled HS receiver,
// in place of OsCdr (same o_bits / o_nbits / o_slip output convention, OSR 4, 16 samples per word).
//
// USB HS is bursty and every packet starts with a SYNC (KJKJ..., up to 32 bits), so instead of a
// smoothed histogram with weighted costs (OsCdr) this one
//  - acquires: while i_reacq is high (the start of a burst) the transitions per sample class are summed
//    from the start of the burst (cleared while squelched, i_sq) and the data sample d is the one with
//    the fewest transitions right next to it (classes d and d+1, the OsCdr cost), a jump on every word
//    while i_reacq is high;
//  - tracks: afterwards, transitions right next to the data sample move a score up or down
//    (class d = between samples d-1 and d: the bit centre is later; d+1: earlier); at +/-TRACK_TH the
//    pointer moves by one sample. Transitions in classes d+2 and d+3 are both fine (4 samples per UI
//    put the ideal edge between them).
//    A +/-1000 ppm offset (both ends at the USB limit) is one sample every ~250 UI.
// The data path is delayed DLY words so the phase acquired from the first words is applied to them:
// a word reaches the extraction 6 clocks after it entered the acquisition (counts, sums, cost, best,
// pointer), and DLY = 9 puts the first jump ahead of the SYNC. A jump inside the SYNC (DLY = 4 did that)
// puts two equal levels into its KJKJ, which the decoder takes for the end of the SYNC.
//
// Samples: i_samples[0] earliest, 4 per UI. Output: o_bits[0] earliest, o_nbits = 3..5.
module UsbCdr #(
    parameter DLY      = 9,
    parameter TRACK_TH = 4      // score (transitions) that moves the pointer by one sample
) (
    input  wire        i_clk,
    input  wire        i_rst,
    input  wire [15:0] i_samples,
    input  wire        i_sq,        // squelched (idle / own transmission): clears the acquisition sums
    input  wire        i_reacq,     // burst start: re-acquire on every word
    output reg  [4:0]  o_bits,
    output reg  [3:0]  o_nbits,
    output reg         o_slip
);
    // ---- transitions per sample class (class = index mod 4) ----
    reg        prev_last;
    wire [15:0] tr = i_samples ^ {i_samples[14:0], prev_last};
    reg  [2:0] cnt [0:3];
    reg        sq_r, reacq_r;
    integer c;
    always @(posedge i_clk) begin
        prev_last <= i_samples[15];
        for (c = 0; c < 4; c = c + 1) cnt[c] <= tr[c] + tr[c+4] + tr[c+8] + tr[c+12];
        sq_r <= i_sq; reacq_r <= i_reacq;
    end

    // ---- acquisition sums (saturating) and the quietest data sample ----
    // (the sums stop once one reaches 24: no per-sum saturation; 24 edges in a class are plenty)
    reg  [4:0] sum [0:3];
    wire       full = sum[0][4] & sum[0][3] | sum[1][4] & sum[1][3] | sum[2][4] & sum[2][3] | sum[3][4] & sum[3][3];
    wire       seen = |{sum[0][4:2], sum[1][4:2], sum[2][4:2], sum[3][4:2]};   // a class with >= 4 edges
    always @(posedge i_clk) begin
        if (i_rst | sq_r) begin
            for (c = 0; c < 4; c = c + 1) sum[c] <= 5'd0;
        end else if (reacq_r && !full) begin
            for (c = 0; c < 4; c = c + 1) sum[c] <= sum[c] + cnt[c];
        end
    end
    reg  [5:0] cost [0:3];                  // transitions next to data sample d: sum[d] + sum[d+1]
    always @(posedge i_clk) for (c = 0; c < 4; c = c + 1) cost[c] <= sum[c] + sum[(c + 1) % 4];
    wire       a01 = cost[1] < cost[0];
    wire       a23 = cost[3] < cost[2];
    wire [5:0] m01 = a01 ? cost[1] : cost[0];
    wire [5:0] m23 = a23 ? cost[3] : cost[2];
    reg  [1:0] best; reg best_ok; reg acq_win, acq_win0;
    always @(posedge i_clk) begin
        best    <= (m23 < m01) ? {1'b1, a23} : {1'b0, a01};
        best_ok <= seen;
        acq_win0 <= reacq_r & ~sq_r;
        acq_win  <= acq_win0;
    end

    // ---- tracking ----
    reg  [1:0] dsel;                        // data sample class
    reg  signed [7:0] score;
    reg  [1:0] pstep;                       // 0 none, 1 +1, 2 -1, 3 jump to dsel
    wire [2:0] e_up = cnt[dsel + 2'd1];     // edges just after the data sample
    wire [2:0] e_dn = cnt[dsel];            // just before
    wire signed [7:0] score_n = score + $signed({5'b0, e_dn}) - $signed({5'b0, e_up});
    always @(posedge i_clk) begin
        pstep <= 2'd0;
        if (i_rst) begin
            dsel <= 2'd0; score <= 8'sd0;
        end else if (acq_win) begin
            score <= 8'sd0;
            if (best_ok && best != dsel) begin dsel <= best; pstep <= 2'd3; end
        end else if (!sq_r) begin
            if (score_n >= TRACK_TH) begin        // edges just before the sample: the bit centre is later
                score <= 8'sd0; dsel <= dsel + 2'd1; pstep <= 2'd1;
            end else if (score_n <= -TRACK_TH) begin  // just after: earlier
                score <= 8'sd0; dsel <= dsel - 2'd1; pstep <= 2'd2;
            end else score <= score_n;
        end
    end

    // ---- delayed data path ----
    reg [15:0] s_d [0:DLY-1];
    integer k;
    always @(posedge i_clk) begin
        s_d[0] <= i_samples;
        for (k = 1; k < DLY; k = k + 1) s_d[k] <= s_d[k-1];
    end
    wire [15:0] s_x = s_d[DLY-1];

    // ---- sample pointer and extraction (as OsCdr: posu = index of the first data sample + 1) ----
    reg  [2:0] posu;                        // 0..5 (0 = the previous word's last sample)
    reg        prev_tail;
    wire [16:0] sx = {s_x, prev_tail};      // sx[p + 4j] = sample p + 4j - 1
    reg  [4:0] bits; reg [3:0] nbits;
    always @(*) begin
        case (posu)
            3'd0: begin bits = {sx[16], sx[12], sx[8], sx[4], sx[0]}; nbits = 4'd5; end
            3'd1: begin bits = {1'b0, sx[13], sx[9], sx[5], sx[1]}; nbits = 4'd4; end
            3'd2: begin bits = {1'b0, sx[14], sx[10], sx[6], sx[2]}; nbits = 4'd4; end
            3'd3: begin bits = {1'b0, sx[15], sx[11], sx[7], sx[3]}; nbits = 4'd4; end
            3'd4: begin bits = {1'b0, sx[16], sx[12], sx[8], sx[4]}; nbits = 4'd4; end
            default: begin bits = {2'b0, sx[13], sx[9], sx[5]}; nbits = 4'd3; end
        endcase
    end
    // next word's posu: posu + 4 * nbits - 16 (0 or 1 for posu 0/5, posu - ... see OsCdr)
    wire [2:0] posu_next = (posu == 3'd0) ? 3'd4 : (posu == 3'd5) ? 3'd1 : posu;
    always @(posedge i_clk) begin
        prev_tail <= s_x[15];
        o_bits <= bits; o_nbits <= nbits; o_slip <= 1'b0;
        if (i_rst) posu <= 3'd1;
        else case (pstep)
            2'd1: begin posu <= posu_next + 3'd1; o_slip <= 1'b1; end
            2'd2: begin posu <= posu_next - 3'd1; o_slip <= 1'b1; end
            2'd3: begin
                // classes 0 and 3 have two pointer forms (0 / 4 for class 3 and 1 / 5 for class 0):
                // take the one nearest the natural continuation (a one-class jump is a one-sample step)
                if (dsel == 2'd3 && posu_next <= 3'd2) posu <= 3'd0;
                else if (dsel == 2'd0 && posu_next >= 3'd3) posu <= 3'd5;
                else posu <= {1'b0, dsel} + 3'd1;
                o_slip <= 1'b1;
            end
            default: posu <= posu_next;
        endcase
    end
endmodule
