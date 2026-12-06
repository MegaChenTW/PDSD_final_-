// ============================================================================
// Module : rgb_to_gray_v2  (file-level variant; module name stays rgb_to_gray)
// Version: v2
// Approach: 3-stage pipeline (S1 R+2G/29B/4G, S2 77*rg, S3 sum).
// Not selected: larger area than v1; kept as a timing option.
// Owner  : Member A
// Spec   : docs/Edge_Detection_Design_Spec.md §4.3
//
// 3-stage pipeline for a 5 ns target:
//   S1: R+2G, 29*B, 4G
//   S2: 77*(R+2G)
//   S3: sum and truncate
//
// Uses the reduced form 77R + 150G = 77(R+2G) - 4G, not the direct
// 77R+150G+29B form. Latency is documented by tb_rgb_to_gray_pipe.
// ============================================================================
`timescale 1ns / 1ps

module rgb_to_gray (
    input  wire        clk,
    input  wire        rst,
    input  wire        i_valid,
    input  wire [23:0] rgb_in,
    output reg         o_valid,
    output reg  [7:0]  gray_out
);

    wire [7:0] r = rgb_in[23:16];
    wire [7:0] g = rgb_in[15:8];
    wire [7:0] b = rgb_in[7:0];

    // Stage 1
    reg [9:0]  rg_s1;
    reg [15:0] p29_s1, g4_s1;
    reg        v1;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            rg_s1  <= 10'd0;
            p29_s1 <= 16'd0;
            g4_s1  <= 16'd0;
            v1     <= 1'b0;
        end else begin
            rg_s1  <= {2'b00, r} + {1'b0, g, 1'b0};
            p29_s1 <= 16'd29 * b;
            g4_s1  <= {4'd0, g, 2'b00};
            v1     <= i_valid;
        end
    end

    // Stage 2
    reg [15:0] p77_s2, p29_s2, g4_s2;
    reg        v2;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            p77_s2 <= 16'd0;
            p29_s2 <= 16'd0;
            g4_s2  <= 16'd0;
            v2     <= 1'b0;
        end else begin
            p77_s2 <= 16'd77 * rg_s1;
            p29_s2 <= p29_s1;
            g4_s2  <= g4_s1;
            v2     <= v1;
        end
    end

    // Stage 3
    wire [16:0] sum_s3 = {1'b0, p77_s2} + {1'b0, p29_s2} - {1'b0, g4_s2};

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            gray_out <= 8'd0;
            o_valid  <= 1'b0;
        end else begin
            gray_out <= sum_s3[15:8];
            o_valid  <= v2;
        end
    end

endmodule
