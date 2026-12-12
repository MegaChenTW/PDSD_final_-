// Module : rgb_to_gray
// Version: v4
// Approach: RGB CSA; exact 77R + 150G + 29B, truncate bits [15:8]
// Selected: no (verified B1_2p75 candidate; explicit versioned entry point)
// Latency: 7 capture stages
// Owner  : Member A
// Source : docs/WG_PADDING_TIMING_DIAGNOSIS_REPORT.md
`timescale 1ns / 1ps

module rgb_to_gray (
    input  wire        clk,
    input  wire        rst,
    input  wire        i_valid,
    input  wire [23:0] rgb_in,
    output reg         o_valid,
    output reg  [7:0]  gray_out
);

    wire [15:0] r = {8'b0,rgb_in[23:16]};
    wire [15:0] g = {8'b0,rgb_in[15:8]};
    wire [15:0] b = {8'b0,rgb_in[7:0]};

    function [31:0] rgb_csa;
        input [15:0] a,b,c;
        begin rgb_csa = {((a & b) | ((a | b) & c)) << 1,a ^ b ^ c}; end
    endfunction
    reg [31:0] rgb_c0_0;
    always @(posedge clk) rgb_c0_0 <= rgb_csa(r<<6,r<<3,r<<2);
    reg [31:0] rgb_c0_3;
    always @(posedge clk) rgb_c0_3 <= rgb_csa(r,g<<7,g<<4);
    reg [31:0] rgb_c0_6;
    always @(posedge clk) rgb_c0_6 <= rgb_csa(g<<2,g<<1,b<<4);
    reg [31:0] rgb_c0_9;
    always @(posedge clk) rgb_c0_9 <= rgb_csa(b<<3,b<<2,b);
    reg [31:0] rgb_c1_0;
    always @(posedge clk) rgb_c1_0 <= rgb_csa(rgb_c0_0[31:16],rgb_c0_0[15:0],rgb_c0_3[31:16]);
    reg [31:0] rgb_c1_3;
    always @(posedge clk) rgb_c1_3 <= rgb_csa(rgb_c0_3[15:0],rgb_c0_6[31:16],rgb_c0_6[15:0]);
    reg [15:0] rgb_f1_6;
    always @(posedge clk) rgb_f1_6 <= rgb_c0_9[31:16];
    reg [15:0] rgb_f1_7;
    always @(posedge clk) rgb_f1_7 <= rgb_c0_9[15:0];
    reg [31:0] rgb_c2_0;
    always @(posedge clk) rgb_c2_0 <= rgb_csa(rgb_c1_0[31:16],rgb_c1_0[15:0],rgb_c1_3[31:16]);
    reg [31:0] rgb_c2_3;
    always @(posedge clk) rgb_c2_3 <= rgb_csa(rgb_c1_3[15:0],rgb_f1_6,rgb_f1_7);
    reg [31:0] rgb_c3_0;
    always @(posedge clk) rgb_c3_0 <= rgb_csa(rgb_c2_0[31:16],rgb_c2_0[15:0],rgb_c2_3[31:16]);
    reg [15:0] rgb_f3_3;
    always @(posedge clk) rgb_f3_3 <= rgb_c2_3[15:0];
    reg [31:0] rgb_c4_0;
    always @(posedge clk) rgb_c4_0 <= rgb_csa(rgb_c3_0[31:16],rgb_c3_0[15:0],rgb_f3_3);
    wire [15:0] rgb_a = rgb_c4_0[31:16], rgb_b = rgb_c4_0[15:0];
    reg [4:0] rgb_blk0;
    always @(posedge clk) rgb_blk0 <= {1'b0,rgb_a[3:0]} + {1'b0,rgb_b[3:0]};
    reg [4:0] rgb_blk1;
    always @(posedge clk) rgb_blk1 <= {1'b0,rgb_a[7:4]} + {1'b0,rgb_b[7:4]};
    reg [4:0] rgb_blk2;
    always @(posedge clk) rgb_blk2 <= {1'b0,rgb_a[11:8]} + {1'b0,rgb_b[11:8]};
    reg [4:0] rgb_blk3;
    always @(posedge clk) rgb_blk3 <= {1'b0,rgb_a[15:12]} + {1'b0,rgb_b[15:12]};
    wire rgb_carry_0 = rgb_blk0[4] | ((&rgb_blk0[3:0]) & 1'b0);
    wire rgb_carry_1 = rgb_blk1[4] | ((&rgb_blk1[3:0]) & rgb_carry_0);
    wire rgb_carry_2 = rgb_blk2[4] | ((&rgb_blk2[3:0]) & rgb_carry_1);
    wire [3:0] rgb_sum_0 = rgb_blk0[3:0] + 1'b0;
    wire [3:0] rgb_sum_1 = rgb_blk1[3:0] + rgb_carry_0;
    wire [3:0] rgb_sum_2 = rgb_blk2[3:0] + rgb_carry_1;
    wire [3:0] rgb_sum_3 = rgb_blk3[3:0] + rgb_carry_2;
    wire [15:0] rgb_value = {rgb_sum_3,rgb_sum_2,rgb_sum_1,rgb_sum_0};
    always @(posedge clk) gray_out <= rgb_value[15:8];

    reg [5:0] valid_pipe;
    always @(posedge clk or posedge rst) begin
        if (rst) begin valid_pipe <= 0; o_valid <= 0; end
        else begin valid_pipe <= {valid_pipe[4:0],i_valid}; o_valid <= valid_pipe[5]; end
    end
endmodule
