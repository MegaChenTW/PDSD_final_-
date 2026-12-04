// ============================================================================
// Module : window_generator
// Owner  : Member C
// Spec   : docs/Edge_Detection_Design_Spec.md §4.4
// Note   : Line buffer + 3x3 window + zero padding. Instantiated twice.
//          w0 w1 w2
//          w3 w4 w5      w4 is the centre pixel, w8 is bottom-right.
//          w6 w7 w8
//          Out-of-image positions output 0. Each instance owns its own state.
// Status : skeleton
// ============================================================================
`timescale 1ns / 1ps

module window_generator (
    input  wire       clk,
    input  wire       rst,
    input  wire       i_valid,
    input  wire [7:0] pixel_in,
    output reg        o_valid,
    output reg  [7:0] w0, w1, w2,
    output reg  [7:0] w3, w4, w5,
    output reg  [7:0] w6, w7, w8
);

    // TODO(Member C): line buffers, column/row counters, fill and flush.
    // TODO(Member C): 16,384 valid pixels in -> 16,384 valid windows out.
    // TODO(Member C): record the actual latency in Documentation/.

endmodule
