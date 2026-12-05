`timescale 1ns/1ps
`include "./window_generator.v"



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

// Modify this value according to synthesis constraint.
localparam CYCLE        = 20;

localparam TIMEOUT      = 1000;
localparam MAX_PRINT    = 20;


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

    // Gate-level netlist does not require parameters.

    window_generator DUT (

`else

    // RTL simulation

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

integer center_row;
integer center_col;

integer test_id;
integer seed;

reg checking;
reg bubble_mode;


//==================================================
// 6. Clock Generation
//==================================================

initial clk = 1'b0;

always #(CYCLE / 2) clk = ~clk;




//==================================================
// 8. Reference Pixel Function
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
// 9. Generate Expected Window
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
                // Pattern 0: Sequential values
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
                // Pattern 7: Corner and center impulses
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
// 11. Reset Task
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

        last_input_cycle   = -1;
        last_output_cycle  = -1;

        fill_bubble_count  = 0;

        error_count        = 0;

        rst      = 1'b0;
        checking = 1'b1;

    end

endtask


//==================================================
// 12. Send Image Task
//==================================================

task send_image;

    input integer enable_bubble;

    integer k;

    begin

        for (k = 0; k < FRAME_SIZE; k = k + 1) begin

            @(negedge clk);


            //--------------------------------------
            // Directed bubble insertion
            //--------------------------------------

            if (enable_bubble &&
                ((k == 10) ||
                 (k == CENTER_DELAY) ||
                 (k == IMG_WIDTH*2) ||
                 (k == FRAME_SIZE/2) ||
                 (k == FRAME_SIZE-1))) begin

                i_valid  = 1'b0;
                pixel_in = 0;

                repeat (3)
                    @(negedge clk);

            end


            //--------------------------------------
            // Periodic bubble insertion
            //--------------------------------------

            if (enable_bubble &&
                (k > 0) &&
                ((k % 257) == 0)) begin

                i_valid  = 1'b0;
                pixel_in = 0;

                @(negedge clk);

            end


            //--------------------------------------
            // Send valid pixel
            //--------------------------------------

            i_valid  = 1'b1;
            pixel_in = image[k];

        end

        @(negedge clk);

        i_valid  = 1'b0;
        pixel_in = 0;

    end

endtask


//==================================================
// 13. Input and Output Monitor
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
        // Check unknown valid signal
        //------------------------------------------

        if ((o_valid !== 1'b0) &&
            (o_valid !== 1'b1)) begin

            if (error_count < MAX_PRINT)
                $display("[ERROR] o_valid is X or Z");

            error_count = error_count + 1;

        end


        //------------------------------------------
        // Output monitoring
        //------------------------------------------

        if (o_valid === 1'b1) begin

            if (output_count == 0)
                first_output_cycle = cycle_count;


            //--------------------------------------
            // Detect extra outputs
            //--------------------------------------

            if (output_count >= FRAME_SIZE) begin

                if (error_count < MAX_PRINT) begin

                    $display(
                        "[ERROR] Extra output at cycle %0d",
                        cycle_count
                    );

                end

                error_count = error_count + 1;

            end

            else begin

                generate_expected_window(output_count);

                center_row = output_count / IMG_WIDTH;
                center_col = output_count % IMG_WIDTH;


                //----------------------------------
                // Compare all nine pixels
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
                // First output latency check
                //----------------------------------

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


                //----------------------------------
                // Output continuity check
                //----------------------------------

                if (!bubble_mode && (output_count > 0)) begin

                    if (cycle_count != last_output_cycle + 1) begin

                        if (error_count < MAX_PRINT) begin

                            $display(
                                "[ERROR] Unexpected bubble at output %0d",
                                output_count
                            );

                        end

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
// 14. Run Individual Test Case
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
            test_id,
            pattern_type,
            enable_bubble
        );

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
        // Check for unexpected extra outputs
        //------------------------------------------

        repeat (20)
            @(negedge clk);

        checking = 1'b0;


        //------------------------------------------
        // Input count check
        //------------------------------------------

        if (input_count != FRAME_SIZE) begin

            $display("[ERROR] Incorrect input count");

            error_count = error_count + 1;

        end


        //------------------------------------------
        // Output count check
        //------------------------------------------

        if (output_count != FRAME_SIZE) begin

            $display("[ERROR] Incorrect output count");

            error_count = error_count + 1;

        end


        //------------------------------------------
        // DONE state check
        //------------------------------------------

        if (o_valid !== 1'b0) begin

            $display("[ERROR] o_valid remains high after DONE");

            error_count = error_count + 1;

        end


        //------------------------------------------
        // Flush latency check
        //------------------------------------------

        if ((output_count == FRAME_SIZE) &&
            (last_output_cycle - last_input_cycle !=
             LATENCY)) begin

            $display("[ERROR] Incorrect flush latency");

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
            "Processing Time   : %0d ns",
            (last_output_cycle -
             first_input_cycle + 1) * CYCLE
        );

        $display("Fill Bubbles      : %0d", fill_bubble_count);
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
// 15. Main Test Sequence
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

    seed              = 12345;


    //------------------------------------------
    // Continuous input tests
    //------------------------------------------

    // TC01: Sequential image
    run_test(1, 0, 0);

    // TC02: Random image
    run_test(2, 1, 0);

    // TC03: All-255 image
    run_test(3, 2, 0);

    // TC04: All-zero image
    run_test(4, 3, 0);

    // TC05: Checkerboard
    run_test(5, 4, 0);

    // TC06: Vertical edge
    run_test(6, 5, 0);

    // TC07: Horizontal edge
    run_test(7, 6, 0);

    // TC08: Corner and center impulses
    run_test(8, 7, 0);


    //------------------------------------------
    // Valid bubble tests
    //------------------------------------------

`ifndef NO_BUBBLE

    // TC09: Sequential image with bubbles
    run_test(9, 0, 1);

    // TC10: Random image with bubbles
    run_test(10, 1, 1);

`endif


    //------------------------------------------
    // Final result
    //------------------------------------------

    $display("");
    $display("========================================");
    $display("     128x128 TESTBENCH FINAL RESULT");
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
// 16. Global Simulation Timeout
//==================================================

initial begin

    #(CYCLE * 1000000);

    $display("[ERROR] Global simulation timeout");

    $finish;

end


	initial begin
			$fsdbDumpfile("window_baseline_.fsdb");
			$fsdbDumpvars(0,tb_window_generator_128x128);
			$fsdbDumpMDA;
		end
endmodule
