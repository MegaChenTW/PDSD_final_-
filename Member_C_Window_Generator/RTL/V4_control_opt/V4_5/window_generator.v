
`timescale 1ns / 1ps

//==================================================
// Window Generator
// Version: V4.5 - Remove Dummy Data MUX
//
// Optimization history:
// V1   : Baseline
// V2   : Remove data reset
// V3.1 : Remove delay line shift enable
// V3.2 : Remove output register enable
// V4.1 : Saturating step counter
// V4.2 : Use center coordinates to detect the final window
// V4.3 : Detect the last input from coordinates or the fill step
// V4.4 : Decode readiness directly and simplify coordinate enables
// V4.5 : Shift pixel_in directly during FLUSH
//
// Continuous input is required within a frame.
//==================================================

module window_generator #(

    parameter IMG_WIDTH  = 128,
    parameter IMG_HEIGHT = 128,
    parameter DATA_WIDTH = 8

)(

    input clk,
    input rst,
    input i_valid,

    input [DATA_WIDTH-1:0] pixel_in,

    output reg o_valid,

    output reg [DATA_WIDTH-1:0] w0,
    output reg [DATA_WIDTH-1:0] w1,
    output reg [DATA_WIDTH-1:0] w2,

    output reg [DATA_WIDTH-1:0] w3,
    output reg [DATA_WIDTH-1:0] w4,
    output reg [DATA_WIDTH-1:0] w5,

    output reg [DATA_WIDTH-1:0] w6,
    output reg [DATA_WIDTH-1:0] w7,
    output reg [DATA_WIDTH-1:0] w8

);


//==================================================
// 1. Parameter Definition
//==================================================

localparam FRAME_SIZE =
    IMG_WIDTH * IMG_HEIGHT;

localparam MAX_DELAY =
    2 * IMG_WIDTH + 2;

localparam CENTER_DELAY =
    IMG_WIDTH + 1;


// Calculate the required counter width.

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


// For frames longer than the fill, these are elaboration-time constants.
localparam LAST_INPUT_WINDOW = FRAME_SIZE - 1 - CENTER_DELAY;
localparam LAST_INPUT_ROW = LAST_INPUT_WINDOW / IMG_WIDTH;
localparam LAST_INPUT_COL = LAST_INPUT_WINDOW % IMG_WIDTH;


// V4.1 optimization:
// Only count from zero to CENTER_DELAY.

localparam STEP_CNT_WIDTH =
    clog2(CENTER_DELAY + 1);


localparam ROW_WIDTH =
    clog2(IMG_HEIGHT);

localparam COL_WIDTH =
    clog2(IMG_WIDTH);


//==================================================
// 2. FSM State Definition
//==================================================

localparam [2:0] S_IDLE   = 3'd0;
localparam [2:0] S_FILL   = 3'd1;
localparam [2:0] S_STREAM = 3'd2;
localparam [2:0] S_FLUSH  = 3'd3;
localparam [2:0] S_DONE   = 3'd4;

reg [2:0] state;
reg [2:0] next_state;


//==================================================
// 3. Signal Declaration
//==================================================

// Delay line storage

reg [DATA_WIDTH-1:0]
    delay_line [1:MAX_DELAY];

wire [DATA_WIDTH-1:0] shift_data;


// Counters

reg [STEP_CNT_WIDTH-1:0] step_cnt;


// Center pixel coordinates

reg [ROW_WIDTH-1:0] row;
reg [COL_WIDTH-1:0] col;


// Control signals

wire receiving;
wire streaming;
wire flushing;

wire accept_input;
wire last_input;
wire shift_en;
wire window_ready;
wire last_window;


// Boundary flags

wire is_top;
wire is_bottom;
wire is_left;
wire is_right;


// Raw window pixels

wire [DATA_WIDTH-1:0] raw_w0;
wire [DATA_WIDTH-1:0] raw_w1;
wire [DATA_WIDTH-1:0] raw_w2;

wire [DATA_WIDTH-1:0] raw_w3;
wire [DATA_WIDTH-1:0] raw_w4;
wire [DATA_WIDTH-1:0] raw_w5;

wire [DATA_WIDTH-1:0] raw_w6;
wire [DATA_WIDTH-1:0] raw_w7;
wire [DATA_WIDTH-1:0] raw_w8;


// Zero-padded window pixels

wire [DATA_WIDTH-1:0] padded_w0;
wire [DATA_WIDTH-1:0] padded_w1;
wire [DATA_WIDTH-1:0] padded_w2;

wire [DATA_WIDTH-1:0] padded_w3;
wire [DATA_WIDTH-1:0] padded_w4;
wire [DATA_WIDTH-1:0] padded_w5;

wire [DATA_WIDTH-1:0] padded_w6;
wire [DATA_WIDTH-1:0] padded_w7;
wire [DATA_WIDTH-1:0] padded_w8;

integer i;


//==================================================
// 4. FSM State Register
//==================================================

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

    next_state = state;

    case (state)

        //------------------------------------------
        // Wait for the first valid input.
        //------------------------------------------

        S_IDLE: begin

            if (accept_input) begin
                if (last_input)
                    next_state = S_FLUSH;
                else
                    next_state = S_FILL;
            end

        end


        //------------------------------------------
        // Fill the initial delay line.
        //------------------------------------------

        S_FILL: begin

            if (accept_input && last_input)

                next_state = S_FLUSH;

            else if (accept_input &&
                     (step_cnt == CENTER_DELAY - 1))

                next_state = S_STREAM;

        end


        //------------------------------------------
        // Generate windows continuously.
        //------------------------------------------

        S_STREAM: begin

            if (accept_input && last_input)

                next_state = S_FLUSH;

        end


        //------------------------------------------
        // Generate the remaining windows.
        //------------------------------------------

        S_FLUSH: begin

            if (window_ready && last_window)

                next_state = S_DONE;

        end


        //------------------------------------------
        // Wait for reset.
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

assign receiving =
    (state == S_IDLE)   ||
    (state == S_FILL)   ||
    streaming;

assign streaming =
    (state == S_STREAM);

assign flushing =
    (state == S_FLUSH);


assign accept_input =
    !rst &&
    receiving &&
    i_valid;

// At each STREAM edge, row/col identify the window produced on that edge.
// Short frames finish receiving before row/col start advancing.
generate
    if (FRAME_SIZE > CENTER_DELAY) begin : gen_stream_last_input
        assign last_input = streaming &&
                            (row == LAST_INPUT_ROW) &&
                            (col == LAST_INPUT_COL);
    end else begin : gen_fill_last_input
        assign last_input = (step_cnt == FRAME_SIZE - 1);
    end
endgenerate


assign shift_en =
    !rst &&
    (accept_input || flushing);


generate
    if (FRAME_SIZE > CENTER_DELAY) begin : gen_ready_after_fill
        // STREAM and FLUSH are reachable only after step saturation.
        assign window_ready = !rst && ((streaming && i_valid) || flushing);
    end else begin : gen_ready_short_frame
        // A short frame may enter FLUSH before the delay line has filled.
        assign window_ready = !rst && ((streaming && i_valid) || flushing) &&
                              (step_cnt == CENTER_DELAY);
    end
endgenerate


//==================================================
// 7. Input Data Selection
//==================================================

// Boundary masks suppress every out-of-frame sample in a valid window.
assign shift_data = pixel_in;


//==================================================
// 8. Delay Line Storage
//==================================================
//
// V2   : Remove data reset.
// V3.1 : Remove shift enable.
//
// The delay line shifts every clock cycle.
//
//==================================================

always @(posedge clk) begin

    delay_line[1] <= shift_data;

    for (i = 2; i <= MAX_DELAY; i = i + 1)

        delay_line[i] <= delay_line[i-1];

end


//==================================================
// 9. Saturating Step Counter
//==================================================
//
// V4.1 optimization:
//
// Original counter:
//     0 -> 16513, 15 bits
//
// Optimized counter:
//     0 -> 129, 8 bits
//
// Stop incrementing after initial filling.
//
//==================================================

always @(posedge clk or posedge rst) begin

    if (rst)
        step_cnt <= 0;

    else if (shift_en &&
             (step_cnt < CENTER_DELAY))

        step_cnt <= step_cnt + 1'b1;

end


//==================================================
// 10. Center Coordinate Counter
//==================================================

always @(posedge clk or posedge rst) begin

    if (rst) begin

        row <= 0;
        col <= 0;

    end

    else if (window_ready) begin

        if (is_right && !is_bottom)
            row <= row + 1'b1;

        if (!is_right)
            col <= col + 1'b1;
        else if (!is_bottom)
            col <= 0;

    end

end


//==================================================
// 11. Raw Window Tap Selection
//==================================================
//
// D0 represents the current shift_data.
//
// Window layout:
//
// w0   w1   w2
// w3   w4   w5
// w6   w7   w8
//
//==================================================

assign raw_w0 =
    delay_line[2*IMG_WIDTH + 2];

assign raw_w1 =
    delay_line[2*IMG_WIDTH + 1];

assign raw_w2 =
    delay_line[2*IMG_WIDTH];


assign raw_w3 =
    delay_line[IMG_WIDTH + 2];

assign raw_w4 =
    delay_line[IMG_WIDTH + 1];

assign raw_w5 =
    delay_line[IMG_WIDTH];


assign raw_w6 =
    delay_line[2];

assign raw_w7 =
    delay_line[1];

assign raw_w8 =
    shift_data;


//==================================================
// 12. Boundary Detection
//==================================================

assign is_top =
    (row == 0);

assign is_bottom =
    (row == IMG_HEIGHT - 1);

assign is_left =
    (col == 0);

assign is_right =
    (col == IMG_WIDTH - 1);

assign last_window =
    is_bottom && is_right;


//==================================================
// 13. Zero Padding
//==================================================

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

assign padded_w4 =
    raw_w4;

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
// 14. Output Data Registers
//==================================================
//
// V2   : Remove output data reset.
// V3.2 : Remove output register enable.
//
// Invalid output data is ignored by downstream
// modules when o_valid is low.
//
//==================================================

always @(posedge clk) begin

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


//==================================================
// 15. Output Valid Register
//==================================================

always @(posedge clk or posedge rst) begin

    if (rst)
        o_valid <= 1'b0;

    else
        o_valid <= window_ready;

end

endmodule