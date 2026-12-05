// ============================================================================
// Unit testbench : rgb_to_gray
// Owner          : Member A
//
// Self-checking: the DUT is compared against the direct integer formula.
// The module is combinational (0-cycle latency), so outputs are sampled 1 ns
// after the inputs are driven.
// ============================================================================
`timescale 1ns / 1ps

module tb_rgb_to_gray;

    reg         clk     = 1'b0;
    reg         rst     = 1'b1;
    reg         i_valid = 1'b0;
    reg  [23:0] rgb_in  = 24'd0;
    wire        o_valid;
    wire [7:0]  gray_out;

    integer checks = 0;
    integer errors = 0;
    integer i;
    reg [7:0] rr, gg, bb;
    reg [7:0] exp_gray;

    always #5 clk = ~clk;

    rgb_to_gray dut (
        .clk      (clk),
        .rst      (rst),
        .i_valid  (i_valid),
        .rgb_in   (rgb_in),
        .o_valid  (o_valid),
        .gray_out (gray_out)
    );

    task check_gray(input [7:0] tr, input [7:0] tg, input [7:0] tb);
        begin
            rgb_in  = {tr, tg, tb};
            i_valid = 1'b1;
            #1;
            exp_gray = (77 * tr + 150 * tg + 29 * tb) >> 8;
            checks = checks + 1;
            if (o_valid !== 1'b1) begin
                errors = errors + 1;
                $display("[FAIL] o_valid=%b expected 1 (r=%0d g=%0d b=%0d)",
                         o_valid, tr, tg, tb);
            end
            if (gray_out !== exp_gray) begin
                errors = errors + 1;
                $display("[FAIL] gray=%0d expected %0d (r=%0d g=%0d b=%0d)",
                         gray_out, exp_gray, tr, tg, tb);
            end
        end
    endtask

    initial begin
        repeat (4) @(posedge clk);
        rst = 1'b0;
        #1;

        // Directed cases.
        check_gray(8'd0,   8'd0,   8'd0);     // black
        check_gray(8'd255, 8'd255, 8'd255);   // white -> 255
        check_gray(8'd255, 8'd0,   8'd0);     // pure red
        check_gray(8'd0,   8'd255, 8'd0);     // pure green
        check_gray(8'd0,   8'd0,   8'd255);   // pure blue
        check_gray(8'd1,   8'd1,   8'd1);     // truncation: (256)>>8 = 1
        check_gray(8'd255, 8'd255, 8'd254);   // near-white
        check_gray(8'd20,  8'd20,  8'd20);    // appendix example
        check_gray(8'd255, 8'd0,   8'd0);     // appendix red impulse

        // Random vectors.
        for (i = 0; i < 20000; i = i + 1) begin
            rr = $random;
            gg = $random;
            bb = $random;
            check_gray(rr, gg, bb);
        end

        // Invalid cycle: o_valid must follow i_valid, data is don't-care.
        i_valid = 1'b0;
        rgb_in  = 24'hABCDEF;
        #1;
        checks = checks + 1;
        if (o_valid !== 1'b0) begin
            errors = errors + 1;
            $display("[FAIL] o_valid=%b expected 0 when i_valid=0", o_valid);
        end

        if (errors == 0)
            $display("PASS: tb_rgb_to_gray (%0d checks)", checks);
        else
            $display("FAIL: tb_rgb_to_gray (%0d errors / %0d checks)", errors, checks);

        $finish;
    end

endmodule
