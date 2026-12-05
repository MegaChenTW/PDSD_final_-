`timescale 1ns / 1ps
`ifdef GLS
    `include "v4_5_window_generator_syn.v"
    `include "tsmc13.v"
`else
    `include "window_generator.v"
`endif
`timescale 1ns / 1ps

module tb_dummy_data_independence;
    localparam FRAME = 128 * 128;
    localparam LATENCY = 130;
    reg clk = 0;
    reg rst = 0;
    reg i_valid = 0;
    reg [7:0] pixel = 0;
    wire o_valid;
    wire [71:0] window;
    reg [71:0] baseline [0:FRAME-1];

    always #10 clk = !clk;
    window_generator DUT (
        .clk(clk), .rst(rst), .i_valid(i_valid), .pixel_in(pixel),
        .o_valid(o_valid),
        .w0(window[71:64]), .w1(window[63:56]), .w2(window[55:48]),
        .w3(window[47:40]), .w4(window[39:32]), .w5(window[31:24]),
        .w6(window[23:16]), .w7(window[15:8]), .w8(window[7:0])
    );
`ifdef GLS
    initial $sdf_annotate("v4_5_window_generator_syn.sdf", DUT, ,
                          "v4_5_dummy_sdf_annotation.log");
`endif

    integer mode, cycle, index, outputs, errors, seed;
    reg expected_valid;
    initial begin
        errors = 0;
        seed = 481516;
        for (mode = 0; mode < 3; mode = mode + 1) begin
            @(negedge clk);
            rst = 1;
            i_valid = 0;
            pixel = 0;
            repeat (3) @(negedge clk);
            rst = 0;
            outputs = 0;
            for (cycle = 0; cycle < FRAME + LATENCY + 8; cycle = cycle + 1) begin
                @(negedge clk);
                i_valid = cycle < FRAME;
                if (i_valid)
                    pixel = (cycle * 37 + (cycle / 128) * 19 + 113) % 256;
                else
                    case (mode)
                        0: pixel = 8'h00;
                        1: pixel = 8'hff;
                        2: pixel = $random(seed);
                    endcase
                // Observe the preceding registered value, as in the formal TB.
                @(posedge clk);
                index = cycle - LATENCY;
                expected_valid = index >= 0 && index < FRAME;
                if (o_valid !== expected_valid) begin
                    if (errors < 20)
                        $display("DUMMY FAIL mode=%0d cycle=%0d valid=%b",
                                 mode, cycle, o_valid);
                    errors = errors + 1;
                end
                if (o_valid === 1'b1) begin
                    outputs = outputs + 1;
                    if (expected_valid) begin
                        if ((^window) === 1'bx) begin
                            if (errors < 20)
                                $display("DUMMY FAIL X/Z mode=%0d index=%0d", mode, index);
                            errors = errors + 1;
                        end
                        if (mode == 0)
                            baseline[index] = window;
                        else if (window !== baseline[index]) begin
                            if (errors < 20)
                                $display("DUMMY FAIL mode=%0d index=%0d got=%h expected=%h",
                                         mode, index, window, baseline[index]);
                            errors = errors + 1;
                        end
                    end
                end
            end
            if (outputs != FRAME)
                errors = errors + 1;
            $display("DUMMY MODE %0d outputs=%0d cumulative_errors=%0d",
                     mode, outputs, errors);
        end
        if (errors == 0)
            $display("DUMMY DATA INDEPENDENCE ALL PASS");
        else
            $display("DUMMY DATA INDEPENDENCE FAILED errors=%0d", errors);
        $finish;
    end
endmodule
