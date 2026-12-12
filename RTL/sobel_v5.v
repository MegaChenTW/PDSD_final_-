// Module : sobel
// Version: v5
// Approach: Compact Sobel CSA with signed threshold in the final stage
// Selected: no (verified B1_2p75 candidate; explicit versioned entry point)
// Latency: 6 capture stages
// Owner  : Member A
// Source : docs/WG_PADDING_TIMING_DIAGNOSIS_REPORT.md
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
    wire [10:0] p0 = {3'b0,w0};
    wire [10:0] p1 = {3'b0,w1};
    wire [10:0] p2 = {3'b0,w2};
    wire [10:0] p3 = {3'b0,w3};
    wire [10:0] p4 = {3'b0,w4};
    wire [10:0] p5 = {3'b0,w5};
    wire [10:0] p6 = {3'b0,w6};
    wire [10:0] p7 = {3'b0,w7};
    wire [10:0] p8 = {3'b0,w8};

    function [21:0] gx_csa;
        input [10:0] a,b,c;
        begin gx_csa = {((a & b) | ((a | b) & c)) << 1,a ^ b ^ c}; end
    endfunction
    reg [21:0] gx_c0_0;
    always @(posedge clk) gx_c0_0 <= gx_csa(p2,p5<<1,p8);
    reg [21:0] gx_c0_3;
    always @(posedge clk) gx_c0_3 <= gx_csa(~p0,~(p3<<1),~p6);
    reg [10:0] gx_f0_6;
    always @(posedge clk) gx_f0_6 <= 11'd3;
    reg [21:0] gx_c1_0;
    always @(posedge clk) gx_c1_0 <= gx_csa(gx_c0_0[21:11],gx_c0_0[10:0],gx_c0_3[21:11]);
    reg [10:0] gx_f1_3;
    always @(posedge clk) gx_f1_3 <= gx_c0_3[10:0];
    reg [10:0] gx_f1_4;
    always @(posedge clk) gx_f1_4 <= gx_f0_6;
    reg [21:0] gx_c2_0;
    always @(posedge clk) gx_c2_0 <= gx_csa(gx_c1_0[21:11],gx_c1_0[10:0],gx_f1_3);
    reg [10:0] gx_f2_3;
    always @(posedge clk) gx_f2_3 <= gx_f1_4;
    reg [21:0] gx_c3_0;
    always @(posedge clk) gx_c3_0 <= gx_csa(gx_c2_0[21:11],gx_c2_0[10:0],gx_f2_3);
    wire [10:0] gx_a = gx_c3_0[21:11], gx_b = gx_c3_0[10:0];
    reg [4:0] gx_blk0;
    always @(posedge clk) gx_blk0 <= {1'b0,gx_a[3:0]} + {1'b0,gx_b[3:0]};
    reg [4:0] gx_blk1;
    always @(posedge clk) gx_blk1 <= {1'b0,gx_a[7:4]} + {1'b0,gx_b[7:4]};
    reg [3:0] gx_blk2;
    always @(posedge clk) gx_blk2 <= {1'b0,gx_a[10:8]} + {1'b0,gx_b[10:8]};
    wire gx_carry_0 = gx_blk0[4] | ((&gx_blk0[3:0]) & 1'b0);
    wire gx_carry_1 = gx_blk1[4] | ((&gx_blk1[3:0]) & gx_carry_0);
    wire [3:0] gx_sum_0 = gx_blk0[3:0] + 1'b0;
    wire [3:0] gx_sum_1 = gx_blk1[3:0] + gx_carry_0;
    wire [2:0] gx_sum_2 = gx_blk2[2:0] + gx_carry_1;
    wire [10:0] gx_value = {gx_sum_2,gx_sum_1,gx_sum_0};

    function [21:0] gy_csa;
        input [10:0] a,b,c;
        begin gy_csa = {((a & b) | ((a | b) & c)) << 1,a ^ b ^ c}; end
    endfunction
    reg [21:0] gy_c0_0;
    always @(posedge clk) gy_c0_0 <= gy_csa(p6,p7<<1,p8);
    reg [21:0] gy_c0_3;
    always @(posedge clk) gy_c0_3 <= gy_csa(~p0,~(p1<<1),~p2);
    reg [10:0] gy_f0_6;
    always @(posedge clk) gy_f0_6 <= 11'd3;
    reg [21:0] gy_c1_0;
    always @(posedge clk) gy_c1_0 <= gy_csa(gy_c0_0[21:11],gy_c0_0[10:0],gy_c0_3[21:11]);
    reg [10:0] gy_f1_3;
    always @(posedge clk) gy_f1_3 <= gy_c0_3[10:0];
    reg [10:0] gy_f1_4;
    always @(posedge clk) gy_f1_4 <= gy_f0_6;
    reg [21:0] gy_c2_0;
    always @(posedge clk) gy_c2_0 <= gy_csa(gy_c1_0[21:11],gy_c1_0[10:0],gy_f1_3);
    reg [10:0] gy_f2_3;
    always @(posedge clk) gy_f2_3 <= gy_f1_4;
    reg [21:0] gy_c3_0;
    always @(posedge clk) gy_c3_0 <= gy_csa(gy_c2_0[21:11],gy_c2_0[10:0],gy_f2_3);
    wire [10:0] gy_a = gy_c3_0[21:11], gy_b = gy_c3_0[10:0];
    reg [4:0] gy_blk0;
    always @(posedge clk) gy_blk0 <= {1'b0,gy_a[3:0]} + {1'b0,gy_b[3:0]};
    reg [4:0] gy_blk1;
    always @(posedge clk) gy_blk1 <= {1'b0,gy_a[7:4]} + {1'b0,gy_b[7:4]};
    reg [3:0] gy_blk2;
    always @(posedge clk) gy_blk2 <= {1'b0,gy_a[10:8]} + {1'b0,gy_b[10:8]};
    wire gy_carry_0 = gy_blk0[4] | ((&gy_blk0[3:0]) & 1'b0);
    wire gy_carry_1 = gy_blk1[4] | ((&gy_blk1[3:0]) & gy_carry_0);
    wire [3:0] gy_sum_0 = gy_blk0[3:0] + 1'b0;
    wire [3:0] gy_sum_1 = gy_blk1[3:0] + gy_carry_0;
    wire [2:0] gy_sum_2 = gy_blk2[2:0] + gy_carry_1;
    wire [10:0] gy_value = {gy_sum_2,gy_sum_1,gy_sum_0};

    function above_threshold;
        input [10:0] g;
        begin
            above_threshold = g[10] ? !(&g[9:7]) :
                              ((|g[9:8]) | (g[7] & (|g[6:0])));
        end
    endfunction

    always @(posedge clk) begin
        edge_x <= {8{above_threshold(gx_value)}};
        edge_y <= {8{above_threshold(gy_value)}};
    end

    reg [4:0] valid_pipe;
    always @(posedge clk or posedge rst) begin
        if (rst) begin valid_pipe <= 0; o_valid <= 0; end
        else begin valid_pipe <= {valid_pipe[3:0],i_valid}; o_valid <= valid_pipe[4]; end
    end
endmodule
