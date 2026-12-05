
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

wire [DATA_WIDTH-1:0] w0, w1, w2;
wire [DATA_WIDTH-1:0] w3, w4, w5;
wire [DATA_WIDTH-1:0] w6, w7, w8;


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

reg [DATA_WIDTH-1:0] exp_w0, exp_w1, exp_w2;
reg [DATA_WIDTH-1:0] exp_w3, exp_w4, exp_w5;
reg [DATA_WIDTH-1:0] exp_w6, exp_w7, exp_w8;

integer input_count;
integer output_count;

integer cycle_count;

integer first_input_cycle;
integer first_output_cycle;

integer last_input_cycle;
integer last_output_cycle;

integer fill_bubble_count;

integer error_count;
integer total_error_count;

integer pass_count;
integer fail_count;

integer test_id;
integer seed;

integer center_row;
integer center_col;

reg checking;
reg bubble_mode;


//==================================================
// 5. Clock Generation
//==================================================

initial clk = 1'b0;

always #(CYCLE / 2.0)
    clk = ~clk;


//==================================================
// 6. Reference Pixel Function
//==================================================

// Return zero when the requested position is
// outside the original image.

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
// 7. Generate Expected Window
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
// 8. Image Pattern Generation
//==================================================

task generate_image;

    input integer pattern_type;

    integer k;
    integer r;

    begin

        for (k = 0; k < FRAME_SIZE; k = k + 1) begin

            case (pattern_type)

                // Sequential image: 1 ~ 16
                0: image[k] = k + 1;

                // Random image
                1: image[k] = $random(seed);

                // All 255
                2: image[k] = 8'd255;

                // All zero
                3: image[k] = 8'd0;

                default: image[k] = k + 1;

            endcase

        end


        // Print the original image.

        $display("Original Image:");

        for (r = 0; r < IMG_HEIGHT; r = r + 1) begin

            $display("%3d %3d %3d %3d",

                image[r*IMG_WIDTH],
                image[r*IMG_WIDTH+1],
                image[r*IMG_WIDTH+2],
                image[r*IMG_WIDTH+3]

            );

        end

    end

endtask


//==================================================
// 9. Reset Task
//==================================================

task reset_dut;

    begin

        @(negedge clk);

        checking = 1'b0;

        rst      = 1'b1;
        i_valid  = 1'b0;
        pixel_in = 0;

        error_count = 0;


        // Hold reset for four clock cycles.

        repeat (4) begin

            @(negedge clk);

            // V2 reset verification:
            // Data may be X, but o_valid must be zero.

            if (o_valid !== 1'b0) begin

                $display(
                    "[ERROR] o_valid is not zero during reset"
                );

                error_count = error_count + 1;

            end

        end


        // Reset verification counters.

        input_count        = 0;
        output_count       = 0;
        cycle_count        = 0;

        first_input_cycle  = -1;
        first_output_cycle = -1;

        last_input_cycle   = -1;
        last_output_cycle  = -1;

        fill_bubble_count  = 0;


        // Release reset at the falling edge.

        rst      = 1'b0;
        checking = 1'b1;

    end

endtask


//==================================================
// 10. Send Image Task
//==================================================

task send_image;

    input integer enable_bubble;

    integer k;

    begin

        for (k = 0; k < FRAME_SIZE; k = k + 1) begin

            @(negedge clk);


            //--------------------------------------
            // Insert directed valid bubbles.
            //--------------------------------------

            if (enable_bubble &&
                ((k == 2)  ||
                 (k == 7)  ||
                 (k == 10) ||
                 (k == 15))) begin

                i_valid  = 1'b0;
                pixel_in = 8'hXX;

                repeat (2)
                    @(negedge clk);

            end


            //--------------------------------------
            // Send the current real pixel.
            //--------------------------------------

            i_valid  = 1'b1;
            pixel_in = image[k];

        end


        // Finish real input transmission.

        @(negedge clk);

        i_valid  = 1'b0;
        pixel_in = 8'hXX;

    end

endtask


//==================================================
// 11. Input and Output Monitor
//==================================================

always @(posedge clk) begin

    if (!rst && checking) begin

        cycle_count = cycle_count + 1;


        //------------------------------------------
        // Input monitoring
        //------------------------------------------

        if (i_valid === 1'b1) begin

            if (input_count == 0)
                first_input_cycle = cycle_count;

            last_input_cycle = cycle_count;

            input_count = input_count + 1;

        end

        else if ((first_input_cycle >= 0) &&
                 (input_count <= CENTER_DELAY) &&
                 (input_count < FRAME_SIZE)) begin

            fill_bubble_count = fill_bubble_count + 1;

        end


        //------------------------------------------
        // Check unknown valid signal.
        //------------------------------------------

        if ((o_valid !== 1'b0) &&
            (o_valid !== 1'b1)) begin

            $display("[ERROR] o_valid is X or Z");

            error_count = error_count + 1;

        end


        //------------------------------------------
        // Output monitoring
        //------------------------------------------

        if (o_valid === 1'b1) begin

            if (output_count == 0)
                first_output_cycle = cycle_count;


            // Detect additional unexpected windows.

            if (output_count >= FRAME_SIZE) begin

                $display("[ERROR] Extra output window");

                error_count = error_count + 1;

            end

            else begin

                generate_expected_window(output_count);

                center_row = output_count / IMG_WIDTH;
                center_col = output_count % IMG_WIDTH;


                //----------------------------------
                // Compare all nine window pixels.
                //
                // Case inequality detects X and Z.
                //----------------------------------

                $display("--------------------------------");

                $display(
                    "Window %0d, Row=%0d, Col=%0d",
                    output_count,
                    center_row,
                    center_col
                );

                if ({w0,w1,w2,w3,w4,w5,w6,w7,w8} !==

                    {exp_w0,exp_w1,exp_w2,
                     exp_w3,exp_w4,exp_w5,
                     exp_w6,exp_w7,exp_w8}) begin

                    $display("[FAIL] Window mismatch");

                    $display("Expected:");

                    $display("%3d %3d %3d",
                        exp_w0, exp_w1, exp_w2);

                    $display("%3d %3d %3d",
                        exp_w3, exp_w4, exp_w5);

                    $display("%3d %3d %3d",
                        exp_w6, exp_w7, exp_w8);

                    $display("Actual:");

                    $display("%3d %3d %3d", w0,w1,w2);
                    $display("%3d %3d %3d", w3,w4,w5);
                    $display("%3d %3d %3d", w6,w7,w8);

                    error_count = error_count + 1;

                end

                else begin

                    $display("[PASS]");

                    $display("%3d %3d %3d", w0,w1,w2);
                    $display("%3d %3d %3d", w3,w4,w5);
                    $display("%3d %3d %3d", w6,w7,w8);

                end


                //----------------------------------
                // First output latency check
                //----------------------------------

                if (output_count == 0) begin

                    if ((first_output_cycle -
                         first_input_cycle) !=
                         (LATENCY + fill_bubble_count)) begin

                        $display(
                            "[ERROR] Incorrect first latency"
                        );

                        error_count = error_count + 1;

                    end

                end


                //----------------------------------
                // Continuous output check
                //----------------------------------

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
// 12. Run Individual Test Case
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

        $display(
            "Starting TC%0d, Pattern=%0d, Bubble=%0d",
            test_id, pattern_type, enable_bubble
        );

        $display("========================================");

        generate_image(pattern_type);

        reset_dut;

        send_image(enable_bubble);


        //------------------------------------------
        // Wait for the remaining output windows.
        //------------------------------------------

        wait_cycles = 0;

        while ((output_count < FRAME_SIZE) &&
               (wait_cycles < TIMEOUT)) begin

            @(negedge clk);

            wait_cycles = wait_cycles + 1;

        end


        //------------------------------------------
        // Check for extra outputs.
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

            $display("[ERROR] Invalid DONE behavior");

            error_count = error_count + 1;

        end

        if ((output_count == FRAME_SIZE) &&
            (last_output_cycle - last_input_cycle != LATENCY)) begin

            $display("[ERROR] Incorrect flush latency");

            error_count = error_count + 1;

        end


        //------------------------------------------
        // Test summary
        //------------------------------------------

        $display("");
        $display("---------- TC%0d Summary ----------", test_id);

        $display("Input Count       : %0d", input_count);
        $display("Output Count      : %0d", output_count);

        $display(
            "First Latency     : %0d cycles",
            first_output_cycle - first_input_cycle
        );

        $display(
            "Flush Latency     : %0d cycles",
            last_output_cycle - last_input_cycle
        );

        $display(
            "Processing Cycles : %0d",
            last_output_cycle - first_input_cycle + 1
        );

        $display("Error Count       : %0d", error_count);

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
// 13. Main Test Sequence
//==================================================

initial begin

    rst               = 1'b1;
    i_valid           = 1'b0;
    pixel_in          = 0;

    checking          = 1'b0;
    bubble_mode       = 1'b0;

    total_error_count = 0;
    pass_count        = 0;
    fail_count        = 0;

    seed = 12345;


    // TC01: Sequential image

    run_test(1, 0, 0);


    // TC02: Sequential image with bubbles

    run_test(2, 0, 1);


    // TC03: Random image with bubbles

    run_test(3, 1, 1);


    // TC04: All 255

    run_test(4, 2, 0);


    // TC05: All zero

    run_test(5, 3, 0);


    //----------------------------------------------
    // Final result
    //----------------------------------------------

    $display("");
    $display("========================================");
    $display("       V2 4x4 TESTBENCH FINAL RESULT");
    $display("========================================");

    $display("Passed Tests : %0d", pass_count);
    $display("Failed Tests : %0d", fail_count);
    $display("Total Errors : %0d", total_error_count);

    if ((total_error_count == 0) &&
        (pass_count == 5))

        $display("ALL PASS");

    else

        $display("TEST FAILED");

    $display("========================================");

    $finish;

end


//==================================================
// 14. Global Simulation Timeout
//==================================================

initial begin

    #(CYCLE * 10000);

    $display("[ERROR] Global simulation timeout");

    $finish;

end


//==================================================
// 15. FSDB Waveform Dump
//==================================================

`ifdef DUMP_WAVE

initial begin

    $fsdbDumpfile("window_v2_4x4.fsdb");

    $fsdbDumpvars(0, tb_window_generator_4x4);

    $fsdbDumpMDA;

end

`endif

endmodule
