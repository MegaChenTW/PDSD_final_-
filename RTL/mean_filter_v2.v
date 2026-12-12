// Module : mean_filter
// Version: v2
// Approach: Carry-save sum with exact hybrid division by 9
// Selected: no (verified B1_2p75 candidate; explicit versioned entry point)
// Latency: 8 capture stages
// Owner  : Member B
// Source : docs/WG_PADDING_TIMING_DIAGNOSIS_REPORT.md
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

    // Six carry-save rows from the nine pixels.
    function [23:0] compress;
        input [11:0] a,b,c;
        begin
            compress = {((a & b) | ((a | b) & c)) << 1, a ^ b ^ c};
        end
    endfunction

    reg [23:0] a1,b1,c1;
    reg [23:0] a2,b2;
    reg [23:0] a3;
    always @(posedge clk) begin
        a1 <= compress({4'b0,w0},{4'b0,w1},{4'b0,w2});
        b1 <= compress({4'b0,w3},{4'b0,w4},{4'b0,w5});
        c1 <= compress({4'b0,w6},{4'b0,w7},{4'b0,w8});
        a2 <= compress(a1[23:12],a1[11:0],b1[23:12]);
        b2 <= compress(b1[11:0],c1[23:12],c1[11:0]);
        a3 <= compress(a2[23:12],a2[11:0],b2[23:12]);
    end
    reg [11:0] last_row3;
    always @(posedge clk) last_row3 <= b2[11:0];

    // Resolve the carry-save sum in three independent four-bit blocks.
    wire [23:0] a4 = compress(a3[23:12],a3[11:0],last_row3);
    wire [11:0] x4 = a4[23:12], y4 = a4[11:0];
    reg [4:0] block0,block1,block2;
    always @(posedge clk) begin
        block0 <= {1'b0,x4[3:0]}   + {1'b0,y4[3:0]};
        block1 <= {1'b0,x4[7:4]}   + {1'b0,y4[7:4]};
        block2 <= {1'b0,x4[11:8]}  + {1'b0,y4[11:8]};
    end
    wire carry1 = block0[4];
    wire carry2 = block1[4] | ((&block1[3:0]) & carry1);
    wire [3:0] sum1 = block1[3:0] + carry1;
    wire [3:0] sum2 = block2[3:0] + carry2;
    reg [11:0] sum_q;
    always @(posedge clk) sum_q <= {sum2,sum1,block0[3:0]};
    function [11:0] upper;
        input [5:0] index;
        begin
            case (index)
                6'd0: upper = {8'd0,4'd0};
                6'd1: upper = {8'd7,4'd1};
                6'd2: upper = {8'd14,4'd2};
                6'd3: upper = {8'd21,4'd3};
                6'd4: upper = {8'd28,4'd4};
                6'd5: upper = {8'd35,4'd5};
                6'd6: upper = {8'd42,4'd6};
                6'd7: upper = {8'd49,4'd7};
                6'd8: upper = {8'd56,4'd8};
                6'd9: upper = {8'd64,4'd0};
                6'd10: upper = {8'd71,4'd1};
                6'd11: upper = {8'd78,4'd2};
                6'd12: upper = {8'd85,4'd3};
                6'd13: upper = {8'd92,4'd4};
                6'd14: upper = {8'd99,4'd5};
                6'd15: upper = {8'd106,4'd6};
                6'd16: upper = {8'd113,4'd7};
                6'd17: upper = {8'd120,4'd8};
                6'd18: upper = {8'd128,4'd0};
                6'd19: upper = {8'd135,4'd1};
                6'd20: upper = {8'd142,4'd2};
                6'd21: upper = {8'd149,4'd3};
                6'd22: upper = {8'd156,4'd4};
                6'd23: upper = {8'd163,4'd5};
                6'd24: upper = {8'd170,4'd6};
                6'd25: upper = {8'd177,4'd7};
                6'd26: upper = {8'd184,4'd8};
                6'd27: upper = {8'd192,4'd0};
                6'd28: upper = {8'd199,4'd1};
                6'd29: upper = {8'd206,4'd2};
                6'd30: upper = {8'd213,4'd3};
                6'd31: upper = {8'd220,4'd4};
                6'd32: upper = {8'd227,4'd5};
                6'd33: upper = {8'd234,4'd6};
                6'd34: upper = {8'd241,4'd7};
                6'd35: upper = {8'd248,4'd8};
                default: upper = 0;
            endcase
        end
    endfunction
    function [11:0] lower;
        input [5:0] index;
        begin
            case (index)
                6'd0: lower = {8'd0,4'd0};
                6'd1: lower = {8'd0,4'd1};
                6'd2: lower = {8'd0,4'd2};
                6'd3: lower = {8'd0,4'd3};
                6'd4: lower = {8'd0,4'd4};
                6'd5: lower = {8'd0,4'd5};
                6'd6: lower = {8'd0,4'd6};
                6'd7: lower = {8'd0,4'd7};
                6'd8: lower = {8'd0,4'd8};
                6'd9: lower = {8'd1,4'd0};
                6'd10: lower = {8'd1,4'd1};
                6'd11: lower = {8'd1,4'd2};
                6'd12: lower = {8'd1,4'd3};
                6'd13: lower = {8'd1,4'd4};
                6'd14: lower = {8'd1,4'd5};
                6'd15: lower = {8'd1,4'd6};
                6'd16: lower = {8'd1,4'd7};
                6'd17: lower = {8'd1,4'd8};
                6'd18: lower = {8'd2,4'd0};
                6'd19: lower = {8'd2,4'd1};
                6'd20: lower = {8'd2,4'd2};
                6'd21: lower = {8'd2,4'd3};
                6'd22: lower = {8'd2,4'd4};
                6'd23: lower = {8'd2,4'd5};
                6'd24: lower = {8'd2,4'd6};
                6'd25: lower = {8'd2,4'd7};
                6'd26: lower = {8'd2,4'd8};
                6'd27: lower = {8'd3,4'd0};
                6'd28: lower = {8'd3,4'd1};
                6'd29: lower = {8'd3,4'd2};
                6'd30: lower = {8'd3,4'd3};
                6'd31: lower = {8'd3,4'd4};
                6'd32: lower = {8'd3,4'd5};
                6'd33: lower = {8'd3,4'd6};
                6'd34: lower = {8'd3,4'd7};
                6'd35: lower = {8'd3,4'd8};
                6'd36: lower = {8'd4,4'd0};
                6'd37: lower = {8'd4,4'd1};
                6'd38: lower = {8'd4,4'd2};
                6'd39: lower = {8'd4,4'd3};
                6'd40: lower = {8'd4,4'd4};
                6'd41: lower = {8'd4,4'd5};
                6'd42: lower = {8'd4,4'd6};
                6'd43: lower = {8'd4,4'd7};
                6'd44: lower = {8'd4,4'd8};
                6'd45: lower = {8'd5,4'd0};
                6'd46: lower = {8'd5,4'd1};
                6'd47: lower = {8'd5,4'd2};
                6'd48: lower = {8'd5,4'd3};
                6'd49: lower = {8'd5,4'd4};
                6'd50: lower = {8'd5,4'd5};
                6'd51: lower = {8'd5,4'd6};
                6'd52: lower = {8'd5,4'd7};
                6'd53: lower = {8'd5,4'd8};
                6'd54: lower = {8'd6,4'd0};
                6'd55: lower = {8'd6,4'd1};
                6'd56: lower = {8'd6,4'd2};
                6'd57: lower = {8'd6,4'd3};
                6'd58: lower = {8'd6,4'd4};
                6'd59: lower = {8'd6,4'd5};
                6'd60: lower = {8'd6,4'd6};
                6'd61: lower = {8'd6,4'd7};
                6'd62: lower = {8'd6,4'd8};
                6'd63: lower = {8'd7,4'd0};
                default: lower = 0;
            endcase
        end
    endfunction

    // S=64H+L. Divide each term exactly and correct once for the residues.
    reg [11:0] hi_q,lo_q;
    reg [7:0] partial_q;
    reg correction_q;
    always @(posedge clk) begin
        hi_q <= upper(sum_q[11:6]);
        lo_q <= lower(sum_q[5:0]);
        partial_q <= hi_q[11:4] + lo_q[11:4];
        correction_q <= ({1'b0,hi_q[3:0]} + {1'b0,lo_q[3:0]}) >= 5'd9;
        pixel_out <= partial_q + correction_q;
    end
    reg [6:0] valid_pipe;
    always @(posedge clk or posedge rst) begin
        if (rst) begin valid_pipe <= 0; o_valid <= 0; end
        else begin valid_pipe <= {valid_pipe[5:0], i_valid}; o_valid <= valid_pipe[6]; end
    end
endmodule
