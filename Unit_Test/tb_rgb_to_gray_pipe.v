// ============================================================================
// Latency-agnostic testbench : rgb_to_gray pipeline variants
// Owner : Member A
//
// Drives one valid pixel per cycle and compares the DUT output against a FIFO
// of expected values. The FIFO automatically absorbs any fixed pipeline
// latency, so the same TB works for pipe3/pipe4 (and the combinational base).
//
// Compile with one variant file, e.g.:
//   iverilog -g2012 -o /tmp/tb.vvp Unit_Test/tb_rgb_to_gray_pipe.v \
//       RTL/rgb_to_gray_pipe3.v
// ============================================================================
`timescale 1ns / 1ps

module tb_rgb_to_gray_pipe;

    reg         clk     = 1'b0;
    reg         rst     = 1'b1;
    reg         i_valid = 1'b0;
    reg  [23:0] rgb_in  = 24'd0;
    wire        o_valid;
    wire [7:0]  gray_out;

    reg [7:0] exp_q [0:4095];
    integer wr = 0;
    integer rd = 0;
    integer checks = 0;
    integer errors = 0;
    integer i;
    reg [7:0] rr, gg, bb;

    always #5 clk = ~clk;

    rgb_to_gray dut (
        .clk      (clk),
        .rst      (rst),
        .i_valid  (i_valid),
        .rgb_in   (rgb_in),
        .o_valid  (o_valid),
        .gray_out (gray_out)
    );

    task send(input [7:0] r, input [7:0] g, input [7:0] b);
        begin
            @(negedge clk);
            i_valid = 1'b1;
            rgb_in  = {r, g, b};
            exp_q[wr] = (77 * r + 150 * g + 29 * b) >> 8;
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
                    if (gray_out !== exp_q[rd]) begin
                        errors = errors + 1;
                        $display("[FAIL] gray=%0d expected %0d (check %0d)",
                                 gray_out, exp_q[rd], checks);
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
        send(8'd0,   8'd0,   8'd0);
        send(8'd255, 8'd255, 8'd255);
        send(8'd255, 8'd0,   8'd0);
        send(8'd0,   8'd255, 8'd0);
        send(8'd0,   8'd0,   8'd255);
        send(8'd1,   8'd1,   8'd1);
        send(8'd20,  8'd20,  8'd20);
        send(8'd255, 8'd255, 8'd254);

        // Random back-to-back stream (tests throughput = 1 pixel/cycle).
        for (i = 0; i < 20000; i = i + 1) begin
            rr = $random;
            gg = $random;
            bb = $random;
            send(rr, gg, bb);
        end

        // Invalid cycles: no new expected value should appear.
        @(negedge clk);
        i_valid = 1'b0;
        rgb_in  = 24'hABCDEF;
        repeat (8) @(negedge clk);

        // Drain the pipeline.
        repeat (32) @(posedge clk);

        if (rd != wr) begin
            errors = errors + 1;
            $display("[FAIL] queue not drained: rd=%0d wr=%0d", rd, wr);
        end

        if (errors == 0)
            $display("PASS: tb_rgb_to_gray_pipe (%0d checks)", checks);
        else
            $display("FAIL: tb_rgb_to_gray_pipe (%0d errors / %0d checks)",
                     errors, checks);

        $finish;
    end

endmodule
