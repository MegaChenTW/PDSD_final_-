// ============================================================================
// Module : median_filter
// Owner  : Member B
// Spec   : docs/Edge_Detection_Design_Spec.md §4.6
// Note   : Fifth smallest of the nine unsigned pixels, duplicates and
//          zero padding included.
// Status : skeleton
// ============================================================================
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

    // TODO(Member B): implement the 9-input median network.
    // TODO(Member B): document the actual latency.
   // Three parallel comparisons give a stable order (a, b, c on ties).
    // Return {minimum, median, maximum}.
    function [23:0] sort3;
        input [7:0] a, b, c;
        reg ab, ac, bc;
        reg a_low, b_low, c_low;
        reg a_high, b_high, c_high;
        reg [7:0] low_value, mid_value, high_value;
        begin
            ab = (a <= b);
            ac = (a <= c);
            bc = (b <= c);

            a_low = ab & ac;
            b_low = ~ab & bc;
            c_low = ~ac & ~bc;
            a_high = ~ab & ~ac;
            b_high = ab & ~bc;
            c_high = ac & bc;

            low_value = ({8{a_low}} & a) | ({8{b_low}} & b) |
                        ({8{c_low}} & c);
            mid_value = ({8{ab ^ ac}} & a) | ({8{~(ab ^ bc)}} & b) |
                        ({8{ac ^ bc}} & c);
            high_value = ({8{a_high}} & a) | ({8{b_high}} & b) |
                         ({8{c_high}} & c);
            sort3 = {low_value, mid_value, high_value};
        end
    endfunction

    function [7:0] min2;
        input [7:0] a, b;
        begin
            min2 = (a <= b) ? a : b;
        end
    endfunction

    function [7:0] max2;
        input [7:0] a, b;
        begin
            max2 = (a <= b) ? b : a;
        end
    endfunction

    // Select only the median when the other two ranks are unused.
    function [7:0] median3;
        input [7:0] a, b, c;
        reg ab, ac, bc;
        begin
            ab = (a <= b);
            ac = (a <= c);
            bc = (b <= c);
            median3 = ({8{ab ^ ac}} & a) | ({8{~(ab ^ bc)}} & b) |
                      ({8{ac ^ bc}} & c);
        end
    endfunction

    wire [23:0] col0 = sort3(w0, w3, w6);
    wire [23:0] col1 = sort3(w1, w4, w7);
    wire [23:0] col2 = sort3(w2, w5, w8);

    wire [7:0] max_low =
        max2(max2(col0[23:16], col1[23:16]), col2[23:16]);
    wire [7:0] med_mid =
        median3(col0[15:8], col1[15:8], col2[15:8]);
    wire [7:0] min_high =
        min2(min2(col0[7:0], col1[7:0]), col2[7:0]);

    reg [7:0] max_low_q, med_mid_q, min_high_q;
    reg valid_q;

    // Data is meaningful only when the corresponding valid bit is high.
    always @(posedge clk) begin
        max_low_q <= max_low;
        med_mid_q <= med_mid;
        min_high_q <= min_high;
        pixel_out <= median3(max_low_q, med_mid_q, min_high_q);
    end

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            valid_q <= 1'b0;
            o_valid <= 1'b0;
        end else begin
            valid_q <= i_valid;
            o_valid <= valid_q;
        end
    end
endmodule
