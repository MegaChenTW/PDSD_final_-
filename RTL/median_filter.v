// ============================================================================
// Module : median_filter
// Owner  : Member B
// Spec   : docs/Edge_Detection_Design_Spec.md §4.6
// Note   : Fifth smallest of the nine unsigned pixels, duplicates and
//          zero padding included.
// Status : skeleton
// ============================================================================
`timescale 1ns / 1ps

module median_filter (
    input  wire       clk,
    input  wire       rst,
    input  wire       i_valid,
    input  wire [7:0] w0, w1, w2,
    input  wire [7:0] w3, w4, w5,
    input  wire [7:0] w6, w7, w8,
    output reg        o_valid,
    output reg  [7:0] pixel_out
);

    // TODO(Member B): implement the 9-input median network.
    // TODO(Member B): document the actual latency.

endmodule
