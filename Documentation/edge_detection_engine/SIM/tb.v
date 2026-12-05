`timescale 1ns/1ps
////////////////////////////////////////////////////////////////////////////////
// Do not change the following code except the clock period!!!
////////////////////////////////////////////////////////////////////////////////

////////////////////////////////////////////////////////////////////////////////
// RTL simulation commands:
//   ncverilog tb.v +access+r
////////////////////////////////////////////////////////////////////////////////
// GLS + SDF simulation commands:
//   ncverilog tb.v +access+r +define+GLS
////////////////////////////////////////////////////////////////////////////////



`ifdef GLS
  `include "../SYN/tsmc13.v"
  `include "../SYN/output/edge_detection_engine_syn.v"
`else
  `include "../RTL/edge_detection_engine.v"
`endif

// pat1, pat2 are mean. 
// pat3, pat4 are median.

module tb;

    localparam integer N = 16384;
    // change your clock period here !!!
    localparam real    CLK_PERIOD = 20.0;

    reg        clk;
    reg        rst;
    reg  [23:0] rgb_in;
    reg        i_valid;
    reg        mode;
    wire [7:0] edge_x;
    wire [7:0] edge_y;
    wire       o_valid;

    integer r_mem [0:N-1];
    integer g_mem [0:N-1];
    integer b_mem [0:N-1];
    integer gx_mem [0:N-1];
    integer gy_mem [0:N-1];

    integer fd, n, i, code, rr, gg, bb, ex, ey;
    integer got, err, shown;
    integer wait_cycles;
    integer nclk;
    integer c0, frame_cycles, total_cycles;
    integer exp_x, exp_y;

    edge_detection_engine u_dut (
        .clk     (clk),
        .rst     (rst),
        .rgb_in  (rgb_in),
        .i_valid (i_valid),
        .mode    (mode),
        .edge_x  (edge_x),
        .edge_y  (edge_y),
        .o_valid (o_valid)
    );

    initial begin
`ifdef GLS
        $display("SIM_MODE GLS");
        $display("SDF ../SYN/output/edge_detection_engine_syn.sdf");
        $sdf_annotate("../SYN/output/edge_detection_engine_syn.sdf", u_dut, "", "sdf_annotate.log", "MAXIMUM");
`else
        $display("SIM_MODE RTL");
`endif
        $fsdbDumpfile("edge_detection_engine.fsdb");
        $fsdbDumpvars(0, tb);
        $fsdbDumpMDA;
    end

    initial clk = 1'b0;
    always #(CLK_PERIOD/2.0) clk = ~clk;

    initial nclk = 0;
    always @(posedge clk) nclk = nclk + 1;

    task load_rgb;
        input integer which;
        begin
            if (which == 0)
                fd = $fopen("pattern/pat/pat1.pat", "r");
            else if (which == 1)
                fd = $fopen("pattern/pat/pat2.pat", "r");
            else if (which == 2)
                fd = $fopen("pattern/pat/pat3.pat", "r");
            else
                fd = $fopen("pattern/pat/pat4.pat", "r");
            if (fd == 0) begin
                $display("FAIL cannot open pat %0d", which + 1);
                $finish;
            end
            code = $fscanf(fd, "%d", n);
            if (code != 1 || n != N) begin
                $display("FAIL pat %0d header %0d, want %0d", which + 1, n, N);
                $finish;
            end
            for (i = 0; i < N; i = i + 1) begin
                code = $fscanf(fd, "%d %d %d", rr, gg, bb);
                if (code != 3) begin
                    $display("FAIL pat %0d short at pixel %0d", which + 1, i);
                    $finish;
                end
                r_mem[i] = rr;
                g_mem[i] = gg;
                b_mem[i] = bb;
            end
            $fclose(fd);
        end
    endtask

    task load_golden;
        input integer which;
        input mode_i;
        begin
            if (which == 0)
                fd = $fopen("pattern/golden/pat1.pat", "r");
            else if (which == 1)
                fd = $fopen("pattern/golden/pat2.pat", "r");
            else if (which == 2)
                fd = $fopen("pattern/golden/pat3.pat", "r");
            else
                fd = $fopen("pattern/golden/pat4.pat", "r");
            if (fd == 0) begin
                $display("FAIL cannot open golden pat %0d mode %0d", which + 1, mode_i);
                $finish;
            end
            code = $fscanf(fd, "%d", n);
            if (code != 1 || n != N) begin
                $display("FAIL golden header %0d, pat %0d mode %0d", n, which + 1, mode_i);
                $finish;
            end
            for (i = 0; i < N; i = i + 1) begin
                code = $fscanf(fd, "%d %d", ex, ey);
                if (code != 2) begin
                    $display("FAIL golden short at pixel %0d, pat %0d mode %0d", i, which + 1, mode_i);
                    $finish;
                end
                gx_mem[i] = ex;
                gy_mem[i] = ey;
            end
            $fclose(fd);
        end
    endtask

    task check_out;
        begin
            if (o_valid) begin
                exp_x = gx_mem[got] ? 255 : 0;
                exp_y = gy_mem[got] ? 255 : 0;
                if (edge_x !== exp_x[7:0] || edge_y !== exp_y[7:0]) begin
                    if (shown < 8) begin
                        $display("MISMATCH pat %0d mode %0d pix %0d (x=%0d y=%0d) got %0d %0d exp %0d %0d",
                                 which_q + 1, mode_q, got, got % 128, got / 128,
                                 edge_x, edge_y, exp_x, exp_y);
                        shown = shown + 1;
                    end
                    err = err + 1;
                end
                got = got + 1;
            end
        end
    endtask

    integer which_q, mode_q;

    task run_frame;
        input integer which;
        input mode_i;
        begin
            load_golden(which, mode_i);
            mode    = mode_i;
            rgb_in  = 24'd0;
            i_valid = 1'b0;
            rst     = 1'b1;
            repeat (4) @(posedge clk);
            @(negedge clk);
            rst = 1'b0;
            c0  = nclk;

            got         = 0;
            err         = 0;
            shown       = 0;
            wait_cycles = 0;


            which_q = which;
            mode_q  = mode_i;
            i_valid = 1'b1;
            for (i = 0; i < N; i = i + 1) begin
                rgb_in = {r_mem[i][7:0], g_mem[i][7:0], b_mem[i][7:0]};
                @(negedge clk);
                check_out;
            end
            rgb_in  = 24'd0;
            i_valid = 1'b0;

            while (got < N && wait_cycles < 200000) begin
                @(negedge clk);
                wait_cycles = wait_cycles + 1;
                check_out;
            end

            frame_cycles = nclk - c0;
            total_cycles = total_cycles + frame_cycles;

            if (got != N)
                $display("FAIL pat %0d mode %0d  valid %0d / %0d  cycles %0d",
                         which + 1, mode_i, got, N, frame_cycles);
            else if (err != 0)
                $display("FAIL pat %0d mode %0d  mismatch %0d / %0d  cycles %0d",
                         which + 1, mode_i, err, N, frame_cycles);
            else
                $display("PASS pat %0d mode %0d  %0d pixels  cycles %0d",
                         which + 1, mode_i, N, frame_cycles);
        end
    endtask

    initial begin
        total_cycles = 0;
        load_rgb(0);
        run_frame(0, 1'b0);
        load_rgb(1);
        run_frame(1, 1'b0);
        load_rgb(2);
        run_frame(2, 1'b1);
        load_rgb(3);
        run_frame(3, 1'b1);
        $display("TOTAL cycles %0d", total_cycles);
        $display("CLK_PERIOD %0.1f ns", CLK_PERIOD);
        $finish;
    end

endmodule
