// ============================================================================
// Module : sobel
// Version: v1
// Approach: combinational shared S/D; 9-bit differences; two comparators.
// Selected: yes (smallest area; 2746 @10 ns, 7.63 ns).
// Owner  : Member A
// Spec   : docs/Edge_Detection_Design_Spec.md §4.8
//
// Gx = -w0 + w2 - 2*w3 + 2*w5 - w6 + w8
// Gy = -w0 - 2*w1 - w2 + w6 + 2*w7 + w8
// edge = 255 iff |G| > 128, otherwise 0.  |G| == 128 outputs 0.
//
// Area optimisation: share S = w8-w0, D = w2-w6, then
//   Gx = S + D + 2*(w5-w3)
//   Gy = S - D + 2*(w7-w1)
// The four differences only need 9 bits (-255..255); they are sign-extended
// to 10 bits for the first add/sub and to 11 bits for the final sum.
//
// Gx/Gy range is -1020..1020, which fits in 11-bit signed.
// Latency: 0 cycles (combinational). o_valid follows i_valid directly.
// ============================================================================
`timescale 1ns / 1ps

module sobel (
    input  wire       clk,
    input  wire       rst,
    input  wire       i_valid,
    input  wire [7:0] w0, w1, w2,
    input  wire [7:0] w3, w4, w5,
    input  wire [7:0] w6, w7, w8,
    output wire       o_valid,
    output wire [7:0] edge_x,
    output wire [7:0] edge_y
);

    // clk/rst/w4 are part of the fixed interface. w4 is the centre pixel and
    // is not used by the Sobel kernels.

    // 9-bit signed differences, range -255..255.
    wire signed [8:0] s9 = $signed({1'b0, w8}) - $signed({1'b0, w0});
    wire signed [8:0] d9 = $signed({1'b0, w2}) - $signed({1'b0, w6});
    wire signed [8:0] a9 = $signed({1'b0, w5}) - $signed({1'b0, w3});
    wire signed [8:0] b9 = $signed({1'b0, w7}) - $signed({1'b0, w1});

    // Sign-extend to 10 bits for the first add/sub.
    wire signed [9:0] s10 = $signed({{1{s9[8]}}, s9});
    wire signed [9:0] d10 = $signed({{1{d9[8]}}, d9});
    wire signed [9:0] a10 = $signed({{1{a9[8]}}, a9});
    wire signed [9:0] b10 = $signed({{1{b9[8]}}, b9});

    wire signed [9:0] sd_sum  = s10 + d10;   // -510..510
    wire signed [9:0] sd_diff = s10 - d10;
    wire signed [9:0] a2      = a10 <<< 1;  // 2A, -510..510
    wire signed [9:0] b2      = b10 <<< 1;

    // Extend to 11 bits for the final sum; range -1020..1020.
    wire signed [10:0] sd_sum11  = $signed({{1{sd_sum[9]}}, sd_sum});
    wire signed [10:0] sd_diff11 = $signed({{1{sd_diff[9]}}, sd_diff});
    wire signed [10:0] a2_11     = $signed({{1{a2[9]}}, a2});
    wire signed [10:0] b2_11     = $signed({{1{b2[9]}}, b2});

    wire signed [10:0] gx = sd_sum11 + a2_11;
    wire signed [10:0] gy = sd_diff11 + b2_11;

    // Two strict comparisons implement |G| > 128 without an absolute-value
    // adder. G == +/-128 leaves both comparators low, so the output is 0.
    wire gx_gt = (gx > 11'sd128);
    wire gx_lt = (gx < -11'sd128);
    wire gy_gt = (gy > 11'sd128);
    wire gy_lt = (gy < -11'sd128);

    assign edge_x = (gx_gt | gx_lt) ? 8'hFF : 8'h00;
    assign edge_y = (gy_gt | gy_lt) ? 8'hFF : 8'h00;
    assign o_valid = i_valid;

endmodule
