// Owner : Member B
// Skeleton testbench for median_filter.
`timescale 1ns / 1ps

module tb_median_filter;

    reg        clk     = 1'b0;
    reg        rst     = 1'b1;
    reg        i_valid = 1'b0;
    reg  [7:0] w0 = 8'd0, w1 = 8'd0, w2 = 8'd0;
    reg  [7:0] w3 = 8'd0, w4 = 8'd0, w5 = 8'd0;
    reg  [7:0] w6 = 8'd0, w7 = 8'd0, w8 = 8'd0;
    wire       o_valid;
    wire [7:0] pixel_out;

    always #5 clk = ~clk;

    median_filter dut (
        .clk (clk),
        .rst (rst),
        .i_valid (i_valid),
        .w0 (w0), .w1 (w1), .w2 (w2),
        .w3 (w3), .w4 (w4), .w5 (w5),
        .w6 (w6), .w7 (w7), .w8 (w8),
        .o_valid (o_valid),
        .pixel_out (pixel_out)
    );

    initial begin
        repeat (4) @(posedge clk);
        rst <= 1'b0;
        // TODO: drive windows and compare with golden_model.py.
        $display("[tb_median_filter] skeleton: no stimulus yet");
        $finish;
    end

endmodule
