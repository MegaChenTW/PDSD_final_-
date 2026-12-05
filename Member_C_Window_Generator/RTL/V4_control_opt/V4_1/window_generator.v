
`timescale 1ns / 1ps

//==================================================
// Window Generator
// Version: V4.1 - Step Counter Optimization
//
// Optimization history:
// V1   : Baseline
// V2   : Remove data reset
// V3.1 : Remove delay line shift enable
// V3.2 : Remove output register enable
// V4.1 : Saturating step counter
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


localparam INPUT_CNT_WIDTH =
    clog2(FRAME_SIZE + 1);


// V4.1 optimization:
// Only count from zero to CENTER_DELAY.

localparam STEP_CNT_WIDTH =
    clog2(CENTER_DELAY + 1);


localparam WINDOW_CNT_WIDTH =
    clog2(FRAME_SIZE);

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

reg [INPUT_CNT_WIDTH-1:0] input_cnt;

reg [STEP_CNT_WIDTH-1:0] step_cnt;

reg [WINDOW_CNT_WIDTH-1:0] window_cnt;


// Center pixel coordinates

reg [ROW_WIDTH-1:0] row;
reg [COL_WIDTH-1:0] col;


// Control signals

wire receiving;
wire flushing;
wire done;

wire accept_input;
wire shift_en;
wire window_ready;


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

            if (accept_input)
                next_state = S_FILL;

        end


        //------------------------------------------
        // Fill the initial delay line.
        //------------------------------------------

        S_FILL: begin

            if (accept_input &&
                (input_cnt == FRAME_SIZE - 1))

                next_state = S_FLUSH;

            else if (accept_input &&
                     (step_cnt == CENTER_DELAY - 1))

                next_state = S_STREAM;

        end


        //------------------------------------------
        // Generate windows continuously.
        //------------------------------------------

        S_STREAM: begin

            if (accept_input &&
                (input_cnt == FRAME_SIZE - 1))

                next_state = S_FLUSH;

        end


        //------------------------------------------
        // Generate the remaining windows.
        //------------------------------------------

        S_FLUSH: begin

            if (window_ready &&
                (window_cnt == FRAME_SIZE - 1))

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
    (state == S_STREAM);

assign flushing =
    (state == S_FLUSH);

assign done =
    (state == S_DONE);


assign accept_input =
    !rst &&
    receiving &&
    i_valid &&
    (input_cnt < FRAME_SIZE);


assign shift_en =
    !rst &&
    (accept_input || flushing);


// V4.1 optimization:
// The saturating counter never exceeds CENTER_DELAY.

assign window_ready =
    shift_en &&
    (step_cnt == CENTER_DELAY) &&
    !done;


//==================================================
// 7. Input Data Selection
//==================================================

// During flush, insert dummy zero pixels.

assign shift_data =
    flushing ?
    {DATA_WIDTH{1'b0}} :
    pixel_in;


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
// 9. Input Pixel Counter
//==================================================

always @(posedge clk or posedge rst) begin

    if (rst)
        input_cnt <= 0;

    else if (accept_input)
        input_cnt <= input_cnt + 1'b1;

end


//==================================================
// 10. Saturating Step Counter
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
// 11. Window Counter
//==================================================

always @(posedge clk or posedge rst) begin

    if (rst)
        window_cnt <= 0;

    else if (window_ready) begin

        if (window_cnt != FRAME_SIZE - 1)

            window_cnt <= window_cnt + 1'b1;

    end

end


//==================================================
// 12. Center Coordinate Counter
//==================================================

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
// 13. Raw Window Tap Selection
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
// 14. Boundary Detection
//==================================================

assign is_top =
    (row == 0);

assign is_bottom =
    (row == IMG_HEIGHT - 1);

assign is_left =
    (col == 0);

assign is_right =
    (col == IMG_WIDTH - 1);


//==================================================
// 15. Zero Padding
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
// 16. Output Data Registers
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
// 17. Output Valid Register
//==================================================

always @(posedge clk or posedge rst) begin

    if (rst)
        o_valid <= 1'b0;

    else
        o_valid <= window_ready;

end

endmodule