`timescale 1ns/1ps
`include "./mean_filter.v"


module tb_mean_filter;
    localparam LATENCY = 4;
    localparam HALF_PERIOD_NS = 5;
    localparam EXPECTED_CHECKS = 2 + 2296 + 512 + 256;

    reg clk, rst, i_valid;
    reg [71:0] window;
    wire o_valid;
    wire [7:0] pixel_out;

    mean_filter dut (
        .clk(clk), .rst(rst), .i_valid(i_valid),
        .w0(window[7:0]),   .w1(window[15:8]),  .w2(window[23:16]),
        .w3(window[31:24]), .w4(window[39:32]), .w5(window[47:40]),
        .w6(window[55:48]), .w7(window[63:56]), .w8(window[71:64]),
        .o_valid(o_valid), .pixel_out(pixel_out)
    );

    always #HALF_PERIOD_NS clk = ~clk;

    function [7:0] reference_mean;
        input [71:0] pixels;
        integer j, total;
        begin
            total = 0;
            for (j = 0; j < 9; j = j + 1)
                total = total + pixels[8*j +: 8];
            reference_mean = total / 9;
        end
    endfunction

    reg [LATENCY-1:0] expected_valid;
    reg [7:0] expected_pixel [0:LATENCY-1];
    integer cycle, checked, stage;

    // Sample before the DUT's nonblocking updates on this edge.
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            expected_valid = 0;
        end else begin
            cycle = cycle + 1;
            if (o_valid !== expected_valid[LATENCY-1]) begin
                $display("FAIL cycle=%0d valid got=%b expected=%b",
                         cycle, o_valid, expected_valid[LATENCY-1]);
                $finish;
            end

            if (expected_valid[LATENCY-1]) begin
                if (pixel_out !== expected_pixel[LATENCY-1]) begin
                    $display("FAIL cycle=%0d pixel got=%0d expected=%0d",
                             cycle, pixel_out, expected_pixel[LATENCY-1]);
                    $finish;
                end
                checked = checked + 1;
            end

            for (stage = LATENCY-1; stage > 0; stage = stage - 1)
                expected_pixel[stage] = expected_pixel[stage-1];
            expected_pixel[0] = reference_mean(window);
            expected_valid = {expected_valid[LATENCY-2:0], i_valid};
        end
    end

    task drive;
        input valid;
        input [71:0] pixels;
        begin
            @(negedge clk);
            i_valid = valid;
            window = pixels;
        end
    endtask

    integer i, j, remaining;
    reg [71:0] pixels;
    reg [31:0] rng;

    initial begin
        clk = 0;
        rst = 0;
        i_valid = 0;
        window = 0;
        cycle = 0;
        checked = 0;
        rng = 32'h153cbe91;

        if ($test$plusargs("DUMP")) begin
            $dumpfile("tb_mean_filter.vcd");
            $dumpvars(0, tb_mean_filter);
        end

        #1 rst = 1;
        #1;
        if (o_valid !== 1'b0) begin
            $display("FAIL initial reset did not clear o_valid");
            $finish;
        end
        @(negedge clk);
        rst = 0;

        // Populate all four stages, then reset before the first result is read.
        repeat (LATENCY) drive(1'b1, {9{8'd81}});
        @(negedge clk);
        if (o_valid !== 1'b1) begin
            $display("FAIL reset setup did not reach a valid output");
            $finish;
        end
        i_valid = 0;
        #1 rst = 1;
        #1;
        if (o_valid !== 1'b0) begin
            $display("FAIL midstream reset did not immediately clear o_valid");
            $finish;
        end
        @(negedge clk);
        rst = 0;
        repeat (LATENCY) drive(1'b0, 72'd0);

        // Center bright spot yields 20. Sum 46 yields 5.
        drive(1'b1, {8'd10, 8'd10, 8'd10, 8'd10, 8'd100,
                     8'd10, 8'd10, 8'd10, 8'd10});
        drive(1'b0, {9{8'hff}});
        drive(1'b1, {8'd10, 8'd8, 8'd7, 8'd6, 8'd5,
                     8'd4, 8'd3, 8'd2, 8'd1});

        // Exercise every possible sum, including all quotient boundaries.
        for (i = 0; i <= 2295; i = i + 1) begin
            remaining = i;
            for (j = 0; j < 9; j = j + 1) begin
                pixels[8*j +: 8] = (remaining > 255) ? 8'd255 : remaining;
                remaining = remaining - pixels[8*j +: 8];
            end
            drive(1'b1, pixels);
        end

        // Put 0 or 255 at each position in every possible combination.
        for (i = 0; i < 512; i = i + 1) begin
            for (j = 0; j < 9; j = j + 1)
                pixels[8*j +: 8] = i[j] ? 8'hff : 8'h00;
            drive(1'b1, pixels);
        end

        // Repeatable random pixels with invalid cycles interleaved.
        for (i = 0; i < 256; i = i + 1) begin
            for (j = 0; j < 9; j = j + 1) begin
                rng = rng ^ (rng << 13);
                rng = rng ^ (rng >> 17);
                rng = rng ^ (rng << 5);
                pixels[8*j +: 8] = rng[7:0];
            end
            if (i % 5 == 0)
                drive(1'b0, pixels);
            drive(1'b1, pixels);
        end

        repeat (LATENCY + 1) drive(1'b0, 72'd0);
        @(negedge clk);
        if (checked == EXPECTED_CHECKS)
            $display("PASS mean_filter: %0d valid outputs checked", checked);
        else
            $display("FAIL output count got=%0d expected=%0d",
                     checked, EXPECTED_CHECKS);
        $finish;
    end

endmodule
