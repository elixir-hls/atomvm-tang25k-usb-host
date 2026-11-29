// SPDX-License-Identifier: BSL-1.0
// Copyright Kenta Ida 2026.
// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)
//
// pmod-usb-host: smaller rewrite of the author's UsbPhyTx (usb_phy_tx.veryl), same ports and the same
// line output for every packet (checked against the original with sim/tx_equiv.sh), SW = 8 only.
// The original queued every line bit with its own write at a data-dependent index
// (n_bl[n_cnt] = ..., n_cnt++ eight times per byte, ~1,600 LUTs on the GW5A). Here one byte is
// encoded into a 10-bit vector first (data bit i lands at i + stuffs so far, at most 2 stuffs per
// byte), which then enters the queue with a single shift; the FS EOP's two SE0 bits are kept as a
// position in the queue (se_pos) instead of a second 32-bit flag queue. A byte is taken while at most
// 15 bits are queued in HS (7 in FS/LS) instead of 22, so the queue is 18 bits and a vector enters at
// one of 9 positions; in HS the queue still never runs dry inside a packet (a byte is refused only
// with >= 16 bits queued, >= 8 left after this clock's word). TxReady therefore drops at other clocks
// than in the original, the line output of each packet is the same.
/**
 * @brief USB 2.0 PHY transmit path: SYNC/EOP generation, bit stuffing,
 *        NRZI encoding and serialisation (UTMI TX side).
 *
 *  - TxValid rising while idle starts a packet: SYNC (8 bits FS/LS,
 *    32 bits HS) is queued, then bytes are accepted whenever TxReady is high.
 *  - TxValid low in the data phase queues the EOP: FS/LS = SE0 x2 + J x1,
 *    HS = 0 + 7 ones without stuffing; released on an 8-bit boundary in HS.
 *  - OpMode RAW (2'b10): data bits map directly to line levels (chirp).
 *  - OpMode NON_DRIVING: the transmitter never drives.
 */
module UsbPhyTx
    import usb_pkg::*;
#(
    parameter int unsigned SW                = 8 , // line samples per clock (8 only)
    parameter int unsigned FS_CLOCKS_PER_BIT = 5 ,
    parameter int unsigned LS_CLOCKS_PER_BIT = 40
) (
    input var logic i_clk,
    input var logic i_rst,

    input  var logic         i_txvalid,
    input  var logic [8-1:0] i_data   ,
    output var logic         o_txready,

    input var logic [2-1:0] i_xcvr      ,
    input var logic [2-1:0] i_opmode    ,
    input var logic         i_tx_allowed,

    output var logic [SW-1:0] o_dp,
    output var logic [SW-1:0] o_dn,
    output var logic          o_oe,

    output var logic o_tx_active
);
    localparam logic [3-1:0] S_IDLE  = 3'd0;
    localparam logic [3-1:0] S_SYNC  = 3'd1;
    localparam logic [3-1:0] S_DATA  = 3'd2;
    localparam logic [3-1:0] S_RAW   = 3'd3;
    localparam logic [3-1:0] S_DRAIN = 3'd4;

    localparam int unsigned BUF_BITS   = 18;
    localparam int unsigned PHASE_BITS = $clog2(LS_CLOCKS_PER_BIT);

    logic                  hs_mode; always_comb hs_mode = i_xcvr == XCVR_HS;
    logic                  ls_mode; always_comb ls_mode = i_xcvr == XCVR_LS;
    logic [PHASE_BITS-1:0] bit_div; always_comb bit_div = ls_mode ? PHASE_BITS'(LS_CLOCKS_PER_BIT - 1)
                                                                  : PHASE_BITS'(FS_CLOCKS_PER_BIT - 1);

    logic [3-1:0]          state   ;
    logic [BUF_BITS-1:0]   bl      ; // queued line levels, 1 = J, [0] = next out
    logic [6-1:0]          cnt     ;
    logic [PHASE_BITS-1:0] phase   ;
    logic                  last    ; // level of the most recently queued bit
    logic [3-1:0]          ones    ;
    logic [2-1:0]          sync_idx;
    logic                  eop_done;
    logic [SW-1:0]         cur_lv  ;
    logic                  cur_se  ; // FS/LS: the bit on the line is SE0 (whole word)
    logic                  oe      ;
    logic                  se_v    ; // FS EOP queued: its two SE0 bits start at queue position se_pos
    logic [6-1:0]          se_pos  ;

    logic [3-1:0]          n_state   ;
    logic [BUF_BITS-1:0]   n_bl      ;
    logic [6-1:0]          n_cnt     ;
    logic [PHASE_BITS-1:0] n_phase   ;
    logic                  n_last    ;
    logic [3-1:0]          n_ones    ;
    logic [2-1:0]          n_sync_idx;
    logic                  n_eop_done;
    logic [SW-1:0]         n_cur_lv  ;
    logic                  n_cur_se  ;
    logic                  n_oe      ;
    logic                  n_se_v    ;
    logic [6-1:0]          n_se_pos  ;

    logic txready; always_comb txready = ((state == S_DATA) || (state == S_RAW)) && (cnt <= (hs_mode ? 6'd15 : 6'd7));

    logic         v_r ;
    logic [8-1:0] d_r ;
    logic         take; always_comb take = !v_r || txready;
    always_ff @ (posedge i_clk) begin
        if (i_rst) begin
            v_r <= 0;
            d_r <= 0;
        end else if (take) begin
            v_r <= i_txvalid;
            d_r <= i_data;
        end
    end

    // ---- one byte -> 8..10 NRZI line bits (stuffing after six ones) ----
    logic [10-1:0] ev; // encoded levels, [0] first
    logic [4-1:0]  en;
    logic          e_last;
    logic [3-1:0]  e_ones;
    always_comb begin
        ev     = 0;
        en     = 0;
        e_last = last;
        e_ones = ones;
        for (int i = 0; i < 8; i++) begin
            if (!d_r[i]) e_last = ~e_last;
            ev[en] = e_last;
            en     = en + 1;
            if (d_r[i]) begin
                e_ones = e_ones + 1;
                if (e_ones == 3'd6) begin
                    e_last = ~e_last;
                    ev[en] = e_last;
                    en     = en + 1;
                    e_ones = 0;
                end
            end else begin
                e_ones = 0;
            end
        end
    end

    // ---- what enters the queue this clock (at most one vector, one shift) ----
    logic [10-1:0] av;  // levels
    logic [4-1:0]  an;  // count (0 = nothing)
    logic          sync_last; always_comb sync_last = hs_mode ? (sync_idx == 2'd3) : 1'b1;

    always_comb begin
        n_state    = state;
        n_bl       = bl;
        n_cnt      = cnt;
        n_phase    = phase;
        n_last     = last;
        n_ones     = ones;
        n_sync_idx = sync_idx;
        n_eop_done = eop_done;
        n_cur_lv   = cur_lv;
        n_cur_se   = cur_se;
        n_oe       = oe;
        n_se_v     = se_v;
        n_se_pos   = se_pos;
        av         = 0;
        an         = 0;

        // drain
        if (state != S_IDLE) begin
            if (hs_mode) begin
                if (cnt >= 6'(SW)) begin
                    n_cur_lv = bl[SW - 1:0];
                    n_cur_se = 0;
                    n_bl     = bl >> SW;
                    n_cnt    = cnt - 6'(SW);
                    n_oe     = 1;
                end else if (cnt != 0) begin
                    for (int i = 0; i < SW; i++) n_cur_lv[i] = (6'(i) < cnt) ? bl[i] : last;
                    n_cur_se = 0;
                    n_bl     = 0;
                    n_cnt    = 0;
                    n_oe     = 1;
                end else if (eop_done) begin
                    n_oe    = 0;
                    n_state = S_IDLE;
                end else begin
                    n_cur_lv = {SW{last}};
                    n_cur_se = 0;
                end
            end else begin
                if (phase == bit_div) begin
                    n_phase = 0;
                    if (cnt != 0) begin
                        n_cur_lv = {SW{bl[0]}};
                        n_cur_se = se_v && (se_pos == 0 || se_pos == 6'h3F);
                        n_bl     = bl >> 1;
                        n_cnt    = cnt - 1;
                        n_oe     = 1;
                        if (se_v) begin
                            if (se_pos == 6'h3F) n_se_v = 0;
                            n_se_pos = se_pos - 1;
                        end
                    end else if (eop_done) begin
                        n_oe    = 0;
                        n_state = S_IDLE;
                    end
                end else begin
                    n_phase = phase + 1;
                end
            end
        end

        case (state)
            S_IDLE: begin
                n_phase    = bit_div; // first bit goes out immediately
                n_cnt      = 0;
                n_bl       = 0;
                n_eop_done = 0;
                n_oe       = 0;
                n_last     = 1; // idle = J
                n_ones     = 0;
                n_sync_idx = 0;
                n_se_v     = 0;
                if (v_r && i_tx_allowed && (i_opmode != OPMODE_NON_DRIVING)) begin
                    n_state = (i_opmode == OPMODE_RAW) ? S_RAW : S_SYNC;
                end
            end
            S_SYNC: begin
                if (n_cnt <= 6'd8) begin
                    av         = {2'b00, sync_last ? 8'b00101010 : 8'b10101010};
                    an         = 4'd8;
                    n_last     = 0; // ends on K
                    n_ones     = 1; // final K-K is a one
                    n_sync_idx = sync_idx + 1;
                    if (sync_last) n_state = S_DATA;
                end
            end
            S_DATA: begin
                if (v_r && txready) begin
                    av     = ev;
                    an     = en;
                    n_last = e_last;
                    n_ones = e_ones;
                end else if (!v_r && (n_cnt <= 6'd8)) begin
                    if (hs_mode) begin
                        av     = {2'b00, {8{~last}}};
                        an     = 4'd8;
                        n_last = ~last;
                    end else begin
                        av       = 10'b0000000100; // SE0, SE0 (level 0), J
                        an       = 4'd3;
                        n_last   = 1;
                        n_se_v   = 1;
                        n_se_pos = n_cnt;
                    end
                    n_eop_done = 1;
                    n_state    = S_DRAIN;
                end
            end
            S_RAW: begin
                if (v_r && txready) begin
                    av     = {2'b00, d_r};
                    an     = 4'd8;
                    n_last = d_r[7];
                end else if (!v_r) begin
                    n_eop_done = 1;
                    n_state    = S_DRAIN;
                end
            end
            default: ;
        endcase

        n_bl  = n_bl | (BUF_BITS'(av) << n_cnt);
        n_cnt = n_cnt + 6'(an);
    end

    always_ff @ (posedge i_clk) begin
        if (i_rst) begin
            state    <= S_IDLE;
            bl       <= 0;
            cnt      <= 0;
            phase    <= 0;
            last     <= 1;
            ones     <= 0;
            sync_idx <= 0;
            eop_done <= 0;
            cur_lv   <= '1;
            cur_se   <= 0;
            oe       <= 0;
            se_v     <= 0;
            se_pos   <= 0;
        end else begin
            state    <= n_state;
            bl       <= n_bl;
            cnt      <= n_cnt;
            phase    <= n_phase;
            last     <= n_last;
            ones     <= n_ones;
            sync_idx <= n_sync_idx;
            eop_done <= n_eop_done;
            cur_lv   <= n_cur_lv;
            cur_se   <= n_cur_se;
            oe       <= n_oe;
            se_v     <= n_se_v;
            se_pos   <= n_se_pos;
        end
    end

    always_comb begin
        for (int i = 0; i < SW; i++) begin
            o_dp[i] = cur_se ? 1'b0 : (ls_mode ? ~cur_lv[i] : cur_lv[i]);
            o_dn[i] = cur_se ? 1'b0 : (ls_mode ? cur_lv[i] : ~cur_lv[i]);
        end
    end

    always_comb o_oe        = oe;
    always_comb o_txready   = take;
    always_comb o_tx_active = state != S_IDLE;
endmodule
