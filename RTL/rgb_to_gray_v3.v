// ============================================================================
// Module : rgb_to_gray_v3  (file-level variant; module name stays rgb_to_gray)
// Version: v3
// Approach: 4-stage pipeline with 77*rg split into partial sums.
// Not selected: larger area than v1; kept as a timing option.
// Owner  : Member A
// Spec   : docs/Edge_Detection_Design_Spec.md §4.3
//
// 4-stage pipeline for an aggressive clock target:
//   S1: R+2G, 29*B, 4G
//   S2: 64*(R+2G) + 8*(R+2G)  and  4*(R+2G) + (R+2G)
//   S3: partial sums + 29*B - 4G
//   S4: truncate / output register
//
// Splitting 77*(R+2G) removes the 77 constant multiplier from one stage.
// Area is larger than v2 because of the extra pipeline registers.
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

    // Stage 2: split 77*rg into two partial sums.
    reg [15:0] p_a_s2;   // 64*rg + 8*rg
    reg [15:0] p_b_s2;   // 4*rg + rg
    reg [15:0] p29_s2, g4_s2;
    reg        v2;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            p_a_s2 <= 16'd0;
            p_b_s2 <= 16'd0;
            p29_s2 <= 16'd0;
            g4_s2  <= 16'd0;
            v2     <= 1'b0;
        end else begin
            p_a_s2 <= (rg_s1 << 6) + (rg_s1 << 3);
            p_b_s2 <= (rg_s1 << 2) + rg_s1;
            p29_s2 <= p29_s1;
            g4_s2  <= g4_s1;
            v2     <= v1;
        end
    end

    // Stage 3: combine partials.
    reg [16:0] sum_s3;
    reg        v3;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            sum_s3 <= 17'd0;
            v3     <= 1'b0;
        end else begin
            sum_s3 <= {1'b0, p_a_s2} + {1'b0, p_b_s2}
                    + {1'b0, p29_s2} - {1'b0, g4_s2};
            v3     <= v2;
        end
    end

    // Stage 4
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            gray_out <= 8'd0;
            o_valid  <= 1'b0;
        end else begin
            gray_out <= sum_s3[15:8];
            o_valid  <= v3;
        end
    end

endmodule
