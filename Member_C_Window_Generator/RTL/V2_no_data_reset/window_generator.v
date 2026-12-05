

`timescale 1ns / 1ps

//==================================================
// Window Generator
// Version: V2 - No Data Reset
//
// Optimization:
//   1. Remove reset from delay line registers.
//   2. Remove reset from window output registers.
//   3. Retain reset for all control registers.
//
// Features:
//   - Parameterized image size
//   - Tapped delay line
//   - 3x3 window generation
//   - Zero padding
//   - Valid bubble support
//   - Automatic flushing
//   - One frame per reset
//
// Window arrangement:
//
//       w0  w1  w2
//       w3  w4  w5
//       w6  w7  w8
//
// Interface and latency remain identical to V1.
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

// Total number of real pixels in one frame.

localparam FRAME_SIZE = IMG_WIDTH * IMG_HEIGHT;

// Maximum delay from D0 to the top-left pixel.

localparam MAX_DELAY = 2 * IMG_WIDTH + 2;

// Delay from D0 to the center pixel.

localparam CENTER_DELAY = IMG_WIDTH + 1;


// Verilog-2001 compatible bit-width calculation.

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


// Counter bit widths.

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
// FLUSH  : Generate remaining windows.
// DONE   : Wait for the next reset.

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

reg [DATA_WIDTH-1:0] delay_line [1:MAX_DELAY];

wire [DATA_WIDTH-1:0] shift_data;


//--------------------------------------------------
// Counters
//--------------------------------------------------

// Number of received real pixels.

reg [INPUT_CNT_WIDTH-1:0] input_cnt;

// Number of completed shifts, including dummy shifts.

reg [STEP_CNT_WIDTH-1:0] step_cnt;

// Center index of the window being generated.

reg [WINDOW_CNT_WIDTH-1:0] window_cnt;


//--------------------------------------------------
// Center pixel coordinates
//--------------------------------------------------

reg [ROW_WIDTH-1:0] row;
reg [COL_WIDTH-1:0] col;


//--------------------------------------------------
// Control signals
//--------------------------------------------------

wire receiving;
wire flushing;
wire done;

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


// Loop variable for delay line shifting.

integer i;


//==================================================
// 4. FSM State Register
//==================================================

// Control reset is retained in V2.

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

            // Original V1 condition is retained.

            if (accept_input &&
                (input_cnt == FRAME_SIZE - 1))

                next_state = S_FLUSH;


            // Enough historical pixels will be
            // available after the current shift.

            else if (accept_input &&
                     (step_cnt == CENTER_DELAY - 1))

                next_state = S_STREAM;

        end


        //------------------------------------------
        // STREAM: Receive pixels and generate windows.
        //------------------------------------------

        S_STREAM: begin

            // Accept the final real input pixel.

            if (accept_input &&
                (input_cnt == FRAME_SIZE - 1))

                next_state = S_FLUSH;

        end


        //------------------------------------------
        // FLUSH: Generate remaining windows.
        //------------------------------------------

        S_FLUSH: begin

            // Capture the final window.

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


        default: begin

            next_state = S_IDLE;

        end

    endcase

end


//==================================================
// 6. Control Signal Generation
//==================================================

// IDLE must accept the first pixel immediately.

assign receiving =
    (state == S_IDLE)   ||
    (state == S_FILL)   ||
    (state == S_STREAM);

assign flushing = (state == S_FLUSH);
assign done     = (state == S_DONE);


// Accept only real and valid input pixels.

assign accept_input =
    !rst &&
    receiving &&
    i_valid &&
    (input_cnt < FRAME_SIZE);


// Shift during real input reception or flushing.
//
// Valid bubble support is retained in V2.
// No shifting occurs during reset.

assign shift_en =
    !rst &&
    (accept_input || flushing);


// Generate a new window only when:
//   1. The delay line advances.
//   2. Enough historical pixels are available.
//   3. Frame processing is not complete.

assign window_ready =
    shift_en &&
    (step_cnt >= CENTER_DELAY) &&
    !done;


//==================================================
// 7. Input Data Selection
//==================================================

// Normal reception: real input pixel.
// Flush           : dummy zero.

assign shift_data =
    flushing ? {DATA_WIDTH{1'b0}} : pixel_in;


//==================================================
// 8. Tapped Delay Line
//==================================================
//
// V2 OPTIMIZATION 1:
//
// Remove asynchronous reset from delay registers.
//
// Uninitialized historical pixels are outside the
// image boundary when the first windows are produced.
// These pixels are masked by zero padding.
//
// Shift enable is retained for valid bubble support.
//
// D0 = shift_data
// D1 ~ D(MAX_DELAY) = historical pixel registers
//
//==================================================

always @(posedge clk) begin

    if (shift_en) begin

        // Insert the current input into D1.

        delay_line[1] <= shift_data;


        // Shift historical pixels forward.

        for (i = 2; i <= MAX_DELAY; i = i + 1)

            delay_line[i] <= delay_line[i-1];

    end

end


//==================================================
// 9. Input Pixel Counter
//==================================================

// Counts received real pixels only.
// Dummy shifts are not counted.
//
// 128x128 range: 0 ~ 16384

always @(posedge clk or posedge rst) begin

    if (rst)

        input_cnt <= 0;

    else if (accept_input)

        input_cnt <= input_cnt + 1'b1;

end


//==================================================
// 10. Delay Step Counter
//==================================================

// Counts real input shifts and dummy shifts.
// Does not increment during valid bubbles.
//
// 128x128 range: 0 ~ 16513

always @(posedge clk or posedge rst) begin

    if (rst)

        step_cnt <= 0;

    else if (shift_en)

        step_cnt <= step_cnt + 1'b1;

end


//==================================================
// 11. Window Position Counter
//==================================================

// Represents the center index of the window
// currently being generated.
//
// 128x128 range: 0 ~ 16383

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

// Track the coordinates of the CENTER pixel,
// not the current input pixel.
//
// Original V1 control logic is retained.

always @(posedge clk or posedge rst) begin

    if (rst) begin

        row <= 0;
        col <= 0;

    end

    else if (window_ready &&
             (window_cnt != FRAME_SIZE - 1)) begin

        if (col == IMG_WIDTH - 1) begin

            col <= 0;

            if (row == IMG_HEIGHT - 1)

                row <= 0;

            else

                row <= row + 1'b1;

        end

        else begin

            col <= col + 1'b1;

        end

    end

end


//==================================================
// 13. Window Extraction
//==================================================
//
// General delay mapping:
//
//      D(2W+2)  D(2W+1)  D(2W)
//      D(W+2)   D(W+1)   D(W)
//      D2       D1       D0
//
// For IMG_WIDTH = 128:
//
//      D258     D257     D256
//      D130     D129     D128
//      D2       D1       D0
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

assign is_top    = (row == 0);
assign is_bottom = (row == IMG_HEIGHT - 1);

assign is_left   = (col == 0);
assign is_right  = (col == IMG_WIDTH - 1);


//==================================================
// 15. Zero Padding / Boundary Masking
//==================================================

// Replace all out-of-image pixels with zero.
// This also masks uninitialized historical data
// from the reset-free delay line.


// Top row

assign padded_w0 =
    (is_top || is_left) ?
    {DATA_WIDTH{1'b0}} : raw_w0;

assign padded_w1 =
    is_top ?
    {DATA_WIDTH{1'b0}} : raw_w1;

assign padded_w2 =
    (is_top || is_right) ?
    {DATA_WIDTH{1'b0}} : raw_w2;


// Middle row

assign padded_w3 =
    is_left ?
    {DATA_WIDTH{1'b0}} : raw_w3;

assign padded_w4 = raw_w4;

assign padded_w5 =
    is_right ?
    {DATA_WIDTH{1'b0}} : raw_w5;


// Bottom row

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
// V2 OPTIMIZATION 2:
//
// Remove asynchronous reset from window data registers.
//
// Output data is meaningful only when o_valid is high.
// During invalid cycles, old or unknown data is allowed.
//
// Output enable and pipeline latency are retained.
//
//==================================================

always @(posedge clk) begin

    if (window_ready) begin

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
// IMPORTANT:
//
// Reset must be retained for o_valid.
//
// Update valid every clock cycle to prevent duplicate
// output windows during invalid cycles.
//
//==================================================

always @(posedge clk or posedge rst) begin

    if (rst)

        o_valid <= 1'b0;

    else

        o_valid <= window_ready;

end

endmodule
