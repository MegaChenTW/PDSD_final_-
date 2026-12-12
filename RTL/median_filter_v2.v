// Module : median_filter
// Version: v2
// Approach: Column sort3, parallel cross-column reduction, final median3
// Selected: no (verified B1_2p75 candidate; explicit versioned entry point)
// Latency: 3 capture stages
// Owner  : Member B
// Source : docs/WG_PADDING_TIMING_DIAGNOSIS_REPORT.md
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

    function [2:0] compare3;
        input [7:0] a,b,c;
        begin compare3 = {(a<=b),(a<=c),(b<=c)}; end
    endfunction
    function [23:0] select3;
        input [7:0] a,b,c;
        input [2:0] cmp;
        reg ab,ac,bc;
        reg [7:0] low,mid,high;
        begin
            {ab,ac,bc} = cmp;
            low = ({8{ab & ac}} & a) | ({8{~ab & bc}} & b) |
                  ({8{~ac & ~bc}} & c);
            mid = ({8{ab ^ ac}} & a) | ({8{~(ab ^ bc)}} & b) |
                  ({8{ac ^ bc}} & c);
            high = ({8{~ab & ~ac}} & a) | ({8{ab & ~bc}} & b) |
                   ({8{ac & bc}} & c);
            select3 = {low,mid,high};
        end
    endfunction
    function [23:0] sorted3;
        input [7:0] a,b,c;
        begin sorted3 = select3(a,b,c,compare3(a,b,c)); end
    endfunction
    reg [23:0] col0;
    always @(posedge clk) col0 <= sorted3(w0,w3,w6);
    reg [23:0] col1;
    always @(posedge clk) col1 <= sorted3(w1,w4,w7);
    reg [23:0] col2;
    always @(posedge clk) col2 <= sorted3(w2,w5,w8);
    wire [23:0] l_rank = sorted3(col0[23:16],col1[23:16],col2[23:16]);
    reg [7:0] l_q;
    always @(posedge clk) l_q <= l_rank[7:0];
    wire [23:0] m_rank = sorted3(col0[15:8],col1[15:8],col2[15:8]);
    reg [7:0] m_q;
    always @(posedge clk) m_q <= m_rank[15:8];
    wire [23:0] h_rank = sorted3(col0[7:0],col1[7:0],col2[7:0]);
    reg [7:0] h_q;
    always @(posedge clk) h_q <= h_rank[23:16];

    wire [23:0] answer = sorted3(l_q,m_q,h_q);
    always @(posedge clk) pixel_out <= answer[15:8];
    reg [1:0] valid_pipe;
    always @(posedge clk or posedge rst) begin
        if (rst) begin valid_pipe <= 0; o_valid <= 0; end
        else begin valid_pipe <= {valid_pipe[0:0], i_valid}; o_valid <= valid_pipe[1]; end
    end
endmodule
