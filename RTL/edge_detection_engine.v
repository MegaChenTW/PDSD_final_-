// ============================================================================
// Module : edge_detection_engine
// Owner  : Member C
// Spec   : docs/Edge_Detection_Design_Spec.md §4.2, §4.7
// Note   : Official port order/names must follow the TA template. This file
//          is an integration skeleton only.
// Status : skeleton
// ============================================================================
`timescale 1ns / 1ps

module edge_detection_engine (
    input  wire        clk,
    input  wire        rst,
    input  wire        i_valid,
    input  wire [23:0] rgb_in,
    input  wire        mode,       // 0: mean, 1: median
    output reg  [7:0]  edge_x,
    output wire [7:0]  edge_y,
    output wire        o_valid
);

    // TODO(Member C): instantiate the pipeline below.
    //
    // rgb_to_gray
    //   -> window_generator (instance 1)
    //   -> mean_filter / median_filter
    //   -> mode mux (data and valid selected together)
    //   -> window_generator (instance 2)
    //   -> sobel
    //
    // TODO(Member C): drive edge_y / o_valid from the sobel output.

endmodule
