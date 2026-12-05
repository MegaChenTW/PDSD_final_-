// ============================================================================
// Module : rgb_to_gray
// Owner  : Member A
// Spec   : docs/Edge_Detection_Design_Spec.md §4.3
//
// Gray = (77*R + 150*G + 29*B) >> 8, truncation (no rounding).
// Max sum = 255 * (77 + 150 + 29) = 65280, so 16 bits is enough.
//
// Latency: 0 cycles (combinational). o_valid follows i_valid directly.
// A pipeline stage is intentionally NOT added; the system critical path is
// expected to be in the window/filter stages. Add a register only if the
// integrated synthesis proves this path is critical.
// ============================================================================
`timescale 1ns / 1ps

module rgb_to_gray (
    input  wire        clk,
    input  wire        rst,
    input  wire        i_valid,
    input  wire [23:0] rgb_in,     // {R[7:0], G[7:0], B[7:0]}
    output wire        o_valid,
    output wire [7:0]  gray_out
);

    // clk/rst are part of the fixed module interface but are unused while this
    // module is combinational. They become live if a pipeline stage is added.
    wire [7:0] r = rgb_in[23:16];
    wire [7:0] g = rgb_in[15:8];
    wire [7:0] b = rgb_in[7:0];

    // Sized constants keep the arithmetic at 16 bits. Unsized constants would
    // default to 32 bits and make the shift-add network unnecessarily wide.
    wire [15:0] sum = (16'd77 * r) + (16'd150 * g) + (16'd29 * b);

    assign gray_out = sum[15:8];   // >> 8, no rounding
    assign o_valid  = i_valid;

endmodule
