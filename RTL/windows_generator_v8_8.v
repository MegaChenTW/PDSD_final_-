`timescale 1ns / 1ps

//==================================================
// Window Generator
// Version: v8_8 - 27 lanes with partial live taps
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
// V5.1 : Register boundary flags and expose aligned delay-line taps
// V6.1 : Replace long shift chains with two circular latch buffers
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

    output wire [DATA_WIDTH-1:0] w0,
    output wire [DATA_WIDTH-1:0] w1,
    output wire [DATA_WIDTH-1:0] w2,

    output wire [DATA_WIDTH-1:0] w3,
    output wire [DATA_WIDTH-1:0] w4,
    output wire [DATA_WIDTH-1:0] w5,

    output wire [DATA_WIDTH-1:0] w6,
    output wire [DATA_WIDTH-1:0] w7,
    output wire [DATA_WIDTH-1:0] w8

);


//==================================================
// 1. Parameter Definition
//==================================================

localparam FRAME_SIZE =
    IMG_WIDTH * IMG_HEIGHT;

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

wire [DATA_WIDTH-1:0] previous_line;
wire [DATA_WIDTH-1:0] oldest_line;
reg [DATA_WIDTH-1:0] recent [1:3];
wire [DATA_WIDTH-1:0] previous [1:3], oldest [1:3];
reg [DATA_WIDTH-1:0] previous_second, previous_third, oldest_second, oldest_third;
assign previous[2] = previous_second;
assign previous[3] = previous_third;
assign oldest[2] = oldest_second;
assign oldest[3] = oldest_third;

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


reg output_top, output_bottom, output_left, output_right;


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
// 8. Circular Line Buffers and Horizontal Taps
//==================================================

// Each line advances the input stream by IMG_WIDTH clock edges.
// The horizontal taps capture the three samples following each delay.
generate
    if (IMG_WIDTH == 1) begin : gen_single_column
        reg [DATA_WIDTH-1:0] line_one;
        reg [DATA_WIDTH-1:0] line_two;

        always @(posedge clk) begin
            line_one <= shift_data;
            line_two <= line_one;
        end

        assign previous_line = line_one;
        assign oldest_line = line_two;
        reg [DATA_WIDTH-1:0] middle_q, last_q;
        always @(posedge clk) begin
            middle_q <= previous_line;
            last_q <= oldest_line;
        end
        assign previous[1] = middle_q;
        assign oldest[1] = last_q;
    end else begin : gen_interleaved
        // A lane accepts a new pixel every LANES clocks. Adjacent stages
        // open on successive reverse phases, hence LANES-1 cycles apart.
        localparam LANES = (IMG_WIDTH < 26) ? IMG_WIDTH + 1 : 27;
        localparam STRIDE = LANES - 1;
        // A live tap is safe only if the selected slot stays closed
        // throughout the cycle in which that tap drives its output.
        localparam DIRECT_MID = IMG_WIDTH % STRIDE != 0;
        localparam DIRECT_LAST = (2 * IMG_WIDTH) % STRIDE != 0;
        localparam MID_AGE = IMG_WIDTH - 1 + DIRECT_MID;
        localparam LAST_AGE = 2 * IMG_WIDTH - 1 + DIRECT_LAST;
        localparam MID = MID_AGE / STRIDE;
        localparam LAST = LAST_AGE / STRIDE;
        if (DIRECT_MID) begin : gen_mid_direct
            assign previous[1] = previous_line;
        end else begin : gen_mid_register
            reg [DATA_WIDTH-1:0] captured;
            always @(posedge clk) captured <= previous_line;
            assign previous[1] = captured;
        end
        if (DIRECT_LAST) begin : gen_last_direct
            assign oldest[1] = oldest_line;
        end else begin : gen_last_register
            reg [DATA_WIDTH-1:0] captured;
            always @(posedge clk) captured <= oldest_line;
            assign oldest[1] = captured;
        end
        reg [clog2(LANES)-1:0] phase;
        wire [LANES-1:0] middle_bits [0:DATA_WIDTH-1];
        wire [LANES-1:0] last_bits [0:DATA_WIDTH-1];
        genvar lane, stage, bit_number;

        always @(posedge clk or posedge rst) begin
            if (rst)
                phase <= 0;
            else if (phase == LANES - 1)
                phase <= 0;
            else
                phase <= phase + 1'b1;
        end

        for (lane = 0; lane < LANES; lane = lane + 1) begin : gen_lane
            wire [DATA_WIDTH-1:0] chain [0:LAST+1];
            assign chain[0] = recent[1];
            for (stage = 0; stage <= LAST; stage = stage + 1) begin : gen_stage
                localparam OPEN_PHASE = (lane + LANES - stage % LANES) % LANES;
                wire gate_open = !clk && phase == OPEN_PHASE;
                reg [DATA_WIDTH-1:0] stored;
                always @(*) begin
                    if (gate_open)
                        stored <= chain[stage];
                end
                assign chain[stage+1] = stored;
            end
            for (bit_number = 0; bit_number < DATA_WIDTH; bit_number = bit_number + 1) begin : gen_tap
                assign middle_bits[bit_number][lane] =
                    (phase == (lane + MID_AGE) % LANES) & chain[MID+1][bit_number];
                assign last_bits[bit_number][lane] =
                    (phase == (lane + LAST_AGE) % LANES) & chain[LAST+1][bit_number];
            end
        end
        for (bit_number = 0; bit_number < DATA_WIDTH; bit_number = bit_number + 1) begin : gen_output
            assign previous_line[bit_number] = |middle_bits[bit_number];
            assign oldest_line[bit_number] = |last_bits[bit_number];
        end
    end
endgenerate

always @(posedge clk) begin
    recent[1] <= shift_data;
    previous_second <= previous[1];
    previous_third <= previous_second;
    oldest_second <= oldest[1];
    oldest_third <= oldest_second;

    for (i = 2; i <= 3; i = i + 1) begin
        recent[i] <= recent[i-1];
    end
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
// The three tap groups use delays of zero, one, and two raster rows.
//
// Window layout:
//
// w0   w1   w2
// w3   w4   w5
// w6   w7   w8
//
//==================================================

assign raw_w0 =
    oldest[3];

assign raw_w1 =
    oldest[2];

assign raw_w2 =
    oldest[1];


assign raw_w3 =
    previous[3];

assign raw_w4 =
    previous[2];

assign raw_w5 =
    previous[1];


assign raw_w6 =
    recent[3];

assign raw_w7 =
    recent[2];

assign raw_w8 =
    recent[1];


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
// 13. Output Boundary Flags and Zero Padding
//==================================================
//
// The shift and boundary flags capture on the same edge as o_valid.
// When o_valid is low, downstream modules ignore the output data.

always @(posedge clk) begin
    output_top    <= is_top;
    output_bottom <= is_bottom;
    output_left   <= is_left;
    output_right  <= is_right;
end

assign w0 = (output_top || output_left)     ? {DATA_WIDTH{1'b0}} : raw_w0;
assign w1 = output_top                     ? {DATA_WIDTH{1'b0}} : raw_w1;
assign w2 = (output_top || output_right)    ? {DATA_WIDTH{1'b0}} : raw_w2;
assign w3 = output_left                    ? {DATA_WIDTH{1'b0}} : raw_w3;
assign w4 = raw_w4;
assign w5 = output_right                   ? {DATA_WIDTH{1'b0}} : raw_w5;
assign w6 = (output_bottom || output_left)  ? {DATA_WIDTH{1'b0}} : raw_w6;
assign w7 = output_bottom                  ? {DATA_WIDTH{1'b0}} : raw_w7;
assign w8 = (output_bottom || output_right) ? {DATA_WIDTH{1'b0}} : raw_w8;

//==================================================
// 14. Output Valid Register
//==================================================

always @(posedge clk or posedge rst) begin

    if (rst)
        o_valid <= 1'b0;

    else
        o_valid <= window_ready;

end

endmodule
