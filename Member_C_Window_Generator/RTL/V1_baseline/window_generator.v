
`timescale 1ns / 1ps

//==================================================
// Window Generator
// Version: V1 - Baseline
//
// Features:
//   1. Parameterized image size
//   2. Tapped delay line
//   3. 3x3 window generation
//   4. Zero padding
//   5. Valid bubble support
//   6. Automatic dummy shifting during flush
//   7. Asynchronous reset for all registers
//   8. One frame per reset
//
// Window arrangement:
//
//       w0  w1  w2
//       w3  w4  w5
//       w6  w7  w8
//
// w4 represents the center pixel.
//==================================================

module window_generator #(
    parameter IMG_WIDTH  = 128,
    parameter IMG_HEIGHT = 128,
    parameter DATA_WIDTH = 8
)(
    input                       clk,
    input                       rst,
    input                       i_valid,
    input      [DATA_WIDTH-1:0]  pixel_in,

    output reg                  o_valid,

    output reg [DATA_WIDTH-1:0]  w0,
    output reg [DATA_WIDTH-1:0]  w1,
    output reg [DATA_WIDTH-1:0]  w2,
    output reg [DATA_WIDTH-1:0]  w3,
    output reg [DATA_WIDTH-1:0]  w4,
    output reg [DATA_WIDTH-1:0]  w5,
    output reg [DATA_WIDTH-1:0]  w6,
    output reg [DATA_WIDTH-1:0]  w7,
    output reg [DATA_WIDTH-1:0]  w8
);


//==================================================
// 1. Parameter Definition
//==================================================

// Total number of real pixels in one image.

localparam FRAME_SIZE = IMG_WIDTH * IMG_HEIGHT;

// Maximum delay between the current input pixel
// and the top-left pixel of a 3x3 window.

localparam MAX_DELAY = 2 * IMG_WIDTH + 2;

// Delay between the current input pixel
// and the center pixel of a 3x3 window.

localparam CENTER_DELAY = IMG_WIDTH + 1;


// Verilog-2001 compatible bit-width calculation.
// Calculate ceil(log2(value)), with a minimum of 1.

function integer clog2;

    input integer value;
    integer temp;

    begin

        temp = value - 1;
        clog2 = 0;

        while (temp > 0) begin

            temp = temp >> 1;
            clog2 = clog2 + 1;

        end

        if (clog2 == 0)
            clog2 = 1;

    end

endfunction


// Counter bit widths

localparam INPUT_CNT_WIDTH =
    clog2(FRAME_SIZE + 1);

localparam STEP_CNT_WIDTH =
    clog2(FRAME_SIZE + CENTER_DELAY + 1);

localparam WINDOW_CNT_WIDTH =
    clog2(FRAME_SIZE);

localparam ROW_WIDTH = clog2(IMG_HEIGHT);
localparam COL_WIDTH = clog2(IMG_WIDTH);


//==================================================
// 2. FSM State Definition
//==================================================

// IDLE   : Wait for the first valid pixel.
// FILL   : Accumulate historical pixels.
// STREAM : Receive pixels and generate windows.
// FLUSH  : Generate remaining windows using dummy shifts.
// DONE   : All windows have been generated.

localparam [2:0] S_IDLE   = 3'd0;
localparam [2:0] S_FILL   = 3'd1;
localparam [2:0] S_STREAM = 3'd2;
localparam [2:0] S_FLUSH  = 3'd3;
localparam [2:0] S_DONE   = 3'd4;

reg [2:0] state;
reg [2:0] next_state;


//==================================================
// 3. Internal Signal Declaration
//==================================================

//--------------------------------------------------
// Pixel storage
//--------------------------------------------------

// D1 ~ D(MAX_DELAY): historical pixel registers.

reg [DATA_WIDTH-1:0] delay_line [1:MAX_DELAY];

// D0: current data entering the delay line.

wire [DATA_WIDTH-1:0] shift_data;


//--------------------------------------------------
// Counters
//--------------------------------------------------

// Number of received real pixels.

reg [INPUT_CNT_WIDTH-1:0] input_cnt;

// Number of completed shifts, including dummy shifts.

reg [STEP_CNT_WIDTH-1:0] step_cnt;

// Index of the window currently being generated.

reg [WINDOW_CNT_WIDTH-1:0] window_cnt;


//--------------------------------------------------
// Center pixel coordinates
//--------------------------------------------------

// Coordinates of the center pixel of the window
// currently being generated.

reg [ROW_WIDTH-1:0] row;
reg [COL_WIDTH-1:0] col;


//--------------------------------------------------
// Control signals
//--------------------------------------------------

// FSM state decoding.

wire receiving;
wire flushing;
wire done;

// Datapath control.

wire accept_input;
wire shift_en;
wire window_ready;


//--------------------------------------------------
// Boundary flags
//--------------------------------------------------

wire is_top;
wire is_bottom;
wire is_left;
wire is_right;


//--------------------------------------------------
// Raw window pixels before zero padding
//--------------------------------------------------

wire [DATA_WIDTH-1:0] raw_w0;
wire [DATA_WIDTH-1:0] raw_w1;
wire [DATA_WIDTH-1:0] raw_w2;

wire [DATA_WIDTH-1:0] raw_w3;
wire [DATA_WIDTH-1:0] raw_w4;
wire [DATA_WIDTH-1:0] raw_w5;

wire [DATA_WIDTH-1:0] raw_w6;
wire [DATA_WIDTH-1:0] raw_w7;
wire [DATA_WIDTH-1:0] raw_w8;


//--------------------------------------------------
// Window pixels after zero padding
//--------------------------------------------------

wire [DATA_WIDTH-1:0] padded_w0;
wire [DATA_WIDTH-1:0] padded_w1;
wire [DATA_WIDTH-1:0] padded_w2;

wire [DATA_WIDTH-1:0] padded_w3;
wire [DATA_WIDTH-1:0] padded_w4;
wire [DATA_WIDTH-1:0] padded_w5;

wire [DATA_WIDTH-1:0] padded_w6;
wire [DATA_WIDTH-1:0] padded_w7;
wire [DATA_WIDTH-1:0] padded_w8;


// Loop variable for delay line initialization
// and shifting.

integer i;


//==================================================
// 4. FSM State Register
//==================================================

// Active-high asynchronous reset.
// Return to IDLE when reset is asserted.

always @(posedge clk or posedge rst) begin

    if (rst)
        state <= S_IDLE;

    else
        state <= next_state;

end


//==================================================
// 5. FSM Next-State Logic
//==================================================

always @(*) begin

    // Hold the current state by default.

    next_state = state;

    case (state)

        //------------------------------------------
        // IDLE: Wait for the first valid pixel.
        //------------------------------------------

        S_IDLE: begin

            if (accept_input)
                next_state = S_FILL;

        end


        //------------------------------------------
        // FILL: Accumulate historical pixels.
        //------------------------------------------

        S_FILL: begin

            // All real input pixels have been received.
            // This condition is retained from V1.

            if (accept_input &&
                (input_cnt == FRAME_SIZE - 1))

                next_state = S_FLUSH;


            // After the current shift, enough historical
            // pixels will be available for the first window.

            else if (accept_input &&
                     (step_cnt == CENTER_DELAY - 1))

                next_state = S_STREAM;

        end


        //------------------------------------------
        // STREAM: Receive pixels and generate windows.
        //------------------------------------------

        S_STREAM: begin

            // The current input is the final real pixel.
            // Enter FLUSH after accepting this pixel.

            if (accept_input &&
                (input_cnt == FRAME_SIZE - 1))

                next_state = S_FLUSH;

        end


        //------------------------------------------
        // FLUSH: Generate the remaining windows.
        //------------------------------------------

        S_FLUSH: begin

            // The final window is captured at this edge.

            if (window_ready &&
                (window_cnt == FRAME_SIZE - 1))

                next_state = S_DONE;

        end


        //------------------------------------------
        // DONE: Wait for the next reset.
        //------------------------------------------

        S_DONE: begin

            next_state = S_DONE;

        end


        //------------------------------------------
        // Default state
        //------------------------------------------

        default: begin

            next_state = S_IDLE;

        end

    endcase

end


//==================================================
// 6. Control Signal Generation
//==================================================

//--------------------------------------------------
// FSM state decoding
//--------------------------------------------------

// IDLE must accept the first valid pixel immediately.

assign receiving =
    (state == S_IDLE)   ||
    (state == S_FILL)   ||
    (state == S_STREAM);

assign flushing = (state == S_FLUSH);
assign done     = (state == S_DONE);


//--------------------------------------------------
// Real input acceptance
//--------------------------------------------------

// Accept a real pixel only when:
//   1. Reset is inactive.
//   2. The FSM allows real input reception.
//   3. The input pixel is valid.
//   4. The frame is not yet fully received.

assign accept_input =
    !rst &&
    receiving &&
    i_valid &&
    (input_cnt < FRAME_SIZE);


//--------------------------------------------------
// Delay line shift enable
//--------------------------------------------------

// During normal reception:
//     Shift only when a real pixel is accepted.
//
// During flushing:
//     Shift automatically without external valid input.
//
// During valid bubbles:
//     Hold all delay line registers.

assign shift_en =
    !rst &&
    (accept_input || flushing);


//--------------------------------------------------
// Window generation enable
//--------------------------------------------------

// A new window is generated only when:
//   1. The delay line advances.
//   2. Enough historical pixels are available.
//   3. Frame processing is not complete.
//
// step_cnt represents the number of completed shifts
// BEFORE the current rising edge.

assign window_ready =
    shift_en &&
    (step_cnt >= CENTER_DELAY) &&
    !done;


//==================================================
// 7. Input Data Selection
//==================================================

// Normal reception: use the real input pixel.
// Flush           : insert a dummy zero.
//
// Dummy shifting moves the remaining historical pixels
// into the correct window positions.

assign shift_data =
    flushing ? {DATA_WIDTH{1'b0}} : pixel_in;


//==================================================
// 8. Tapped Delay Line
//==================================================
//
// D0 = shift_data
// D1 ~ D(MAX_DELAY) = historical pixel registers
//
// V1 BASELINE:
//   1. Asynchronous reset is retained.
//   2. Shift enable is retained.
//   3. Valid bubbles are supported.
//
// All registers update simultaneously using
// non-blocking assignments.
//
//==================================================

always @(posedge clk or posedge rst) begin

    if (rst) begin

        // Initialize all historical pixel registers.

        for (i = 1; i <= MAX_DELAY; i = i + 1)

            delay_line[i] <= {DATA_WIDTH{1'b0}};

    end

    else if (shift_en) begin

        // Insert the current input data into D1.

        delay_line[1] <= shift_data;


        // Move historical pixels one position forward.

        for (i = 2; i <= MAX_DELAY; i = i + 1)

            delay_line[i] <= delay_line[i-1];

    end

end


//==================================================
// 9. Input Pixel Counter
//==================================================

// Counts received real input pixels only.
//
// Range for a 128x128 image:
//     0 ~ 16384
//
// Dummy shifts and valid bubbles are not counted.

always @(posedge clk or posedge rst) begin

    if (rst)

        input_cnt <= 0;

    else if (accept_input)

        input_cnt <= input_cnt + 1'b1;

end


//==================================================
// 10. Delay Step Counter
//==================================================

// Counts all completed delay line shifts:
//
//     Real input shifts + Dummy shifts
//
// Range for a 128x128 image:
//     0 ~ 16513
//
// Does not increment during valid bubbles.

always @(posedge clk or posedge rst) begin

    if (rst)

        step_cnt <= 0;

    else if (shift_en)

        step_cnt <= step_cnt + 1'b1;

end


//==================================================
// 11. Window Position Counter
//==================================================

// Represents the center pixel index of the window
// currently being generated.
//
// Range for a 128x128 image:
//     0 ~ 16383
//
// Stops at the final window index.

always @(posedge clk or posedge rst) begin

    if (rst)

        window_cnt <= 0;

    else if (window_ready) begin

        if (window_cnt != FRAME_SIZE - 1)

            window_cnt <= window_cnt + 1'b1;

    end

end


//==================================================
// 12. Row and Column Counters
//==================================================

// Tracks the coordinates of the CENTER pixel,
// not the position of the current input pixel.
//
// The coordinates advance only when a new window
// is generated.
//
// Separate row and column counters support image widths
// that are not powers of two without requiring division.

always @(posedge clk or posedge rst) begin

    if (rst) begin

        row <= 0;
        col <= 0;

    end

    else if (window_ready &&
             (window_cnt != FRAME_SIZE - 1)) begin

        // End of the current row.

        if (col == IMG_WIDTH - 1) begin

            col <= 0;

            // Original V1 row boundary condition.

            if (row == IMG_HEIGHT - 1)

                row <= 0;

            else

                row <= row + 1'b1;

        end

        else begin

            // Move the center to the next column.

            col <= col + 1'b1;

        end

    end

end


//==================================================
// 13. Window Extraction
//==================================================
//
// Raw window arrangement:
//
//         raw_w0   raw_w1   raw_w2
//         raw_w3   raw_w4   raw_w5
//         raw_w6   raw_w7   raw_w8
//
// General delay mapping:
//
//         D(2W+2)  D(2W+1)  D(2W)
//         D(W+2)   D(W+1)   D(W)
//         D2       D1       D0
//
// For IMG_WIDTH = 128:
//
//         D258     D257     D256
//         D130     D129     D128
//         D2       D1       D0
//
// All taps are evaluated before the rising edge.
//
//==================================================

// Top row

assign raw_w0 = delay_line[2*IMG_WIDTH + 2];
assign raw_w1 = delay_line[2*IMG_WIDTH + 1];
assign raw_w2 = delay_line[2*IMG_WIDTH];


// Middle row

assign raw_w3 = delay_line[IMG_WIDTH + 2];
assign raw_w4 = delay_line[IMG_WIDTH + 1];
assign raw_w5 = delay_line[IMG_WIDTH];


// Bottom row

assign raw_w6 = delay_line[2];
assign raw_w7 = delay_line[1];
assign raw_w8 = shift_data;


//==================================================
// 14. Boundary Detection
//==================================================

// Determine whether the center pixel is located
// at an image boundary.

assign is_top    = (row == 0);
assign is_bottom = (row == IMG_HEIGHT - 1);

assign is_left   = (col == 0);
assign is_right  = (col == IMG_WIDTH - 1);


//==================================================
// 15. Zero Padding / Boundary Masking
//==================================================

// Raw taps follow the linear raster order.
//
// Some raw pixels may belong to the wrong row
// or lie outside the image boundary.
//
// Boundary masking replaces all out-of-image
// positions with zero.


//--------------------------------------------------
// Top row
//--------------------------------------------------

assign padded_w0 =
    (is_top || is_left) ?
    {DATA_WIDTH{1'b0}} : raw_w0;

assign padded_w1 =
    is_top ?
    {DATA_WIDTH{1'b0}} : raw_w1;

assign padded_w2 =
    (is_top || is_right) ?
    {DATA_WIDTH{1'b0}} : raw_w2;


//--------------------------------------------------
// Middle row
//--------------------------------------------------

assign padded_w3 =
    is_left ?
    {DATA_WIDTH{1'b0}} : raw_w3;

// The center pixel is always inside the image.

assign padded_w4 = raw_w4;

assign padded_w5 =
    is_right ?
    {DATA_WIDTH{1'b0}} : raw_w5;


//--------------------------------------------------
// Bottom row
//--------------------------------------------------

assign padded_w6 =
    (is_bottom || is_left) ?
    {DATA_WIDTH{1'b0}} : raw_w6;

assign padded_w7 =
    is_bottom ?
    {DATA_WIDTH{1'b0}} : raw_w7;

assign padded_w8 =
    (is_bottom || is_right) ?
    {DATA_WIDTH{1'b0}} : raw_w8;


//==================================================
// 16. Window Output Registers
//==================================================
//
// Capture the padded window BEFORE the delay line
// and position counters update.
//
// V1 BASELINE:
//   1. Asynchronous reset is retained.
//   2. Output enable is retained.
//   3. Output data is held during invalid cycles.
//
//==================================================

always @(posedge clk or posedge rst) begin

    if (rst) begin

        w0 <= 0;
        w1 <= 0;
        w2 <= 0;

        w3 <= 0;
        w4 <= 0;
        w5 <= 0;

        w6 <= 0;
        w7 <= 0;
        w8 <= 0;

    end

    else if (window_ready) begin

        w0 <= padded_w0;
        w1 <= padded_w1;
        w2 <= padded_w2;

        w3 <= padded_w3;
        w4 <= padded_w4;
        w5 <= padded_w5;

        w6 <= padded_w6;
        w7 <= padded_w7;
        w8 <= padded_w8;

    end

end


//==================================================
// 17. Output Valid Register
//==================================================
//
// The valid signal is registered together with
// the corresponding window data.
//
// Unlike the window data registers, o_valid must
// update every clock cycle.
//
// This prevents duplicate window outputs
// during valid bubbles.
//
//==================================================

always @(posedge clk or posedge rst) begin

    if (rst)

        o_valid <= 1'b0;

    else

        o_valid <= window_ready;

end

endmodule
