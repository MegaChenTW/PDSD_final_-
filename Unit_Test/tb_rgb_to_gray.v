// Owner : Member A
// Skeleton testbench for rgb_to_gray.
`timescale 1ns / 1ps

module tb_rgb_to_gray;

    reg         clk     = 1'b0;
    reg         rst     = 1'b1;
    reg         i_valid = 1'b0;
    reg  [23:0] rgb_in  = 24'd0;
    wire        o_valid;
    wire [7:0]  gray_out;

    always #5 clk = ~clk;

    rgb_to_gray dut (
        .clk      (clk),
        .rst      (rst),
        .i_valid  (i_valid),
        .rgb_in   (rgb_in),
        .o_valid  (o_valid),
        .gray_out (gray_out)
    );

    initial begin
        repeat (4) @(posedge clk);
        rst <= 1'b0;
        // TODO(Member A): drive stimulus and compare with golden_model.py.
        $display("[tb_rgb_to_gray] skeleton: no stimulus yet");
        $finish;
    end

endmodule
