`timescale 1ns / 1ps

//==================================================
// Simulation Mode Selection
//==================================================

`ifdef GLS
    `include "./v4_4_window_generator_syn.v"
    `include "./sdf_audit/used_cells.v"
`else
    `include "./window_generator.v"
`endif

`timescale 1ns / 1ps


//==================================================
// Window Generator Testbench
// Version: V4.4
//
// Image size: 128 x 128
// Continuous input required.
//
// This testbench can be reused for:
// V4.1 - Step Counter Optimization
// V4.2 - Row/Column Counter Optimization
// V4.3 - Input Counter and FSM Optimization
// V4.4 - Simplified Window Ready and Coordinate Control
// V4.5 - Remove Dummy Data MUX
//
// External latency must remain unchanged.
//==================================================

module tb_window_generator_128x128;


//==================================================
// 1. Parameter Definition
//==================================================

localparam IMG_WIDTH    = 128;
localparam IMG_HEIGHT   = 128;
localparam DATA_WIDTH   = 8;

localparam FRAME_SIZE   =
    IMG_WIDTH * IMG_HEIGHT;

localparam CENTER_DELAY =
    IMG_WIDTH + 1;

localparam LATENCY =
    CENTER_DELAY + 1;

localparam EXPECTED_CYCLES =
    FRAME_SIZE + LATENCY;


// Must match the synthesis clock constraint.

localparam CYCLE = 20.0;

localparam TIMEOUT    = 1000;
localparam MAX_PRINT  = 20;
localparam TEST_COUNT = 11;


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
        "v4_4_window_generator_syn.sdf",
        DUT,
        ,
        "sdf_audit/used_cells_annotation.log"
    );

end

`endif


//==================================================
// 5. Reference Memory and Verification Variables
//==================================================

reg [DATA_WIDTH-1:0]
    image [0:FRAME_SIZE-1];


// Expected window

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


// Timing variables

integer cycle_count;

integer first_input_cycle;
integer first_output_cycle;

integer last_input_cycle;
integer last_output_cycle;


// Verification results

integer error_count;
integer total_error_count;

integer pass_count;
integer fail_count;


// Window center coordinates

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
// 7. Common Error Reporting Task
//==================================================

task report_error;

    input [8*160-1:0] message;

    begin

        if (error_count < MAX_PRINT)

            $display(
                "[ERROR][TC%0d][Cycle %0d] %0s",
                test_id,
                cycle_count,
                message
            );

        error_count = error_count + 1;

    end

endtask


//==================================================
// 8. Golden Reference Pixel Function
//==================================================
//
// Return zero for coordinates outside the image.
//
// This reference model does not depend on any
// internal counter, FSM or delay line in the DUT.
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
// 9. Expected Window Generation
//==================================================

task generate_expected_window;

    input integer index;

    integer r;
    integer c;

    begin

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
// 10. Image Pattern Generation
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

                        (k == (IMG_HEIGHT/2)*IMG_WIDTH
                               + IMG_WIDTH/2))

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
// 11. Reset DUT
//==================================================
//
// Only o_valid must be zero during reset.
//
// Output data and delay line storage are allowed
// to contain old data or unknown values.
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

        if (disturb_data)
            pixel_in = $random(disturbance_seed);

        else
            pixel_in = 0;


        // Hold reset for four clock cycles.

        for (k = 0; k < 4; k = k + 1) begin

            @(negedge clk);


            // Check reset behavior.

            if (o_valid !== 1'b0)

                report_error(
                    "o_valid is not zero during reset"
                );


            // Optional invalid data disturbance.

            if (disturb_data)
                pixel_in = $random(disturbance_seed);

            else
                pixel_in = 0;

        end


        // Reset verification counters.
        // Do not clear error_count here.

        input_count        = 0;
        output_count       = 0;

        cycle_count        = 0;

        first_input_cycle  = -1;
        first_output_cycle = -1;

        last_input_cycle   = -1;
        last_output_cycle  = -1;


        // Release reset at the falling edge.

        rst      = 1'b0;
        checking = 1'b1;

    end

endtask


//==================================================
// 12. Wait Before Input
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
// 13. Continuous Image Transmission
//==================================================

task send_image;

    input integer disturb_data;

    integer k;

    begin

        // Send all real pixels continuously.

        for (k = 0; k < FRAME_SIZE; k = k + 1) begin

            @(negedge clk);

            i_valid  = 1'b1;
            pixel_in = image[k];

        end


        // Finish input transmission.

        @(negedge clk);

        i_valid = 1'b0;

        if (disturb_data)
            pixel_in = $random(disturbance_seed);

        else
            pixel_in = 0;

    end

endtask


//==================================================
// 14. Window Data Comparison
//==================================================

task compare_window;

    input integer index;

    begin

        generate_expected_window(index);

        center_row = index / IMG_WIDTH;
        center_col = index % IMG_WIDTH;


        // Case inequality detects X and Z.

        if ({w0,w1,w2,w3,w4,w5,w6,w7,w8}

            !==

            {exp_w0,exp_w1,exp_w2,
             exp_w3,exp_w4,exp_w5,
             exp_w6,exp_w7,exp_w8}) begin

            if (error_count < MAX_PRINT) begin

                $display("");
                $display("--------------------------------");

                $display(
                    "[FAIL] TC%0d, Window %0d",
                    test_id,
                    index
                );

                $display(
                    "Row=%0d, Col=%0d",
                    center_row,
                    center_col
                );

                $display("Expected:");

                $display("%0d %0d %0d",
                    exp_w0,exp_w1,exp_w2);

                $display("%0d %0d %0d",
                    exp_w3,exp_w4,exp_w5);

                $display("%0d %0d %0d",
                    exp_w6,exp_w7,exp_w8);


                $display("Actual:");

                $display("%0d %0d %0d",w0,w1,w2);

                $display("%0d %0d %0d",w3,w4,w5);

                $display("%0d %0d %0d",w6,w7,w8);

                $display("--------------------------------");

            end

            error_count = error_count + 1;

        end

    end

endtask


//==================================================
// 15. Input and Output Monitor
//==================================================
//
// Sample at the positive clock edge, before NBA
// updates, as a downstream synchronous module would.
//
// Input stimulus changes at the negative edge.
//
//==================================================

always @(posedge clk) begin

    if (!rst && checking) begin

        cycle_count = cycle_count + 1;


        //------------------------------------------
        // A. Input monitoring
        //------------------------------------------

        if (i_valid === 1'b1) begin

            if (input_count == 0)

                first_input_cycle = cycle_count;

            else if (cycle_count !=
                     last_input_cycle + 1)

                report_error(
                    "Input stream is not continuous"
                );


            last_input_cycle = cycle_count;

            input_count = input_count + 1;


            if (input_count > FRAME_SIZE)

                report_error(
                    "Extra input pixel"
                );

        end


        else if (i_valid === 1'b0) begin

            if ((input_count > 0) &&
                (input_count < FRAME_SIZE))

                report_error(
                    "Input bubble detected"
                );

        end

        else begin

            report_error(
                "i_valid is X or Z"
            );

        end


        //------------------------------------------
        // B. Exact o_valid timing verification
        //------------------------------------------

        if (first_input_cycle < 0) begin

            if (o_valid !== 1'b0)

                report_error(
                    "Output valid before first input"
                );

        end

        else begin

            if ((cycle_count >=
                 first_input_cycle + LATENCY) &&

                (cycle_count <
                 first_input_cycle +
                 LATENCY + FRAME_SIZE)) begin


                // Expected valid output cycle.

                if (o_valid !== 1'b1)

                    report_error(
                        "Missing or unknown o_valid"
                    );

            end

            else begin


                // Expected invalid output cycle.

                if (o_valid !== 1'b0)

                    report_error(
                        "Unexpected or unknown o_valid"
                    );

            end

        end


        //------------------------------------------
        // C. Output window verification
        //------------------------------------------

        if (o_valid === 1'b1) begin

            if (output_count == 0)

                first_output_cycle = cycle_count;

            else if (cycle_count !=
                     last_output_cycle + 1)

                report_error(
                    "Unexpected output bubble"
                );


            if (output_count >= FRAME_SIZE)

                report_error(
                    "Extra output window"
                );

            else begin

                compare_window(output_count);


                // Progress information.

                if ((output_count+1) % 4096 == 0)

                    $display(
                        "Checked %0d / %0d windows",
                        output_count+1,
                        FRAME_SIZE
                    );

            end


            last_output_cycle = cycle_count;

            output_count = output_count + 1;

        end

    end

end


//==================================================
// 16. Wait for Completion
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


        if (output_count < FRAME_SIZE)

            report_error(
                "Timeout waiting for output windows"
            );


        //------------------------------------------
        // Observe DONE behavior for 20 cycles.
        //------------------------------------------

        for (k = 0; k < 20; k = k + 1) begin

            @(negedge clk);

            i_valid = 1'b0;

            if (disturb_data)
                pixel_in = $random(disturbance_seed);

            else
                pixel_in = 0;

        end


        // Stop checking at the falling edge.

        checking = 1'b0;

    end

endtask


//==================================================
// 17. Final Test Verification
//==================================================

task finish_test;

    integer first_latency;
    integer flush_latency;
    integer processing_cycles;

    begin

        first_latency     = -1;
        flush_latency     = -1;
        processing_cycles = -1;


        //------------------------------------------
        // Calculate timing results.
        //------------------------------------------

        if ((first_input_cycle >= 0) &&
            (first_output_cycle >= 0))

            first_latency =
                first_output_cycle -
                first_input_cycle;


        if ((last_input_cycle >= 0) &&
            (last_output_cycle >= 0))

            flush_latency =
                last_output_cycle -
                last_input_cycle;


        if ((first_input_cycle >= 0) &&
            (last_output_cycle >= 0))

            processing_cycles =
                last_output_cycle -
                first_input_cycle + 1;


        //------------------------------------------
        // Input/output count check
        //------------------------------------------

        if (input_count != FRAME_SIZE)

            report_error(
                "Incorrect total input count"
            );


        if (output_count != FRAME_SIZE)

            report_error(
                "Incorrect total output count"
            );


        //------------------------------------------
        // Exact latency checks
        //------------------------------------------

        if (first_latency != LATENCY)

            report_error(
                "Incorrect first output latency"
            );


        if (flush_latency != LATENCY)

            report_error(
                "Incorrect flush latency"
            );


        if (processing_cycles != EXPECTED_CYCLES)

            report_error(
                "Incorrect total processing cycles"
            );


        //------------------------------------------
        // DONE check
        //------------------------------------------

        if (o_valid !== 1'b0)

            report_error(
                "o_valid not zero after DONE"
            );


        //------------------------------------------
        // Test case summary
        //------------------------------------------

        $display("");

        $display(
            "---------- TC%0d Summary ----------",
            test_id
        );

        $display(
            "Input Count       : %0d",
            input_count
        );

        $display(
            "Output Count      : %0d",
            output_count
        );

        $display(
            "First Latency     : %0d cycles",
            first_latency
        );

        $display(
            "Flush Latency     : %0d cycles",
            flush_latency
        );

        $display(
            "Processing Cycles : %0d",
            processing_cycles
        );

        $display(
            "Processing Time   : %0.3f ns",
            processing_cycles * CYCLE
        );

        $display(
            "Error Count       : %0d",
            error_count
        );


        //------------------------------------------
        // PASS / FAIL
        //------------------------------------------

        if (error_count == 0) begin

            $display("TC%0d PASS",test_id);

            pass_count = pass_count + 1;

        end

        else begin

            $display("TC%0d FAIL",test_id);

            fail_count = fail_count + 1;

        end


        total_error_count =
            total_error_count + error_count;

    end

endtask


//==================================================
// 18. Run Normal Test Case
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


        // Prepare reference image.

        generate_image(pattern_type);


        // Reset DUT.

        reset_dut(disturb_data);


        // Optional idle cycles.

        wait_before_input(
            idle_cycles,
            disturb_data
        );


        // Send continuous image.

        send_image(disturb_data);


        // Wait for remaining output windows.

        wait_for_completion(disturb_data);


        // Final verification.

        finish_test;

    end

endtask


//==================================================
// 19. Mid-frame Reset Test
//==================================================
//
// Interrupt an all-255 frame after 8192 pixels.
//
// Reset the control logic, then transmit a complete
// all-zero frame.
//
// Verify that the new frame is processed correctly
// without being affected by the interrupted frame.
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

        $display(
            "Starting TC%0d: Mid-frame Reset",
            test_id
        );

        $display("========================================");


        //------------------------------------------
        // Prepare the initial all-255 image.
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
        // Check interrupted frame.
        //------------------------------------------

        @(negedge clk);

        if (input_count != FRAME_SIZE/2)

            report_error(
                "Incorrect partial frame input count"
            );


        if (output_count != FRAME_SIZE/2-LATENCY)

            report_error(
                "Incorrect partial frame output count"
            );


        $display(
            "Interrupted after %0d input pixels",
            input_count
        );

        $display(
            "Generated %0d windows before reset",
            output_count
        );


        //------------------------------------------
        // Abandon the current frame.
        //------------------------------------------

        checking = 1'b0;

        i_valid = 1'b0;

        pixel_in =
            $random(disturbance_seed);


        //------------------------------------------
        // Reset control logic.
        //------------------------------------------

        reset_dut(1);


        //------------------------------------------
        // Prepare a new all-zero image.
        //------------------------------------------

        generate_image(3);


        //------------------------------------------
        // Optional delayed restart.
        //------------------------------------------

        wait_before_input(7,1);


        //------------------------------------------
        // Transmit and verify the new frame.
        //------------------------------------------

        send_image(1);

        wait_for_completion(1);

        finish_test;

    end

endtask


//==================================================
// 20. Main Test Sequence
//==================================================

initial begin

    rst       = 1'b1;
    i_valid   = 1'b0;
    pixel_in  = 0;

    checking = 1'b0;

    test_id = 0;

    input_count  = 0;
    output_count = 0;
    cycle_count  = 0;

    first_input_cycle  = -1;
    first_output_cycle = -1;

    last_input_cycle   = -1;
    last_output_cycle  = -1;

    error_count       = 0;
    total_error_count = 0;

    pass_count = 0;
    fail_count = 0;

    seed             = 12345;
    disturbance_seed = 54321;


    $display("========================================");
    $display(" Window Generator V4.4 Testbench");

`ifdef GLS

    $display(" Simulation Mode: Gate-Level + SDF");

`else

    $display(" Simulation Mode: RTL");

`endif

    $display(
        " Clock Period: %0.3f ns",
        CYCLE
    );

    $display(" Image Size: 128 x 128");
    $display(" Continuous Input Required");
    $display("========================================");


    //----------------------------------------------
    // TC01: Sequential image
    //----------------------------------------------

    run_test(1,0,0,0);


    //----------------------------------------------
    // TC02: Random image
    //----------------------------------------------

    run_test(2,1,0,0);


    //----------------------------------------------
    // TC03: All 255
    //----------------------------------------------

    run_test(3,2,0,0);


    //----------------------------------------------
    // TC04: All zero
    //----------------------------------------------

    run_test(4,3,0,0);


    //----------------------------------------------
    // TC05: Checkerboard
    //----------------------------------------------

    run_test(5,4,0,0);


    //----------------------------------------------
    // TC06: Vertical edge
    //----------------------------------------------

    run_test(6,5,0,0);


    //----------------------------------------------
    // TC07: Horizontal edge
    //----------------------------------------------

    run_test(7,6,0,0);


    //----------------------------------------------
    // TC08: Corner and center impulses
    //----------------------------------------------

    run_test(8,7,0,0);


    //----------------------------------------------
    // TC09: Delayed start
    //----------------------------------------------

    run_test(9,0,300,0);


    //----------------------------------------------
    // TC10: Invalid data disturbance
    //----------------------------------------------

    run_test(10,1,300,1);


    //----------------------------------------------
    // TC11: Mid-frame reset
    //----------------------------------------------

    run_midframe_reset_test(11);


    //----------------------------------------------
    // Final test summary
    //----------------------------------------------

    $display("");
    $display("========================================");
    $display("     V4.4 128x128 TESTBENCH FINAL RESULT");
    $display("========================================");

    $display(
        "Passed Tests : %0d",
        pass_count
    );

    $display(
        "Failed Tests : %0d",
        fail_count
    );

    $display(
        "Total Errors : %0d",
        total_error_count
    );


    if ((pass_count == TEST_COUNT) &&
        (fail_count == 0) &&
        (total_error_count == 0))

        $display("ALL PASS");

    else

        $display("TEST FAILED");


    $display("========================================");

    $finish;

end


//==================================================
// 21. Global Simulation Timeout
//==================================================

initial begin

    #(CYCLE * 1000000);

    $display("[ERROR] Global simulation timeout");

    $display("TEST FAILED");

    $finish;

end


//==================================================
// 22. FSDB Waveform Dump
//==================================================

`ifdef DUMP_WAVE

initial begin

`ifdef GLS

    $fsdbDumpfile(
        "window_v4_4_128x128_syn.fsdb"
    );

    $fsdbDumpvars(
        1,
        tb_window_generator_128x128
    );

`else

    $fsdbDumpfile(
        "window_v4_4_128x128_rtl.fsdb"
    );

    $fsdbDumpvars(
        0,
        tb_window_generator_128x128
    );

`endif

end

`endif

endmodule