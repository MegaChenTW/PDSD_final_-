// ============================================================================
// Module : rgb_to_gray
// Owner  : Member A
// Spec   : docs/Edge_Detection_Design_Spec.md §4.3
// Note   : Gray = (77*R + 150*G + 29*B) >> 8, truncation (no rounding).
//          Sum needs at least 16 bits unsigned.
// Status : skeleton
// ============================================================================
`timescale 1ns / 1ps

module rgb_to_gray (
    input  wire        clk,
    input  wire        rst,
    input  wire        i_valid,
    input  wire [23:0] rgb_in,     // {R[7:0], G[7:0], B[7:0]}
    output reg         o_valid,
    output reg  [7:0]  gray_out
);

    // TODO(Member A): implement the arithmetic and the valid pipeline.
    // TODO(Member A): record the actual latency in Documentation/.

endmodule
