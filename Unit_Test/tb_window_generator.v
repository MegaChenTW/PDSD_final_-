// Owner : Member C
// Skeleton testbench for window_generator.
`timescale 1ns / 1ps

module tb_window_generator;

    reg        clk      = 1'b0;
    reg        rst      = 1'b1;
    reg        i_valid  = 1'b0;
    reg  [7:0] pixel_in = 8'd0;
    wire       o_valid;
    wire [7:0] w0, w1, w2, w3, w4, w5, w6, w7, w8;

    always #5 clk = ~clk;

    window_generator dut (
        .clk      (clk),
        .rst      (rst),
        .i_valid  (i_valid),
        .pixel_in (pixel_in),
        .o_valid  (o_valid),
        .w0 (w0), .w1 (w1), .w2 (w2),
        .w3 (w3), .w4 (w4), .w5 (w5),
        .w6 (w6), .w7 (w7), .w8 (w8)
    );

    initial begin
        repeat (4) @(posedge clk);
        rst <= 1'b0;
        // TODO(Member C): feed a 128x128 raster, check padding and flush.
        $display("[tb_window_generator] skeleton: no stimulus yet");
        $finish;
    end

endmodule
