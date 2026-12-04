// ============================================================================
// Module : sobel
// Owner  : Member A
// Spec   : docs/Edge_Detection_Design_Spec.md §4.8
// Note   : Gx = -w0 + w2 - 2*w3 + 2*w5 - w6 + w8
//          Gy = -w0 - 2*w1 - w2 + w6 + 2*w7 + w8
//          edge = 255 iff |G| > 128, else 0. |G| == 128 outputs 0.
//          Gx/Gy need at least 11-bit signed.
// Status : skeleton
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

    // TODO(Member A): sign-extend the window pixels before summing.
    // TODO(Member A): pipeline edge_x / edge_y together with o_valid.

endmodule
