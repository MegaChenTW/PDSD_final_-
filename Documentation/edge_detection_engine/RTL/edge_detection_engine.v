`timescale 1ns/1ps

// Edge Detection Engine, 128x128.
// One RGB pixel per clock while i_valid is high:
//   rgb_in[23:16] = R, rgb_in[15:8] = G, rgb_in[7:0] = B.
// Flow: grayscale -> 3x3 window -> mean or median -> 3x3 window -> Sobel.
// mode 0: 3x3 mean, integer divide by 9.
// mode 1: 3x3 median, the 5th value after sorting nine pixels.
// threshold of Sobel is 128.
// Pixels outside the image are 0. edge is 255 when |G| > threshold, else 0.
module edge_detection_engine (
    input  wire        clk,
    input  wire        rst,            // active-high, asynchronous
    input  wire [23:0] rgb_in,         // [23:16] R, [15:8] G, [7:0] B
    input  wire        i_valid,        // rgb_in is a pixel this cycle
    input  wire        mode,           // 0: mean operation, 1: median operation
    output reg  [7:0]  edge_x,         // 255 or 0
    output reg  [7:0]  edge_y,         // 255 or 0
    output reg         o_valid
);

    
endmodule
