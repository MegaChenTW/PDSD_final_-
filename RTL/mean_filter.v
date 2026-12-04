// ============================================================================
// Module : mean_filter
// Owner  : Member B
// Spec   : docs/Edge_Detection_Design_Spec.md §4.5
// Note   : (w0 + ... + w8) / 9, integer division, remainder dropped.
//          Sum max = 2295, needs at least 12 bits unsigned.
// Status : skeleton
// ============================================================================
`timescale 1ns / 1ps

module mean_filter (
    input  wire       clk,
    input  wire       rst,
    input  wire       i_valid,
    input  wire [7:0] w0, w1, w2,
    input  wire [7:0] w3, w4, w5,
    input  wire [7:0] w6, w7, w8,
    output reg        o_valid,
    output reg  [7:0] pixel_out
);

    // TODO(Member B): implement the sum and divide-by-9.
    // TODO(Member B): document the actual latency.

endmodule
