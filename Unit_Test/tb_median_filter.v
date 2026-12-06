`timescale 1ns/1ps

`include "./median_filter.v"

module tb_median_filter;
    reg clk, rst, i_valid;
    reg [71:0] window;
    wire o_valid;
    wire [7:0] pixel_out;

    reg pending_valid;
    reg [7:0] pending_pixel;
    reg [71:0] pending_window;
    integer cycle, checked, errors;
    integer pattern, index, seed;
    reg [71:0] stimulus;

    median_filter dut (
        .clk(clk), .rst(rst), .i_valid(i_valid),
        .w0(window[71:64]), .w1(window[63:56]), .w2(window[55:48]),
        .w3(window[47:40]), .w4(window[39:32]), .w5(window[31:24]),
        .w6(window[23:16]), .w7(window[15:8]), .w8(window[7:0]),
        .o_valid(o_valid), .pixel_out(pixel_out)
    );

    always #5 clk = ~clk;

    // Independent reference: sort all nine unsigned pixels.
    function [7:0] golden_median;
        input [71:0] pixels;
        reg [7:0] sorted [0:8];
        reg [7:0] temp;
        integer i, j;
        begin
            for (i = 0; i < 9; i = i + 1)
                sorted[i] = pixels[71 - 8*i -: 8];

            for (i = 0; i < 8; i = i + 1) begin
                for (j = i + 1; j < 9; j = j + 1) begin
                    if (sorted[i] > sorted[j]) begin
                        temp = sorted[i];
                        sorted[i] = sorted[j];
                        sorted[j] = temp;
                    end
                end
            end
            golden_median = sorted[4];
        end
    endfunction

    task drive;
        input valid;
        input [71:0] pixels;
        begin
            @(negedge clk);
            i_valid = valid;
            window = pixels;
        end
    endtask

    // A window sampled at edge k must appear just after edge k+1.
    // Wait for the DUT's nonblocking assignments before checking it.
    always @(posedge clk) begin
        #1;
        cycle = cycle + 1;
        if (o_valid !== pending_valid) begin
            errors = errors + 1;
            $display("FAIL cycle=%0d: o_valid=%b expected=%b",
                     cycle, o_valid, pending_valid);
        end
        if (pending_valid) begin
            checked = checked + 1;
            if (pixel_out !== pending_pixel) begin
                errors = errors + 1;
                $display("FAIL cycle=%0d: window=%018h pixel=%0d expected=%0d",
                         cycle, pending_window, pixel_out, pending_pixel);
            end
        end

        pending_valid = i_valid && !rst;
        if (pending_valid) begin
            pending_window = window;
            pending_pixel = golden_median(window);
        end
    end

    // An asynchronous reset must discard a window still in the pipeline.
    always @(posedge rst) begin
        pending_valid = 1'b0;
        #1;
        if (o_valid !== 1'b0) begin
            errors = errors + 1;
            $display("FAIL at %0t: asynchronous reset did not clear o_valid", $time);
        end
    end

    initial begin
        clk = 1'b0;
        rst = 1'b0;
        i_valid = 1'b0;
        window = 72'd0;
        pending_valid = 1'b0;
        cycle = 0;
        checked = 0;
        errors = 0;
        seed = 2026;

        #2 rst = 1'b1;
        @(negedge clk);
        rst = 1'b0;

        // Impulse example: expected median is 21.
        drive(1'b1, {8'd20,8'd22,8'd18,8'd21,8'd255,8'd19,8'd23,8'd20,8'd24});
        drive(1'b1, {9{8'd0}});
        drive(1'b1, {9{8'd255}});
        drive(1'b1, {8'd255,8'd128,8'd0,8'd127,8'd129,8'd1,8'd128,8'd254,8'd2});
        drive(1'b0, {9{8'd99}});
        drive(1'b1, {8'd0,8'd0,8'd0,8'd0,8'd40,8'd50,8'd0,8'd60,8'd70});

        for (pattern = 0; pattern < 512; pattern = pattern + 1) begin
            for (index = 0; index < 9; index = index + 1)
                stimulus[71 - 8*index -: 8] = pattern[index] ? 8'd255 : 8'd0;
            drive(1'b1, stimulus);
        end

        for (pattern = 0; pattern < 1000; pattern = pattern + 1) begin
            for (index = 0; index < 9; index = index + 1)
                stimulus[71 - 8*index -: 8] = $random(seed);
            drive(1'b1, stimulus);
            if (pattern % 7 == 0)
                drive(1'b0, 72'd0);
        end

        // Keep one valid result at the output and another window in flight.
        drive(1'b1, {9{8'd11}});
        drive(1'b1, {9{8'd22}});
        @(negedge clk);
        i_valid = 1'b0;
        #1 rst = 1'b1;
        #3 rst = 1'b0;

        drive(1'b1, {9{8'd200}});
        drive(1'b0, 72'd0);
        drive(1'b0, 72'd0);

        if (checked != 1519) begin
            errors = errors + 1;
            $display("FAIL: checked %0d windows, expected 1519", checked);
        end

        if (errors == 0)
            $display("PASS: %0d windows checked, valid and reset checks passed.", checked);
        else
            $display("FAIL: %0d errors across %0d checked windows.", errors, checked);
        $finish;
    end

endmodule

