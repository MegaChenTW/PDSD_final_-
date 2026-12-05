`timescale 1ns / 1ps
`include "window_generator.v"

module parameter_case #(parameter WIDTH = 3, HEIGHT = 5, DATA_WIDTH = 8)
    (output reg done, output reg failed);
    localparam FRAME = WIDTH * HEIGHT;
    localparam DELAY = WIDTH + 1;

    reg clk = 0;
    always #10 clk = !clk;

    reg rst = 0;
    reg valid = 0;
    reg [DATA_WIDTH-1:0] pixel = 0;
    wire out_valid;
    wire [DATA_WIDTH-1:0] window [0:8];

    window_generator #(WIDTH, HEIGHT, DATA_WIDTH) dut (
        .clk(clk), .rst(rst), .i_valid(valid), .pixel_in(pixel),
        .o_valid(out_valid),
        .w0(window[0]), .w1(window[1]), .w2(window[2]),
        .w3(window[3]), .w4(window[4]), .w5(window[5]),
        .w6(window[6]), .w7(window[7]), .w8(window[8])
    );

    function [DATA_WIDTH-1:0] sample;
        input integer index;
        begin
            sample = 1 + (index * 37 + WIDTH * 11 + HEIGHT) % 251;
        end
    endfunction

    integer cycle, out_index, tap, y, x;
    integer inputs, outputs;
    reg [DATA_WIDTH-1:0] expected;
    reg expected_valid;
    initial begin
        done = 0;
        failed = 0;
        inputs = 0;
        outputs = 0;
        #1 rst = 1;
        repeat (3) @(negedge clk);
        rst = 0;
        repeat (3) @(posedge clk);
        for (cycle = 0; cycle < FRAME + DELAY + 8; cycle = cycle + 1) begin
            @(negedge clk);
            // Keep driving unrelated pixels after the final real input.
            valid = (cycle < FRAME + 2);
            pixel = sample(cycle);
            @(posedge clk);
            if (dut.accept_input)
                inputs = inputs + 1;
            #1;
            out_index = cycle - DELAY;
            expected_valid = (out_index >= 0 && out_index < FRAME);
            if (out_valid !== expected_valid) begin
                failed = 1;
                $display("PARAM FAIL %0dx%0d cycle=%0d valid=%b expected=%b",
                         WIDTH, HEIGHT, cycle, out_valid, expected_valid);
            end
            if (out_valid === 1'b1)
                outputs = outputs + 1;
            if (expected_valid) begin
                for (tap = 0; tap < 9; tap = tap + 1) begin
                    y = out_index / WIDTH + tap / 3 - 1;
                    x = out_index % WIDTH + tap % 3 - 1;
                    expected = 0;
                    if (x >= 0 && x < WIDTH && y >= 0 && y < HEIGHT)
                        expected = sample(y * WIDTH + x);
                    if (window[tap] !== expected) begin
                        failed = 1;
                        $display("PARAM FAIL %0dx%0d window=%0d tap=%0d got=%h expected=%h",
                                 WIDTH, HEIGHT, out_index, tap, window[tap], expected);
                    end
                end
            end
        end
        if (inputs != FRAME || outputs != FRAME)
            failed = 1;
        if (!failed)
            $display("PARAM PASS %0dx%0d DW=%0d accepted=%0d outputs=%0d latency=%0d (128x128 TB convention)",
                     WIDTH, HEIGHT, DATA_WIDTH, inputs, outputs, DELAY + 1);
        else
            $display("PARAM FAIL %0dx%0d accepted=%0d outputs=%0d", WIDTH, HEIGHT, inputs, outputs);
        done = 1;
    end
endmodule

module tb_window_generator_parameters;
    wire [9:0] done, failed;
    parameter_case #(1,1) p0(done[0],failed[0]);
    parameter_case #(1,2) p1(done[1],failed[1]);
    parameter_case #(1,3) p2(done[2],failed[2]);
    parameter_case #(1,7) p3(done[3],failed[3]);
    parameter_case #(2,2) p4(done[4],failed[4]);
    parameter_case #(3,1) p5(done[5],failed[5]);
    parameter_case #(3,5) p6(done[6],failed[6]);
    parameter_case #(5,2) p7(done[7],failed[7]);
    parameter_case #(7,9,4) p8(done[8],failed[8]);
    parameter_case #(17,13,12) p9(done[9],failed[9]);
    initial begin
        wait (&done);
        if (|failed)
            $display("PARAMETER REGRESSION FAIL %b", failed);
        else
            $display("PARAMETER REGRESSION ALL PASS");
        $finish;
    end
endmodule
