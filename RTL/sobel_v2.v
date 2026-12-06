// ============================================================================
// Module : sobel_v2  (file-level variant; module name stays sobel)
// Version: v2
// Approach: 2-stage pipeline (S1 differences, S2 sums/threshold).
// Not selected: larger area than v1; kept as a timing option.
// Owner  : Member A
// Spec   : docs/Edge_Detection_Design_Spec.md §4.8
//
// 2-stage pipeline for a 5 ns target:
//   S1: 9-bit signed differences S, D, A, B
//   S2: S+D, S-D, 2A, 2B, final Gx/Gy, threshold
//
// Shared kernel:
//   Gx = S + D + 2A
//   Gy = S - D + 2B
// ============================================================================
`timescale 1ns / 1ps

module sobel (
    input  wire       clk,
    input  wire       rst,
    input  wire       i_valid,
    input  wire [7:0] w0, w1, w2,
    input  wire [7:0] w3, w4, w5,
    input  wire [7:0] w6, w7, w8,
    output reg        o_valid,
    output reg  [7:0] edge_x,
    output reg  [7:0] edge_y
);

    // Stage 1: differences only (range -255..255).
    reg signed [8:0] s9_q, d9_q, a9_q, b9_q;
    reg              v1;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            s9_q <= 9'sd0;
            d9_q <= 9'sd0;
            a9_q <= 9'sd0;
            b9_q <= 9'sd0;
            v1   <= 1'b0;
        end else begin
            s9_q <= $signed({1'b0, w8}) - $signed({1'b0, w0});
            d9_q <= $signed({1'b0, w2}) - $signed({1'b0, w6});
            a9_q <= $signed({1'b0, w5}) - $signed({1'b0, w3});
            b9_q <= $signed({1'b0, w7}) - $signed({1'b0, w1});
            v1   <= i_valid;
        end
    end

    // Stage 2: sign-extend to 10 bits, combine, threshold.
    wire signed [9:0] s10 = $signed({{1{s9_q[8]}}, s9_q});
    wire signed [9:0] d10 = $signed({{1{d9_q[8]}}, d9_q});
    wire signed [9:0] a10 = $signed({{1{a9_q[8]}}, a9_q});
    wire signed [9:0] b10 = $signed({{1{b9_q[8]}}, b9_q});

    wire signed [9:0] sd_sum  = s10 + d10;
    wire signed [9:0] sd_diff = s10 - d10;
    wire signed [9:0] a2      = a10 <<< 1;
    wire signed [9:0] b2      = b10 <<< 1;

    wire signed [10:0] sd_sum11  = $signed({{1{sd_sum[9]}}, sd_sum});
    wire signed [10:0] sd_diff11 = $signed({{1{sd_diff[9]}}, sd_diff});
    wire signed [10:0] a2_11     = $signed({{1{a2[9]}}, a2});
    wire signed [10:0] b2_11     = $signed({{1{b2[9]}}, b2});

    wire signed [10:0] gx = sd_sum11 + a2_11;
    wire signed [10:0] gy = sd_diff11 + b2_11;

    wire gx_edge = (gx > 11'sd128) || (gx < -11'sd128);
    wire gy_edge = (gy > 11'sd128) || (gy < -11'sd128);

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            edge_x  <= 8'd0;
            edge_y  <= 8'd0;
            o_valid <= 1'b0;
        end else begin
            edge_x  <= gx_edge ? 8'hFF : 8'h00;
            edge_y  <= gy_edge ? 8'hFF : 8'h00;
            o_valid <= v1;
        end
    end

endmodule
