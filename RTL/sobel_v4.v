// ============================================================================
// Module : sobel_v4  (file-level variant; module name stays sobel)
// Version: v4
// Approach: 4-stage pipeline (differences, sums, Gx/Gy, threshold).
// Not selected: larger area than v1; kept as a timing option.
// Owner  : Member A
// Spec   : docs/Edge_Detection_Design_Spec.md §4.8
//
// 4-stage pipeline for an aggressive clock target:
//   S1: 9-bit signed differences S, D, A, B
//   S2: S+D, S-D, 2A, 2B (10-bit)
//   S3: final Gx/Gy (11-bit)
//   S4: threshold and edge output
//
// Separating the threshold from the final adder keeps every stage short.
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

    // Stage 1: differences.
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

    // Stage 2: first-stage sums.
    reg signed [9:0] sd_sum_q, sd_diff_q, a2_q, b2_q;
    reg              v2;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            sd_sum_q  <= 10'sd0;
            sd_diff_q <= 10'sd0;
            a2_q      <= 10'sd0;
            b2_q      <= 10'sd0;
            v2        <= 1'b0;
        end else begin
            sd_sum_q  <= $signed({{1{s9_q[8]}}, s9_q})
                       + $signed({{1{d9_q[8]}}, d9_q});
            sd_diff_q <= $signed({{1{s9_q[8]}}, s9_q})
                       - $signed({{1{d9_q[8]}}, d9_q});
            a2_q      <= $signed({{1{a9_q[8]}}, a9_q}) <<< 1;
            b2_q      <= $signed({{1{b9_q[8]}}, b9_q}) <<< 1;
            v2        <= v1;
        end
    end

    // Stage 3: final Gx/Gy.
    wire signed [10:0] sd_sum11  = $signed({{1{sd_sum_q[9]}}, sd_sum_q});
    wire signed [10:0] sd_diff11 = $signed({{1{sd_diff_q[9]}}, sd_diff_q});
    wire signed [10:0] a2_11     = $signed({{1{a2_q[9]}}, a2_q});
    wire signed [10:0] b2_11     = $signed({{1{b2_q[9]}}, b2_q});

    reg signed [10:0] gx_q, gy_q;
    reg               v3;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            gx_q <= 11'sd0;
            gy_q <= 11'sd0;
            v3   <= 1'b0;
        end else begin
            gx_q <= sd_sum11 +  a2_11;
            gy_q <= sd_diff11 + b2_11;
            v3   <= v2;
        end
    end

    // Stage 4: threshold and output.
    wire gx_edge = (gx_q > 11'sd128) || (gx_q < -11'sd128);
    wire gy_edge = (gy_q > 11'sd128) || (gy_q < -11'sd128);

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            edge_x  <= 8'd0;
            edge_y  <= 8'd0;
            o_valid <= 1'b0;
        end else begin
            edge_x  <= gx_edge ? 8'hFF : 8'h00;
            edge_y  <= gy_edge ? 8'hFF : 8'h00;
            o_valid <= v3;
        end
    end

endmodule
