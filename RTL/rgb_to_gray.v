// ============================================================================
// Module : rgb_to_gray
// Version: v1
// Approach: combinational reduced 77*(R+2G)-4G+29B; 0-cycle latency.
// Selected: yes (smallest area; 2415 @10 ns, 8.37 ns).
// Owner  : Member A
// Spec   : docs/Edge_Detection_Design_Spec.md §4.3
//
// Gray = (77*R + 150*G + 29*B) >> 8, truncation (no rounding).
// Max sum = 255 * (77 + 150 + 29) = 65280, so 16 bits is enough for the result.
//
// Area optimisation:
//   77R + 150G = 77*(R + 2G) - 4G
// so the datapath needs constant multipliers 77 and 29 instead of 77 and 150.
// DC synthesis (tsmc13 slow, 20 ns) gives 2415 vs 2807 cell area, at the cost
// of about +1 ns on this path. The direct 77/150 form remains the fallback if
// integrated synthesis ever shows this module on the system critical path.
//
// Latency: 0 cycles (combinational). o_valid follows i_valid directly.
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

    // R + 2G: max 255 + 510 = 765, fits in 10 bits.
    wire [9:0] rg = {2'b00, r} + {1'b0, g, 1'b0};

    // Sized constants keep the arithmetic at 16 bits. Unsized constants would
    // default to 32 bits and make the shift-add network unnecessarily wide.
    wire [15:0] p77 = 16'd77 * rg;
    wire [15:0] p29 = 16'd29 * b;
    wire [15:0] g4  = {4'd0, g, 2'b00};       // 4G, max 1020

    // 17 bits keep the intermediate p77 + p29 (max 66300) from wrapping.
    wire [16:0] sum = {1'b0, p77} + {1'b0, p29} - {1'b0, g4};

    assign gray_out = sum[15:8];   // >> 8, no rounding
    assign o_valid  = i_valid;

endmodule
