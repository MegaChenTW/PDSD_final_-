// ============================================================================
// Latency-agnostic testbench : sobel pipeline variants
// Owner : Member A
//
// Drives one valid 3x3 window per cycle and compares {edge_x,edge_y} against a
// FIFO of expected values. The FIFO absorbs any fixed pipeline latency, so the
// same TB works for sobel_pipe2/sobel_pipe3 (and the combinational base).
// ============================================================================
`timescale 1ns / 1ps

module tb_sobel_pipe;

    reg        clk     = 1'b0;
    reg        rst     = 1'b1;
    reg        i_valid = 1'b0;
    reg  [7:0] w0 = 8'd0, w1 = 8'd0, w2 = 8'd0;
    reg  [7:0] w3 = 8'd0, w4 = 8'd0, w5 = 8'd0;
    reg  [7:0] w6 = 8'd0, w7 = 8'd0, w8 = 8'd0;
    wire       o_valid;
    wire [7:0] edge_x, edge_y;

    reg [15:0] exp_q [0:4095];
    integer wr = 0;
    integer rd = 0;
    integer checks = 0;
    integer errors = 0;
    integer i;
    reg [7:0] r0, r1, r2, r3, r4, r5, r6, r7, r8;
    integer gx_ref, gy_ref;
    reg [15:0] exp_pair;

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

    task send(input [7:0] p0, input [7:0] p1, input [7:0] p2,
              input [7:0] p3, input [7:0] p4, input [7:0] p5,
              input [7:0] p6, input [7:0] p7, input [7:0] p8);
        begin
            @(negedge clk);
            i_valid = 1'b1;
            w0 = p0; w1 = p1; w2 = p2;
            w3 = p3; w4 = p4; w5 = p5;
            w6 = p6; w7 = p7; w8 = p8;

            gx_ref = -p0 + p2 - 2*p3 + 2*p5 - p6 + p8;
            gy_ref = -p0 - 2*p1 - p2 + p6 + 2*p7 + p8;
            exp_pair[15:8] = ((gx_ref > 128) || (gx_ref < -128)) ? 8'hFF : 8'h00;
            exp_pair[7:0]  = ((gy_ref > 128) || (gy_ref < -128)) ? 8'hFF : 8'h00;
            exp_q[wr] = exp_pair;
            wr = (wr + 1) & 12'hFFF;
        end
    endtask

    always @(posedge clk) begin
        if (!rst) begin
            if (o_valid) begin
                if (rd == wr) begin
                    errors = errors + 1;
                    $display("[FAIL] unexpected o_valid with empty queue");
                end else begin
                    checks = checks + 1;
                    if ({edge_x, edge_y} !== exp_q[rd]) begin
                        errors = errors + 1;
                        $display("[FAIL] edge={%0d,%0d} expected {%0d,%0d}",
                                 edge_x, edge_y, exp_q[rd][15:8], exp_q[rd][7:0]);
                    end
                    rd = (rd + 1) & 12'hFFF;
                end
            end
        end
    end

    initial begin
        repeat (4) @(posedge clk);
        rst = 1'b0;

        // Directed cases.
        send(0,0,0, 0,0,0, 0,0,0);
        send(255,255,255, 255,255,255, 255,255,255);
        send(0,255,255, 0,255,255, 0,255,255);
        send(0,0,0, 255,255,255, 255,255,255);
        send(0,0,128, 0,0,0, 0,0,0);
        send(0,0,129, 0,0,0, 0,0,0);
        send(128,0,0, 0,0,0, 0,0,0);
        send(129,0,0, 0,0,0, 0,0,0);
        send(255,0,0, 255,0,0, 255,0,0);

        // Random back-to-back stream (tests throughput = 1 window/cycle).
        for (i = 0; i < 50000; i = i + 1) begin
            r0 = $random; r1 = $random; r2 = $random;
            r3 = $random; r4 = $random; r5 = $random;
            r6 = $random; r7 = $random; r8 = $random;
            send(r0,r1,r2, r3,r4,r5, r6,r7,r8);
        end

        // Invalid cycles.
        @(negedge clk);
        i_valid = 1'b0;
        repeat (8) @(negedge clk);

        // Drain the pipeline.
        repeat (32) @(posedge clk);

        if (rd != wr) begin
            errors = errors + 1;
            $display("[FAIL] queue not drained: rd=%0d wr=%0d", rd, wr);
        end

        if (errors == 0)
            $display("PASS: tb_sobel_pipe (%0d checks)", checks);
        else
            $display("FAIL: tb_sobel_pipe (%0d errors / %0d checks)",
                     errors, checks);

        $finish;
    end

endmodule
