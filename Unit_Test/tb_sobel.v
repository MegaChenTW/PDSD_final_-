// ============================================================================
// Unit testbench : sobel
// Owner          : Member A
//
// Self-checking: the DUT is compared against the direct signed integer
// equations, including the strict |G| > 128 threshold. The module is
// combinational (0-cycle latency), so outputs are sampled 1 ns after driving.
// ============================================================================
`timescale 1ns / 1ps

module tb_sobel;

    reg        clk     = 1'b0;
    reg        rst     = 1'b1;
    reg        i_valid = 1'b0;
    reg  [7:0] w0 = 8'd0, w1 = 8'd0, w2 = 8'd0;
    reg  [7:0] w3 = 8'd0, w4 = 8'd0, w5 = 8'd0;
    reg  [7:0] w6 = 8'd0, w7 = 8'd0, w8 = 8'd0;
    wire       o_valid;
    wire [7:0] edge_x, edge_y;

    integer checks = 0;
    integer errors = 0;
    integer i;
    integer gx_ref, gy_ref;
    reg [7:0] r0, r1, r2, r3, r4, r5, r6, r7, r8;
    reg [7:0] exp_x, exp_y;

    always #5 clk = ~clk;

    sobel dut (
        .clk     (clk),
        .rst     (rst),
        .i_valid (i_valid),
        .w0 (w0), .w1 (w1), .w2 (w2),
        .w3 (w3), .w4 (w4), .w5 (w5),
        .w6 (w6), .w7 (w7), .w8 (w8),
        .o_valid (o_valid),
        .edge_x  (edge_x),
        .edge_y  (edge_y)
    );

    task check_window(input [7:0] p0, input [7:0] p1, input [7:0] p2,
                      input [7:0] p3, input [7:0] p4, input [7:0] p5,
                      input [7:0] p6, input [7:0] p7, input [7:0] p8);
        begin
            w0 = p0; w1 = p1; w2 = p2;
            w3 = p3; w4 = p4; w5 = p5;
            w6 = p6; w7 = p7; w8 = p8;
            i_valid = 1'b1;
            #1;

            gx_ref = -p0 + p2 - 2*p3 + 2*p5 - p6 + p8;
            gy_ref = -p0 - 2*p1 - p2 + p6 + 2*p7 + p8;

            exp_x = ((gx_ref > 128) || (gx_ref < -128)) ? 8'hFF : 8'h00;
            exp_y = ((gy_ref > 128) || (gy_ref < -128)) ? 8'hFF : 8'h00;

            checks = checks + 1;
            if (o_valid !== 1'b1) begin
                errors = errors + 1;
                $display("[FAIL] o_valid=%b expected 1", o_valid);
            end
            if (edge_x !== exp_x) begin
                errors = errors + 1;
                $display("[FAIL] edge_x=%0d expected %0d (Gx=%0d)",
                         edge_x, exp_x, gx_ref);
            end
            if (edge_y !== exp_y) begin
                errors = errors + 1;
                $display("[FAIL] edge_y=%0d expected %0d (Gy=%0d)",
                         edge_y, exp_y, gy_ref);
            end
        end
    endtask

    initial begin
        repeat (4) @(posedge clk);
        rst = 1'b0;
        #1;

        // Flat windows.
        check_window(0,0,0, 0,0,0, 0,0,0);
        check_window(255,255,255, 255,255,255, 255,255,255);
        check_window(20,20,20, 20,76,20, 20,20,20);

        // Vertical edge: Gx = +1020, Gy = 0.
        check_window(0,255,255, 0,255,255, 0,255,255);

        // Horizontal edge: Gx = 0, Gy = +1020.
        check_window(0,0,0, 255,255,255, 255,255,255);

        // Threshold boundary on Gx: +128 -> 0, +129 -> 255.
        check_window(0,0,128, 0,0,0, 0,0,0);
        check_window(0,0,129, 0,0,0, 0,0,0);

        // Threshold boundary on Gx: -128 -> 0, -129 -> 255.
        check_window(128,0,0, 0,0,0, 0,0,0);
        check_window(129,0,0, 0,0,0, 0,0,0);

        // Threshold boundary on Gy: +128 -> 0, +130 -> 255.
        check_window(0,0,0, 0,0,0, 0,64,0);
        check_window(0,0,0, 0,0,0, 0,65,0);

        // Threshold boundary on Gy: -128 -> 0, -130 -> 255.
        check_window(0,64,0, 0,0,0, 0,0,0);
        check_window(0,65,0, 0,0,0, 0,0,0);

        // Max negative Gx = -1020, Gy = 0.
        check_window(255,0,0, 255,0,0, 255,0,0);

        // Centre pixel does not affect either kernel.
        check_window(10,20,30, 40,50,60, 70,80,90);
        check_window(10,20,30, 40,200,60, 70,80,90);

        // Random vectors.
        for (i = 0; i < 50000; i = i + 1) begin
            r0 = $random; r1 = $random; r2 = $random;
            r3 = $random; r4 = $random; r5 = $random;
            r6 = $random; r7 = $random; r8 = $random;
            check_window(r0,r1,r2, r3,r4,r5, r6,r7,r8);
        end

        // Invalid cycle: o_valid must follow i_valid, data is don't-care.
        i_valid = 1'b0;
        #1;
        checks = checks + 1;
        if (o_valid !== 1'b0) begin
            errors = errors + 1;
            $display("[FAIL] o_valid=%b expected 0 when i_valid=0", o_valid);
        end

        if (errors == 0)
            $display("PASS: tb_sobel (%0d checks)", checks);
        else
            $display("FAIL: tb_sobel (%0d errors / %0d checks)", errors, checks);

        $finish;
    end

endmodule
