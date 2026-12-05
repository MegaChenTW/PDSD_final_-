`timescale 1ns / 1ps

//==================================================
// Simulation Mode Selection
//==================================================

`ifdef GLS
    `include "./v3_2_window_generator_syn.v"
    `include "/mnt3/CBDK_IC_Contest_v2.1/Verilog/tsmc13.v"
`else
    `include "./window_generator.v"
`endif

`timescale 1ns / 1ps

//==================================================
// Window Generator Testbench
// Version: V3
//
// Supported architectures:
//   V3.1 - No Delay Line Shift Enable
//   V3.2 - No Output Register Enable
//
// Input requirement:
//   Once a frame starts, all 16384 pixels must
//   arrive in consecutive clock cycles.
//
// Verification:
//   1. Window pixel correctness
//   2. Zero padding
//   3. Input/output count
//   4. First output latency
//   5. Output continuity
//   6. Flush latency
//   7. Delayed input start
//   8. Invalid data disturbance
//   9. Mid-frame reset recovery
//==================================================

module tb_window_generator_128x128;


//==================================================
// 1. Parameter Definition
//==================================================

localparam IMG_WIDTH    = 128;
localparam IMG_HEIGHT   = 128;
localparam DATA_WIDTH   = 8;

localparam FRAME_SIZE   = IMG_WIDTH * IMG_HEIGHT;
localparam CENTER_DELAY = IMG_WIDTH + 1;
localparam LATENCY      = CENTER_DELAY + 1;

// Must match the synthesis clock constraint.

localparam CYCLE        = 20.0;

localparam TIMEOUT      = 1000;
localparam MAX_PRINT    = 20;
localparam TEST_COUNT   = 11;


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

`ifdef GLS

    window_generator DUT (

`else

    window_generator #(
        .IMG_WIDTH  (IMG_WIDTH),
        .IMG_HEIGHT (IMG_HEIGHT),
        .DATA_WIDTH (DATA_WIDTH)
    ) DUT (

`endif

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
// 4. SDF Annotation
//==================================================

`ifdef GLS

initial begin

    $sdf_annotate(
        "v3_2_window_generator_syn.sdf",
        DUT
    );

end

`endif


//==================================================
// 5. Image Memory and Verification Variables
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


// Input/output counters

integer input_count;
integer output_count;


// Timing measurement

integer cycle_count;

integer first_input_cycle;
integer first_output_cycle;

integer last_input_cycle;
integer last_output_cycle;


// Verification counters

integer error_count;
integer total_error_count;

integer pass_count;
integer fail_count;


// Current window coordinates

integer center_row;
integer center_col;


// Test control

integer test_id;
integer seed;
integer disturbance_seed;

reg checking;


//==================================================
// 6. Clock Generation
//==================================================

initial clk = 1'b0;

always #(CYCLE / 2.0)
    clk = ~clk;


//==================================================
// 7. Reference Pixel Function
//==================================================
//
// Direct coordinate-based golden reference.
//
// Return zero for positions outside the image.
// This model does not depend on the DUT architecture.
//
//==================================================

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

        // Convert linear index to center coordinates.

        r = index / IMG_WIDTH;
        c = index % IMG_WIDTH;


        // Top row

        exp_w0 = get_pixel(r-1, c-1);
        exp_w1 = get_pixel(r-1, c);
        exp_w2 = get_pixel(r-1, c+1);


        // Middle row

        exp_w3 = get_pixel(r, c-1);
        exp_w4 = get_pixel(r, c);
        exp_w5 = get_pixel(r, c+1);


        // Bottom row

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
    integer r;
    integer c;

    begin

        for (k = 0; k < FRAME_SIZE; k = k + 1) begin

            r = k / IMG_WIDTH;
            c = k % IMG_WIDTH;

            case (pattern_type)

                //----------------------------------
                // Pattern 0: Sequential image
                //----------------------------------

                0:
                    image[k] = k % 256;


                //----------------------------------
                // Pattern 1: Random image
                //----------------------------------

                1:
                    image[k] = $random(seed);


                //----------------------------------
                // Pattern 2: All 255
                //----------------------------------

                2:
                    image[k] = 8'd255;


                //----------------------------------
                // Pattern 3: All zero
                //----------------------------------

                3:
                    image[k] = 8'd0;


                //----------------------------------
                // Pattern 4: Checkerboard
                //----------------------------------

                4: begin

                    if ((r+c) % 2 == 0)
                        image[k] = 8'd255;

                    else
                        image[k] = 8'd0;

                end


                //----------------------------------
                // Pattern 5: Vertical edge
                //----------------------------------

                5: begin

                    if (c < IMG_WIDTH/2)
                        image[k] = 8'd0;

                    else
                        image[k] = 8'd255;

                end


                //----------------------------------
                // Pattern 6: Horizontal edge
                //----------------------------------

                6: begin

                    if (r < IMG_HEIGHT/2)
                        image[k] = 8'd0;

                    else
                        image[k] = 8'd255;

                end


                //----------------------------------
                // Pattern 7: Corner and center
                // impulses
                //----------------------------------

                7: begin

                    if ((k == 0) ||
                        (k == IMG_WIDTH-1) ||
                        (k == FRAME_SIZE-IMG_WIDTH) ||
                        (k == FRAME_SIZE-1) ||
                        (k == (IMG_HEIGHT/2)*IMG_WIDTH +
                               IMG_WIDTH/2))

                        image[k] = 8'd255;

                    else
                        image[k] = 8'd0;

                end


                default:
                    image[k] = k % 256;

            endcase

        end

    end

endtask


//==================================================
// 10. Reset Task
//==================================================
//
// V3 data registers do not have reset.
//
// The delay line may continue shifting during reset.
// Only the control registers and o_valid must reset.
//
//==================================================

task reset_dut;

    input integer disturb_data;

    integer k;

    begin

        @(negedge clk);

        checking = 1'b0;

        rst      = 1'b1;
        i_valid  = 1'b0;
        pixel_in = 0;


        // Hold reset for four clock cycles.

        for (k = 0; k < 4; k = k + 1) begin

            @(negedge clk);


            //--------------------------------------
            // Check reset behavior.
            //--------------------------------------

            if (o_valid !== 1'b0) begin

                if (error_count < MAX_PRINT)
                    $display(
                        "[ERROR] o_valid is not zero during reset"
                    );

                error_count = error_count + 1;

            end


            //--------------------------------------
            // Optional invalid data disturbance.
            //--------------------------------------

            if (disturb_data)
                pixel_in = $random(disturbance_seed);

            else
                pixel_in = 0;

        end


        //------------------------------------------
        // Reset verification counters.
        //
        // error_count is intentionally NOT cleared.
        // Reset-related errors must be preserved.
        //------------------------------------------

        input_count        = 0;
        output_count       = 0;

        cycle_count        = 0;

        first_input_cycle  = -1;
        first_output_cycle = -1;

        last_input_cycle   = -1;
        last_output_cycle  = -1;


        //------------------------------------------
        // Release reset at the falling edge.
        //------------------------------------------

        rst      = 1'b0;
        checking = 1'b1;

    end

endtask


//==================================================
// 11. Idle Waiting Task
//==================================================
//
// Test whether the DUT can wait before the first
// valid input pixel arrives.
//
// For V3, the physical delay line continues shifting,
// but the control logic must not generate windows.
//
//==================================================

task wait_before_input;

    input integer idle_cycles;
    input integer disturb_data;

    integer k;

    begin

        for (k = 0; k < idle_cycles; k = k + 1) begin

            @(negedge clk);

            i_valid = 1'b0;

            if (disturb_data)
                pixel_in = $random(disturbance_seed);

            else
                pixel_in = 0;

        end

    end

endtask


//==================================================
// 12. Send Image Task
//==================================================
//
// V3 requires continuous valid input.
//
// No bubbles are inserted after the first pixel.
//
//==================================================

task send_image;

    input integer disturb_data;

    integer k;

    begin

        //------------------------------------------
        // Send all real pixels continuously.
        //------------------------------------------

        for (k = 0; k < FRAME_SIZE; k = k + 1) begin

            @(negedge clk);

            i_valid  = 1'b1;
            pixel_in = image[k];

        end


        //------------------------------------------
        // Finish real input transmission.
        //------------------------------------------

        @(negedge clk);

        i_valid = 1'b0;

        if (disturb_data)
            pixel_in = $random(disturbance_seed);

        else
            pixel_in = 0;

    end

endtask


//==================================================
// 13. Input and Output Monitor
//==================================================
//
// Sample data at the rising clock edge.
//
// The output is checked only when o_valid is high.
// Invalid data is allowed to change continuously.
//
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

            else if (cycle_count != last_input_cycle + 1) begin

                if (error_count < MAX_PRINT)
                    $display(
                        "[ERROR] Input stream is not continuous"
                    );

                error_count = error_count + 1;

            end


            last_input_cycle = cycle_count;

            input_count = input_count + 1;

            if (input_count > FRAME_SIZE) begin

                if (error_count < MAX_PRINT)
                    $display("[ERROR] Extra input pixel");

                error_count = error_count + 1;

            end

        end

        else if ((input_count > 0) &&
                 (input_count < FRAME_SIZE)) begin

            if (error_count < MAX_PRINT)
                $display(
                    "[ERROR] Invalid input during active frame"
                );

            error_count = error_count + 1;

        end


        //------------------------------------------
        // Check unknown valid signal.
        //------------------------------------------

        if ((o_valid !== 1'b0) &&
            (o_valid !== 1'b1)) begin

            if (error_count < MAX_PRINT)
                $display("[ERROR] o_valid is X or Z");

            error_count = error_count + 1;

        end


        //------------------------------------------
        // No output is allowed before input starts.
        //------------------------------------------

        if ((first_input_cycle < 0) &&
            (o_valid === 1'b1)) begin

            if (error_count < MAX_PRINT)
                $display(
                    "[ERROR] Output generated before first input"
                );

            error_count = error_count + 1;

        end


        //------------------------------------------
        // Exact output-valid timing check.
        //
        // Continuous input must produce FRAME_SIZE
        // consecutive valid outputs.
        //------------------------------------------

        if (first_input_cycle >= 0) begin

            if ((cycle_count >=
                 first_input_cycle + LATENCY) &&

                (cycle_count <
                 first_input_cycle + LATENCY + FRAME_SIZE)) begin

                if (o_valid !== 1'b1) begin

                    if (error_count < MAX_PRINT)
                        $display(
                            "[ERROR] Missing valid at cycle %0d",
                            cycle_count
                        );

                    error_count = error_count + 1;

                end

            end

            else begin

                if (o_valid !== 1'b0) begin

                    if (error_count < MAX_PRINT)
                        $display(
                            "[ERROR] Unexpected valid at cycle %0d",
                            cycle_count
                        );

                    error_count = error_count + 1;

                end

            end

        end


        //------------------------------------------
        // Output monitoring
        //------------------------------------------

        if (o_valid === 1'b1) begin

            if (output_count == 0)
                first_output_cycle = cycle_count;


            //--------------------------------------
            // Detect extra outputs.
            //--------------------------------------

            if (output_count >= FRAME_SIZE) begin

                if (error_count < MAX_PRINT)
                    $display(
                        "[ERROR] Extra output at cycle %0d",
                        cycle_count
                    );

                error_count = error_count + 1;

            end

            else begin

                generate_expected_window(output_count);

                center_row = output_count / IMG_WIDTH;
                center_col = output_count % IMG_WIDTH;


                //----------------------------------
                // Compare all nine window pixels.
                //
                // Case inequality also detects X/Z.
                //----------------------------------

                if ({w0,w1,w2,w3,w4,w5,w6,w7,w8} !==

                    {exp_w0,exp_w1,exp_w2,
                     exp_w3,exp_w4,exp_w5,
                     exp_w6,exp_w7,exp_w8}) begin

                    if (error_count < MAX_PRINT) begin

                        $display("--------------------------------");

                        $display(
                            "[FAIL] Window %0d, Row=%0d, Col=%0d",
                            output_count,
                            center_row,
                            center_col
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

                    error_count = error_count + 1;

                end


                //----------------------------------
                // Output continuity check
                //----------------------------------

                if (output_count > 0) begin

                    if (cycle_count != last_output_cycle + 1) begin

                        if (error_count < MAX_PRINT)
                            $display(
                                "[ERROR] Unexpected output bubble at window %0d",
                                output_count
                            );

                        error_count = error_count + 1;

                    end

                end


                //----------------------------------
                // Progress information
                //----------------------------------

                if ((output_count + 1) % 4096 == 0) begin

                    $display(
                        "Checked %0d / %0d windows",
                        output_count + 1,
                        FRAME_SIZE
                    );

                end

            end


            last_output_cycle = cycle_count;

            output_count = output_count + 1;

        end

    end

end


//==================================================
// 14. Wait for Completion
//==================================================
//
// During flush, i_valid remains zero.
//
// External pixel_in may continue changing in the
// disturbance test. This must not affect valid output.
//
//==================================================

task wait_for_completion;

    input integer disturb_data;

    integer wait_cycles;
    integer k;

    begin

        wait_cycles = 0;


        //------------------------------------------
        // Wait for all output windows.
        //------------------------------------------

        while ((output_count < FRAME_SIZE) &&
               (wait_cycles < TIMEOUT)) begin

            @(negedge clk);

            i_valid = 1'b0;

            if (disturb_data)
                pixel_in = $random(disturbance_seed);

            else
                pixel_in = 0;

            wait_cycles = wait_cycles + 1;

        end


        //------------------------------------------
        // Observe DONE state for 20 cycles.
        //
        // Invalid output data is allowed to change,
        // but o_valid must remain zero.
        //------------------------------------------

        for (k = 0; k < 20; k = k + 1) begin

            @(negedge clk);

            i_valid = 1'b0;

            if (disturb_data)
                pixel_in = $random(disturbance_seed);

            else
                pixel_in = 0;

        end

        checking = 1'b0;

    end

endtask


//==================================================
// 15. Final Test Checks and Summary
//==================================================

task finish_test;

    begin

        //------------------------------------------
        // Input count check
        //------------------------------------------

        if (input_count != FRAME_SIZE) begin

            $display(
                "[ERROR] Incorrect input count: %0d",
                input_count
            );

            error_count = error_count + 1;

        end


        //------------------------------------------
        // Output count check
        //------------------------------------------

        if (output_count != FRAME_SIZE) begin

            $display(
                "[ERROR] Incorrect output count: %0d",
                output_count
            );

            error_count = error_count + 1;

        end


        //------------------------------------------
        // DONE state check
        //------------------------------------------

        if (o_valid !== 1'b0) begin

            $display(
                "[ERROR] o_valid is not zero after DONE"
            );

            error_count = error_count + 1;

        end


        //------------------------------------------
        // First output latency check
        //------------------------------------------

        if ((first_input_cycle < 0) ||
            (first_output_cycle < 0) ||

            (first_output_cycle -
             first_input_cycle != LATENCY)) begin

            $display("[ERROR] Incorrect first output latency");

            error_count = error_count + 1;

        end


        //------------------------------------------
        // Flush latency check
        //------------------------------------------

        if ((last_input_cycle < 0) ||
            (last_output_cycle < 0) ||

            (last_output_cycle -
             last_input_cycle != LATENCY)) begin

            $display("[ERROR] Incorrect flush latency");

            error_count = error_count + 1;

        end


        //------------------------------------------
        // Total processing cycle check
        //------------------------------------------

        if ((last_output_cycle -
             first_input_cycle + 1) !=

             (FRAME_SIZE + LATENCY)) begin

            $display(
                "[ERROR] Incorrect processing cycle count"
            );

            error_count = error_count + 1;

        end


        //------------------------------------------
        // Test case summary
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

        $display(
            "Processing Time   : %0.3f ns",
            (last_output_cycle -
             first_input_cycle + 1) * CYCLE
        );

        $display("Error Count       : %0d", error_count);


        //------------------------------------------
        // PASS / FAIL determination
        //------------------------------------------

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
// 16. Run Normal Test Case
//==================================================
//
// idle_cycles:
//   Number of waiting cycles before the first pixel.
//
// disturb_data:
//   Enable random invalid data during reset,
//   idle waiting, flush and DONE.
//
//==================================================

task run_test;

    input integer id;
    input integer pattern_type;
    input integer idle_cycles;
    input integer disturb_data;

    begin

        test_id     = id;
        error_count = 0;

        $display("");
        $display("========================================");

        $display(
            "Starting TC%0d, Pattern=%0d",
            test_id,
            pattern_type
        );

        $display(
            "Idle Cycles=%0d, Disturbance=%0d",
            idle_cycles,
            disturb_data
        );

        $display("========================================");


        //------------------------------------------
        // Prepare the reference image.
        //------------------------------------------

        generate_image(pattern_type);


        //------------------------------------------
        // Reset the DUT.
        //------------------------------------------

        reset_dut(disturb_data);


        //------------------------------------------
        // Optional delayed start.
        //------------------------------------------

        wait_before_input(
            idle_cycles,
            disturb_data
        );


        //------------------------------------------
        // Send one continuous frame.
        //------------------------------------------

        send_image(disturb_data);


        //------------------------------------------
        // Wait for flush and DONE.
        //------------------------------------------

        wait_for_completion(disturb_data);


        //------------------------------------------
        // Verify the complete frame.
        //------------------------------------------

        finish_test;

    end

endtask


//==================================================
// 17. Mid-frame Reset Test
//==================================================
//
// Send part of a frame, then assert reset before
// the frame completes.
//
// The delay line retains or shifts previous data,
// because V3 does not reset the datapath.
//
// After reset, transmit a new complete frame and
// verify that no old data affects its valid windows.
//
//==================================================

task run_midframe_reset_test;

    input integer id;

    integer k;

    begin

        test_id     = id;
        error_count = 0;

        $display("");
        $display("========================================");
        $display("Starting TC%0d: Mid-frame Reset", test_id);
        $display("========================================");


        //------------------------------------------
        // Prepare the first image.
        //
        // Use all 255 so residual old data is
        // easily distinguishable.
        //------------------------------------------

        generate_image(2);

        reset_dut(1);


        //------------------------------------------
        // Send half of the first frame.
        //------------------------------------------

        for (k = 0; k < FRAME_SIZE/2; k = k + 1) begin

            @(negedge clk);

            i_valid  = 1'b1;
            pixel_in = image[k];

        end


        //------------------------------------------
        // Verify that streaming has started.
        //------------------------------------------

        @(negedge clk);

        if (output_count <= 0) begin

            $display(
                "[ERROR] No output before mid-frame reset"
            );

            error_count = error_count + 1;

        end

        $display(
            "Interrupted after %0d input pixels",
            input_count
        );

        $display(
            "Generated %0d windows before reset",
            output_count
        );


        //------------------------------------------
        // Stop verification of the abandoned frame.
        //------------------------------------------

        checking = 1'b0;

        i_valid  = 1'b0;
        pixel_in = $random(disturbance_seed);


        //------------------------------------------
        // Reset the DUT in the middle of processing.
        //------------------------------------------

        reset_dut(1);


        //------------------------------------------
        // Prepare a new all-zero image.
        //
        // Any unmasked residual 255 pixels from
        // the first image will cause a mismatch.
        //------------------------------------------

        generate_image(3);


        //------------------------------------------
        // Wait before restarting.
        //------------------------------------------

        wait_before_input(7, 1);


        //------------------------------------------
        // Send the new complete frame.
        //------------------------------------------

        send_image(1);


        //------------------------------------------
        // Verify recovery after reset.
        //------------------------------------------

        wait_for_completion(1);

        finish_test;

    end

endtask


//==================================================
// 18. Main Test Sequence
//==================================================

initial begin

    rst               = 1'b1;
    i_valid           = 1'b0;
    pixel_in          = 0;

    checking          = 1'b0;

    input_count       = 0;
    output_count      = 0;
    cycle_count       = 0;

    error_count       = 0;
    total_error_count = 0;

    pass_count        = 0;
    fail_count        = 0;

    seed              = 12345;
    disturbance_seed  = 54321;


    $display("========================================");
    $display(" Window Generator V3 Testbench");

`ifdef GLS
    $display(" Simulation Mode: Gate-Level + SDF");
`else
    $display(" Simulation Mode: RTL");
`endif

    $display(" Clock Period: %0.3f ns", CYCLE);
    $display(" Continuous Input Required");
    $display("========================================");


    //----------------------------------------------
    // TC01: Sequential image
    //----------------------------------------------

    run_test(1, 0, 0, 0);


    //----------------------------------------------
    // TC02: Random image
    //----------------------------------------------

    run_test(2, 1, 0, 0);


    //----------------------------------------------
    // TC03: All 255
    //----------------------------------------------

    run_test(3, 2, 0, 0);


    //----------------------------------------------
    // TC04: All zero
    //----------------------------------------------

    run_test(4, 3, 0, 0);


    //----------------------------------------------
    // TC05: Checkerboard
    //----------------------------------------------

    run_test(5, 4, 0, 0);


    //----------------------------------------------
    // TC06: Vertical edge
    //----------------------------------------------

    run_test(6, 5, 0, 0);


    //----------------------------------------------
    // TC07: Horizontal edge
    //----------------------------------------------

    run_test(7, 6, 0, 0);


    //----------------------------------------------
    // TC08: Corner and center impulses
    //----------------------------------------------

    run_test(8, 7, 0, 0);


    //----------------------------------------------
    // TC09: Delayed start
    //
    // Wait 300 cycles before the first valid pixel.
    // This is longer than the entire delay line.
    //----------------------------------------------

    run_test(9, 0, 300, 0);


    //----------------------------------------------
    // TC10: Invalid data disturbance
    //
    // Random invalid data during reset, idle,
    // flushing and DONE.
    //----------------------------------------------

    run_test(10, 1, 300, 1);


    //----------------------------------------------
    // TC11: Mid-frame reset recovery
    //----------------------------------------------

    run_midframe_reset_test(11);


    //----------------------------------------------
    // Final test result
    //----------------------------------------------

    $display("");
    $display("========================================");
    $display("      V3 128x128 TESTBENCH FINAL RESULT");
    $display("========================================");

    $display("Passed Tests : %0d", pass_count);
    $display("Failed Tests : %0d", fail_count);
    $display("Total Errors : %0d", total_error_count);

    if ((total_error_count == 0) &&
        (pass_count == TEST_COUNT) &&
        (fail_count == 0))

        $display("ALL PASS");

    else

        $display("TEST FAILED");

    $display("========================================");

    $finish;

end


//==================================================
// 19. Global Simulation Timeout
//==================================================

initial begin

    #(CYCLE * 1000000);

    $display("[ERROR] Global simulation timeout");
    $display("TEST FAILED");

    $finish;

end


//==================================================
// 20. FSDB Waveform Dump
//==================================================

`ifdef DUMP_WAVE

initial begin

`ifdef GLS

    $fsdbDumpfile("window_v3_2_128x128_syn.fsdb");

    $fsdbDumpvars(
        1,
        tb_window_generator_128x128
    );

`else

    $fsdbDumpfile("window_v3_2_128x128.fsdb");

    $fsdbDumpvars(
        0,
        tb_window_generator_128x128
    );

`endif

end

`endif

endmodule