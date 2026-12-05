`timescale 1ns / 1ps
`include "./window_generator.v"

module tb_window_generator_4x4;

//==================================================
// 1. Parameter Definition
//==================================================

localparam IMG_WIDTH    = 4;
localparam IMG_HEIGHT   = 4;
localparam DATA_WIDTH   = 8;

localparam FRAME_SIZE   = IMG_WIDTH * IMG_HEIGHT;
localparam CENTER_DELAY = IMG_WIDTH + 1;
localparam LATENCY      = CENTER_DELAY + 1;

localparam CYCLE        = 20;
localparam TIMEOUT      = 200;


//==================================================
// 2. Signal Declaration
//==================================================

reg clk;
reg rst;
reg i_valid;

reg [DATA_WIDTH-1:0] pixel_in;

wire o_valid;

wire [DATA_WIDTH-1:0] w0;
wire [DATA_WIDTH-1:0] w1;
wire [DATA_WIDTH-1:0] w2;
wire [DATA_WIDTH-1:0] w3;
wire [DATA_WIDTH-1:0] w4;
wire [DATA_WIDTH-1:0] w5;
wire [DATA_WIDTH-1:0] w6;
wire [DATA_WIDTH-1:0] w7;
wire [DATA_WIDTH-1:0] w8;


//==================================================
// 3. DUT Instantiation
//==================================================

window_generator #(
    .IMG_WIDTH  (IMG_WIDTH),
    .IMG_HEIGHT (IMG_HEIGHT),
    .DATA_WIDTH (DATA_WIDTH)
) DUT (
    .clk        (clk),
    .rst        (rst),
    .i_valid    (i_valid),
    .pixel_in   (pixel_in),

    .o_valid    (o_valid),

    .w0         (w0),
    .w1         (w1),
    .w2         (w2),
    .w3         (w3),
    .w4         (w4),
    .w5         (w5),
    .w6         (w6),
    .w7         (w7),
    .w8         (w8)
);


//==================================================
// 4. Image Memory and Verification Variables
//==================================================

reg [DATA_WIDTH-1:0] image [0:FRAME_SIZE-1];

reg [DATA_WIDTH-1:0] exp_w0;
reg [DATA_WIDTH-1:0] exp_w1;
reg [DATA_WIDTH-1:0] exp_w2;
reg [DATA_WIDTH-1:0] exp_w3;
reg [DATA_WIDTH-1:0] exp_w4;
reg [DATA_WIDTH-1:0] exp_w5;
reg [DATA_WIDTH-1:0] exp_w6;
reg [DATA_WIDTH-1:0] exp_w7;
reg [DATA_WIDTH-1:0] exp_w8;

integer input_count;
integer output_count;

integer cycle_count;
integer first_input_cycle;
integer first_output_cycle;
integer last_output_cycle;

integer fill_bubble_count;

integer error_count;
integer total_error_count;

integer pass_count;
integer fail_count;

integer center_row;
integer center_col;

integer test_id;
integer seed;

reg checking;
reg bubble_mode;
reg verbose;


//==================================================
// 5. Clock Generation
//==================================================

initial clk = 1'b0;

always #(CYCLE / 2) clk = ~clk;


//==================================================
// 6. Waveform Dump
//==================================================

initial begin
    $dumpfile("window_generator_4x4.vcd");
    $dumpvars(0, tb_window_generator_4x4);
end


//==================================================
// 7. Reference Pixel Function
//==================================================

// Return zero if the requested coordinate
// is outside the image boundary.

function [DATA_WIDTH-1:0] get_pixel;

    input integer r;
    input integer c;

    begin

        if ((r < 0) || (r >= IMG_HEIGHT) ||
            (c < 0) || (c >= IMG_WIDTH))

            get_pixel = {DATA_WIDTH{1'b0}};

        else

            get_pixel = image[r * IMG_WIDTH + c];

    end

endfunction


//==================================================
// 8. Generate Expected Window
//==================================================

task generate_expected_window;

    input integer index;

    integer r;
    integer c;

    begin

        r = index / IMG_WIDTH;
        c = index % IMG_WIDTH;

        exp_w0 = get_pixel(r-1, c-1);
        exp_w1 = get_pixel(r-1, c);
        exp_w2 = get_pixel(r-1, c+1);

        exp_w3 = get_pixel(r, c-1);
        exp_w4 = get_pixel(r, c);
        exp_w5 = get_pixel(r, c+1);

        exp_w6 = get_pixel(r+1, c-1);
        exp_w7 = get_pixel(r+1, c);
        exp_w8 = get_pixel(r+1, c+1);

    end

endtask


//==================================================
// 9. Image Pattern Generation
//==================================================

task generate_image;

    input integer pattern_type;

    integer k;

    begin

        for (k = 0; k < FRAME_SIZE; k = k + 1) begin

            case (pattern_type)

                0:
                    image[k] = k + 1;

                1:
                    image[k] = $random(seed);

                2:
                    image[k] = 8'd255;

                3:
                    image[k] = 8'd0;

                default:
                    image[k] = k + 1;

            endcase

        end

    end

endtask


//==================================================
// 10. Reset Task
//==================================================

task reset_dut;

    begin

        @(negedge clk);

        checking = 1'b0;

        rst      = 1'b1;
        i_valid  = 1'b0;
        pixel_in = 0;

        repeat (4)
            @(negedge clk);

        input_count        = 0;
        output_count       = 0;

        cycle_count        = 0;
        first_input_cycle  = -1;
        first_output_cycle = -1;
        last_output_cycle  = -1;

        fill_bubble_count  = 0;

        error_count        = 0;

        rst      = 1'b0;
        checking = 1'b1;

    end

endtask


//==================================================
// 11. Send Image Task
//==================================================

task send_image;

    input integer enable_bubble;

    integer k;

    begin

        for (k = 0; k < FRAME_SIZE; k = k + 1) begin

            @(negedge clk);

            // Insert bubbles during FILL and STREAM.
            // Also test a bubble before the final pixel.

            if (enable_bubble &&
                ((k == 2) ||
                 (k == 7) ||
                 (k == 10) ||
                 (k == FRAME_SIZE-1))) begin

                i_valid  = 1'b0;
                pixel_in = 8'hXX;

                repeat (2)
                    @(negedge clk);

            end

            i_valid  = 1'b1;
            pixel_in = image[k];

        end

        @(negedge clk);

        i_valid  = 1'b0;
        pixel_in = 8'hXX;

    end

endtask


//==================================================
// 12. Input and Output Monitor
//==================================================

// Sample signals BEFORE non-blocking assignments
// update the DUT registers at the rising edge.

always @(posedge clk) begin

    if (!rst && checking) begin

        cycle_count = cycle_count + 1;

        //--------------------------------------------------
        // Input monitoring
        //--------------------------------------------------

        if (i_valid === 1'b1) begin

            if (input_count == 0)
                first_input_cycle = cycle_count;

            input_count = input_count + 1;

        end

        else if ((first_input_cycle >= 0) &&
                 (input_count <= CENTER_DELAY) &&
                 (input_count < FRAME_SIZE)) begin

            fill_bubble_count = fill_bubble_count + 1;

        end


        //--------------------------------------------------
        // Check unknown output valid
        //--------------------------------------------------

        if ((o_valid !== 1'b0) &&
            (o_valid !== 1'b1)) begin

            $display("[ERROR] o_valid is X or Z");

            error_count = error_count + 1;

        end


        //--------------------------------------------------
        // Output monitoring
        //--------------------------------------------------

        if (o_valid === 1'b1) begin

            if (output_count == 0)
                first_output_cycle = cycle_count;


            // Check for extra output windows.

            if (output_count >= FRAME_SIZE) begin

                $display(
                    "[ERROR] Unexpected extra output at cycle %0d",
                    cycle_count
                );

                error_count = error_count + 1;

            end

            else begin

                generate_expected_window(output_count);

                center_row = output_count / IMG_WIDTH;
                center_col = output_count % IMG_WIDTH;


                //------------------------------------------
                // Compare all nine pixels
                //------------------------------------------

                if ({w0,w1,w2,w3,w4,w5,w6,w7,w8} !==
                    {exp_w0,exp_w1,exp_w2,
                     exp_w3,exp_w4,exp_w5,
                     exp_w6,exp_w7,exp_w8}) begin

                    error_count = error_count + 1;

                    $display("--------------------------------");
                    $display(
                        "[FAIL] Window %0d, Row=%0d, Col=%0d",
                        output_count, center_row, center_col
                    );

                    $display("Expected:");

                    $display("%0d %0d %0d",
                        exp_w0, exp_w1, exp_w2);
                    $display("%0d %0d %0d",
                        exp_w3, exp_w4, exp_w5);
                    $display("%0d %0d %0d",
                        exp_w6, exp_w7, exp_w8);

                    $display("Actual:");

                    $display("%0d %0d %0d", w0,w1,w2);
                    $display("%0d %0d %0d", w3,w4,w5);
                    $display("%0d %0d %0d", w6,w7,w8);

                end

                else if (verbose) begin

                    $display("--------------------------------");

                    $display(
                        "[PASS] Window %0d, Row=%0d, Col=%0d",
                        output_count, center_row, center_col
                    );

                    $display("%0d %0d %0d", w0,w1,w2);
                    $display("%0d %0d %0d", w3,w4,w5);
                    $display("%0d %0d %0d", w6,w7,w8);

                end


                //------------------------------------------
                // Check first output latency
                //------------------------------------------

                if (output_count == 0) begin

                    if ((first_output_cycle -
                         first_input_cycle) !=
                        (LATENCY + fill_bubble_count)) begin

                        $display(
                            "[ERROR] Incorrect first output latency"
                        );

                        error_count = error_count + 1;

                    end

                end


                //------------------------------------------
                // Check continuous output
                //------------------------------------------

                if (!bubble_mode && (output_count > 0)) begin

                    if (cycle_count != last_output_cycle + 1) begin

                        $display(
                            "[ERROR] Unexpected output bubble"
                        );

                        error_count = error_count + 1;

                    end

                end

            end

            last_output_cycle = cycle_count;

            output_count = output_count + 1;

        end

    end

end


//==================================================
// 13. Run Individual Test Case
//==================================================

task run_test;

    input integer id;
    input integer pattern_type;
    input integer enable_bubble;

    integer wait_cycles;

    begin

        test_id     = id;
        bubble_mode = enable_bubble;

        $display("");
        $display("========================================");
        $display("Starting TC%0d", test_id);
        $display("========================================");

        generate_image(pattern_type);

        reset_dut;

        send_image(enable_bubble);


        //------------------------------------------
        // Wait for all output windows
        //------------------------------------------

        wait_cycles = 0;

        while ((output_count < FRAME_SIZE) &&
               (wait_cycles < TIMEOUT)) begin

            @(negedge clk);

            wait_cycles = wait_cycles + 1;

        end


        //------------------------------------------
        // Continue checking for extra outputs
        //------------------------------------------

        repeat (10)
            @(negedge clk);

        checking = 1'b0;


        //------------------------------------------
        // Final checks
        //------------------------------------------

        if (input_count != FRAME_SIZE) begin

            $display("[ERROR] Incorrect input count");

            error_count = error_count + 1;

        end

        if (output_count != FRAME_SIZE) begin

            $display("[ERROR] Incorrect output count");

            error_count = error_count + 1;

        end

        if (o_valid !== 1'b0) begin

            $display("[ERROR] o_valid remains high after DONE");

            error_count = error_count + 1;

        end


        //------------------------------------------
        // Test case summary
        //------------------------------------------

        $display("");
        $display("---------- TC%0d Summary ----------", test_id);
        $display("Input Count     : %0d", input_count);
        $display("Output Count    : %0d", output_count);

        $display("First Latency   : %0d cycles",
            first_output_cycle - first_input_cycle);

        $display("Fill Bubbles    : %0d", fill_bubble_count);
        $display("Error Count     : %0d", error_count);

        if (error_count == 0) begin

            $display("TC%0d PASS", test_id);

            pass_count = pass_count + 1;

        end

        else begin

            $display("TC%0d FAIL", test_id);

            fail_count = fail_count + 1;

        end

        total_error_count =
            total_error_count + error_count;

    end

endtask


//==================================================
// 14. Main Test Sequence
//==================================================

initial begin

    rst               = 1'b1;
    i_valid           = 1'b0;
    pixel_in          = 0;

    checking          = 1'b0;
    bubble_mode       = 1'b0;

    verbose           = 1'b1;

    total_error_count = 0;
    pass_count        = 0;
    fail_count        = 0;

    seed              = 12345;


    // TC01: Sequential image, continuous input
    run_test(1, 0, 0);

    // TC02: Sequential image with valid bubbles
    run_test(2, 0, 1);

    // TC03: Random image with valid bubbles
    run_test(3, 1, 1);

    // TC04: All-255 image
    run_test(4, 2, 0);

    // TC05: All-zero image
    run_test(5, 3, 0);


    //------------------------------------------
    // Final result
    //------------------------------------------

    $display("");
    $display("========================================");
    $display("       4x4 TESTBENCH FINAL RESULT");
    $display("========================================");

    $display("Passed Tests : %0d", pass_count);
    $display("Failed Tests : %0d", fail_count);
    $display("Total Errors : %0d", total_error_count);

    if (total_error_count == 0)
        $display("ALL PASS");

    else
        $display("TEST FAILED");

    $display("========================================");

    $finish;

end


//==================================================
// 15. Global Simulation Timeout
//==================================================

initial begin

    #(CYCLE * 10000);

    $display("[ERROR] Global simulation timeout");

    $finish;

end
initial begin
			$fsdbDumpfile("window_baseline_4x4.fsdb");
			$fsdbDumpvars(0,tb_window_generator_4x4);
			$fsdbDumpMDA;
		end

endmodule