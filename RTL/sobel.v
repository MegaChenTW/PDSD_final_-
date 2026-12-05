// ============================================================================
// Module : sobel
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
// That is 4 subtractors + 4 adders instead of two independent 5-adder chains.
//
// Gx/Gy range is -1020..1020, which fits in 11-bit signed.
// Latency: 0 cycles (combinational). o_valid follows i_valid directly.
// No pipeline stage is added unless synthesis shows this path is critical.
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
    wire signed [10:0] s = $signed({3'b000, w8}) - $signed({3'b000, w0});
    wire signed [10:0] d = $signed({3'b000, w2}) - $signed({3'b000, w6});
    wire signed [10:0] a = $signed({3'b000, w5}) - $signed({3'b000, w3});
    wire signed [10:0] b = $signed({3'b000, w7}) - $signed({3'b000, w1});

    // *2 is a left shift. Keeping the result 11-bit signed avoids a 32-bit
    // expression and keeps the final range -1020..1020 representable.
    wire signed [10:0] a2 = {a[9:0], 1'b0};
    wire signed [10:0] b2 = {b[9:0], 1'b0};

    wire signed [10:0] gx = s + d + a2;
    wire signed [10:0] gy = s - d + b2;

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
