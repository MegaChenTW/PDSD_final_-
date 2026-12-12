// Module : edge_detection_engine
// Version: v2
// Approach: Registered Top; registered RGB inlet and Sobel outlet
// Selected: no (verified B1_2p75 candidate; explicit versioned entry point)
// Latency: 2 top I/O stages; original child alignment
// Owner  : Integration (Member C)
// Source : docs/WG_PADDING_TIMING_DIAGNOSIS_REPORT.md
`timescale 1ns / 1ps
`include "../RTL/rgb_to_gray_v4.v"
`include "../RTL/window_generator_v5_1.v"
`include "../RTL/mean_filter_v2.v"
`include "../RTL/median_filter_v2.v"
`include "../RTL/sobel_v5.v"

module edge_detection_engine (
    input  wire        clk,
    input  wire        rst,
    input  wire        i_valid,
    input  wire [23:0] rgb_in,
    input  wire        mode,       // 0: mean, 1: median
    output wire [7:0]  edge_x,
    output wire [7:0]  edge_y,
    output reg         o_valid
);

    wire        gray_valid, w1_valid;
    wire        mean_valid, median_valid, filt_valid;
    wire        w2_valid, sob_valid;
    wire [7:0]  gray, mean_out, median_out, filt;
    wire [7:0]  sob_x, sob_y;
    wire [7:0]  w0,w1,w2,w3,w4,w5,w6,w7,w8;
    wire [7:0]  w0b,w1b,w2b,w3b,w4b,w5b,w6b,w7b,w8b;

    reg [23:0] rgb_q;
    reg input_valid_q;
    reg edge_x_q, edge_y_q;

    // Pixels and edge bits are meaningful only with their matching valid bit.
    always @(posedge clk) begin
        rgb_q    <= rgb_in;
        edge_x_q <= sob_x[0];
        edge_y_q <= sob_y[0];
    end

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            input_valid_q <= 1'b0;
            o_valid      <= 1'b0;
        end else begin
            input_valid_q <= i_valid;
            o_valid      <= sob_valid;
        end
    end

    rgb_to_gray u_gray (
        .clk(clk), .rst(rst), .i_valid(input_valid_q), .rgb_in(rgb_q),
        .o_valid(gray_valid), .gray_out(gray)
    );

    window_generator u_w1 (
        .clk(clk), .rst(rst), .i_valid(gray_valid), .pixel_in(gray),
        .o_valid(w1_valid),
        .w0(w0), .w1(w1), .w2(w2), .w3(w3), .w4(w4), .w5(w5),
        .w6(w6), .w7(w7), .w8(w8)
    );

    mean_filter u_mean (
        .clk(clk), .rst(rst), .i_valid(w1_valid),
        .w0(w0), .w1(w1), .w2(w2), .w3(w3), .w4(w4), .w5(w5),
        .w6(w6), .w7(w7), .w8(w8),
        .o_valid(mean_valid), .pixel_out(mean_out)
    );

    median_filter u_median (
        .clk(clk), .rst(rst), .i_valid(w1_valid),
        .w0(w0), .w1(w1), .w2(w2), .w3(w3), .w4(w4), .w5(w5),
        .w6(w6), .w7(w7), .w8(w8),
        .o_valid(median_valid), .pixel_out(median_out)
    );

    assign filt       = mode ? median_out : mean_out;
    assign filt_valid = mode ? median_valid : mean_valid;

    window_generator u_w2 (
        .clk(clk), .rst(rst), .i_valid(filt_valid), .pixel_in(filt),
        .o_valid(w2_valid),
        .w0(w0b), .w1(w1b), .w2(w2b), .w3(w3b), .w4(w4b), .w5(w5b),
        .w6(w6b), .w7(w7b), .w8(w8b)
    );

    sobel u_sobel (
        .clk(clk), .rst(rst), .i_valid(w2_valid),
        .w0(w0b), .w1(w1b), .w2(w2b), .w3(w3b), .w4(w4b), .w5(w5b),
        .w6(w6b), .w7(w7b), .w8(w8b),
        .o_valid(sob_valid), .edge_x(sob_x), .edge_y(sob_y)
    );

    assign edge_x = {8{edge_x_q}};
    assign edge_y = {8{edge_y_q}};

endmodule
