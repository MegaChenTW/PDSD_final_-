// ============================================================================
// Module : mean_filter
// Owner  : Member B
// Spec   : docs/Edge_Detection_Design_Spec.md §4.5
// Note   : (w0 + ... + w8) / 9, integer division, remainder dropped.
//          Sum max = 2295, needs at least 12 bits unsigned.
// Status : skeleton
// ============================================================================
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
   // Dadda tree. Sum stays in its column, carry goes one column left.
    // Reduce each bit column to at most 6 bits.
    wire sum_0 = w0[0] ^ w1[0] ^ w2[0];
    wire carry_0 = (w0[0] & w1[0]) | ((w0[0] | w1[0]) & w2[0]);
    wire sum_1 = w3[0] ^ w4[0];
    wire carry_1 = w3[0] & w4[0];
    wire sum_2 = w0[1] ^ w1[1] ^ w2[1];
    wire carry_2 = (w0[1] & w1[1]) | ((w0[1] | w1[1]) & w2[1]);
    wire sum_3 = w3[1] ^ w4[1] ^ w5[1];
    wire carry_3 = (w3[1] & w4[1]) | ((w3[1] | w4[1]) & w5[1]);
    wire sum_4 = w6[1] ^ w7[1];
    wire carry_4 = w6[1] & w7[1];
    wire sum_5 = w0[2] ^ w1[2] ^ w2[2];
    wire carry_5 = (w0[2] & w1[2]) | ((w0[2] | w1[2]) & w2[2]);
    wire sum_6 = w3[2] ^ w4[2] ^ w5[2];
    wire carry_6 = (w3[2] & w4[2]) | ((w3[2] | w4[2]) & w5[2]);
    wire sum_7 = w6[2] ^ w7[2] ^ w8[2];
    wire carry_7 = (w6[2] & w7[2]) | ((w6[2] | w7[2]) & w8[2]);
    wire sum_8 = w0[3] ^ w1[3] ^ w2[3];
    wire carry_8 = (w0[3] & w1[3]) | ((w0[3] | w1[3]) & w2[3]);
    wire sum_9 = w3[3] ^ w4[3] ^ w5[3];
    wire carry_9 = (w3[3] & w4[3]) | ((w3[3] | w4[3]) & w5[3]);
    wire sum_10 = w6[3] ^ w7[3] ^ w8[3];
    wire carry_10 = (w6[3] & w7[3]) | ((w6[3] | w7[3]) & w8[3]);
    wire sum_11 = w0[4] ^ w1[4] ^ w2[4];
    wire carry_11 = (w0[4] & w1[4]) | ((w0[4] | w1[4]) & w2[4]);
    wire sum_12 = w3[4] ^ w4[4] ^ w5[4];
    wire carry_12 = (w3[4] & w4[4]) | ((w3[4] | w4[4]) & w5[4]);
    wire sum_13 = w6[4] ^ w7[4] ^ w8[4];
    wire carry_13 = (w6[4] & w7[4]) | ((w6[4] | w7[4]) & w8[4]);
    wire sum_14 = w0[5] ^ w1[5] ^ w2[5];
    wire carry_14 = (w0[5] & w1[5]) | ((w0[5] | w1[5]) & w2[5]);
    wire sum_15 = w3[5] ^ w4[5] ^ w5[5];
    wire carry_15 = (w3[5] & w4[5]) | ((w3[5] | w4[5]) & w5[5]);
    wire sum_16 = w6[5] ^ w7[5] ^ w8[5];
    wire carry_16 = (w6[5] & w7[5]) | ((w6[5] | w7[5]) & w8[5]);
    wire sum_17 = w0[6] ^ w1[6] ^ w2[6];
    wire carry_17 = (w0[6] & w1[6]) | ((w0[6] | w1[6]) & w2[6]);
    wire sum_18 = w3[6] ^ w4[6] ^ w5[6];
    wire carry_18 = (w3[6] & w4[6]) | ((w3[6] | w4[6]) & w5[6]);
    wire sum_19 = w6[6] ^ w7[6] ^ w8[6];
    wire carry_19 = (w6[6] & w7[6]) | ((w6[6] | w7[6]) & w8[6]);
    wire sum_20 = w0[7] ^ w1[7] ^ w2[7];
    wire carry_20 = (w0[7] & w1[7]) | ((w0[7] | w1[7]) & w2[7]);
    wire sum_21 = w3[7] ^ w4[7] ^ w5[7];
    wire carry_21 = (w3[7] & w4[7]) | ((w3[7] | w4[7]) & w5[7]);
    wire sum_22 = w6[7] ^ w7[7] ^ w8[7];
    wire carry_22 = (w6[7] & w7[7]) | ((w6[7] | w7[7]) & w8[7]);

    // Reduce each bit column to at most 4 bits.
    wire sum_23 = w5[0] ^ w6[0] ^ w7[0];
    wire carry_23 = (w5[0] & w6[0]) | ((w5[0] | w6[0]) & w7[0]);
    wire sum_24 = w8[1] ^ carry_0 ^ carry_1;
    wire carry_24 = (w8[1] & carry_0) | ((w8[1] | carry_0) & carry_1);
    wire sum_25 = sum_2 ^ sum_3;
    wire carry_25 = sum_2 & sum_3;
    wire sum_26 = carry_2 ^ carry_3 ^ carry_4;
    wire carry_26 = (carry_2 & carry_3) | ((carry_2 | carry_3) & carry_4);
    wire sum_27 = sum_5 ^ sum_6 ^ sum_7;
    wire carry_27 = (sum_5 & sum_6) | ((sum_5 | sum_6) & sum_7);
    wire sum_28 = carry_5 ^ carry_6 ^ carry_7;
    wire carry_28 = (carry_5 & carry_6) | ((carry_5 | carry_6) & carry_7);
    wire sum_29 = sum_8 ^ sum_9 ^ sum_10;
    wire carry_29 = (sum_8 & sum_9) | ((sum_8 | sum_9) & sum_10);
    wire sum_30 = carry_8 ^ carry_9 ^ carry_10;
    wire carry_30 = (carry_8 & carry_9) | ((carry_8 | carry_9) & carry_10);
    wire sum_31 = sum_11 ^ sum_12 ^ sum_13;
    wire carry_31 = (sum_11 & sum_12) | ((sum_11 | sum_12) & sum_13);
    wire sum_32 = carry_11 ^ carry_12 ^ carry_13;
    wire carry_32 = (carry_11 & carry_12) | ((carry_11 | carry_12) & carry_13);
    wire sum_33 = sum_14 ^ sum_15 ^ sum_16;
    wire carry_33 = (sum_14 & sum_15) | ((sum_14 | sum_15) & sum_16);
    wire sum_34 = carry_14 ^ carry_15 ^ carry_16;
    wire carry_34 = (carry_14 & carry_15) | ((carry_14 | carry_15) & carry_16);
    wire sum_35 = sum_17 ^ sum_18 ^ sum_19;
    wire carry_35 = (sum_17 & sum_18) | ((sum_17 | sum_18) & sum_19);
    wire sum_36 = carry_17 ^ carry_18 ^ carry_19;
    wire carry_36 = (carry_17 & carry_18) | ((carry_17 | carry_18) & carry_19);
    wire sum_37 = sum_20 ^ sum_21 ^ sum_22;
    wire carry_37 = (sum_20 & sum_21) | ((sum_20 | sum_21) & sum_22);
    wire sum_38 = carry_20 ^ carry_21;
    wire carry_38 = carry_20 & carry_21;

    // Reduce each bit column to at most 3 bits.
    wire sum_39 = w8[0] ^ sum_23;
    wire carry_39 = w8[0] & sum_23;
    wire sum_40 = carry_23 ^ sum_4 ^ sum_24;
    wire carry_40 = (carry_23 & sum_4) | ((carry_23 | sum_4) & sum_24);
    wire sum_41 = carry_24 ^ carry_25 ^ sum_26;
    wire carry_41 = (carry_24 & carry_25) | ((carry_24 | carry_25) & sum_26);
    wire sum_42 = carry_26 ^ carry_27 ^ sum_28;
    wire carry_42 = (carry_26 & carry_27) | ((carry_26 | carry_27) & sum_28);
    wire sum_43 = carry_28 ^ carry_29 ^ sum_30;
    wire carry_43 = (carry_28 & carry_29) | ((carry_28 | carry_29) & sum_30);
    wire sum_44 = carry_30 ^ carry_31 ^ sum_32;
    wire carry_44 = (carry_30 & carry_31) | ((carry_30 | carry_31) & sum_32);
    wire sum_45 = carry_32 ^ carry_33 ^ sum_34;
    wire carry_45 = (carry_32 & carry_33) | ((carry_32 | carry_33) & sum_34);
    wire sum_46 = carry_34 ^ carry_35 ^ sum_36;
    wire carry_46 = (carry_34 & carry_35) | ((carry_34 | carry_35) & sum_36);
    wire sum_47 = carry_22 ^ carry_36 ^ carry_37;
    wire carry_47 = (carry_22 & carry_36) | ((carry_22 | carry_36) & carry_37);

    // Reduce each bit column to at most 2 bits.
    wire sum_48 = sum_0 ^ sum_1;
    wire carry_48 = sum_0 & sum_1;
    wire sum_49 = carry_39 ^ sum_25 ^ sum_40;
    wire carry_49 = (carry_39 & sum_25) | ((carry_39 | sum_25) & sum_40);
    wire sum_50 = carry_40 ^ sum_27 ^ sum_41;
    wire carry_50 = (carry_40 & sum_27) | ((carry_40 | sum_27) & sum_41);
    wire sum_51 = carry_41 ^ sum_29 ^ sum_42;
    wire carry_51 = (carry_41 & sum_29) | ((carry_41 | sum_29) & sum_42);
    wire sum_52 = carry_42 ^ sum_31 ^ sum_43;
    wire carry_52 = (carry_42 & sum_31) | ((carry_42 | sum_31) & sum_43);
    wire sum_53 = carry_43 ^ sum_33 ^ sum_44;
    wire carry_53 = (carry_43 & sum_33) | ((carry_43 | sum_33) & sum_44);
    wire sum_54 = carry_44 ^ sum_35 ^ sum_45;
    wire carry_54 = (carry_44 & sum_35) | ((carry_44 | sum_35) & sum_45);
    wire sum_55 = carry_45 ^ sum_37 ^ sum_46;
    wire carry_55 = (carry_45 & sum_37) | ((carry_45 | sum_37) & sum_46);
    wire sum_56 = sum_38 ^ carry_46 ^ sum_47;
    wire carry_56 = (sum_38 & carry_46) | ((sum_38 | carry_46) & sum_47);
    wire sum_57 = carry_38 ^ carry_47;
    wire carry_57 = carry_38 & carry_47;

    // Stage 1: register both rows, with the most significant bit first.
    reg [10:0] row_a_q;
    reg [9:0] row_b_q;

    always @(posedge clk) begin
        row_a_q <= {carry_57, carry_56, carry_55, carry_54,
                    carry_53, carry_52, carry_51, carry_50, carry_49, carry_48, sum_48};
        row_b_q <= {sum_57, sum_56, sum_55, sum_54,
                    sum_53, sum_52, sum_51, sum_50, sum_49, sum_39};
    end

    // Stage 2: combine the rows and fold in the reciprocal correction.
    reg [11:0] biased_sum_q;
    always @(posedge clk)
        biased_sum_q <= {1'b0, row_a_q} + {2'b00, row_b_q} + 12'd1;

    // Stage 3: multiply by 7 using (8*x) - x.
    // The subtraction is modulo 2^14, and the final result is <= 16072.
    wire [13:0] biased_sum_ext = {2'b00, biased_sum_q};
    reg [13:0] times7_q;
    always @(posedge clk)
        times7_q <= (biased_sum_ext << 3) - biased_sum_ext;

    // Stage 4: multiply by 65 using (64*x) + x, then divide by 4096.
    // 7 * 65 = 455. The exact integer quotient fits in eight bits.
    wire [19:0] times7_ext = {6'b000000, times7_q};
    wire [19:0] product = (times7_ext << 6) + times7_ext;
    always @(posedge clk)
        pixel_out <= product[19:12];

    // Only the valid pipeline needs reset. Data is used when o_valid is high.
    reg [2:0] valid_q;
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            valid_q <= 3'b000;
            o_valid <= 1'b0;
        end else begin
            valid_q <= {valid_q[1:0], i_valid};
            o_valid <= valid_q[2];
        end
    end
    // TODO(Member B): implement the sum and divide-by-9.
    // TODO(Member B): document the actual latency.

endmodule
