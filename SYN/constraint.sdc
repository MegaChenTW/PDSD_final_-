# change your clock period here !!!
set cycle 20.0
# Do not modify the following code !!!
create_clock -period $cycle [get_ports clk]
set_dont_touch_network     [get_clocks clk]
set_clock_uncertainty 0.1  [get_clocks clk]
set_clock_latency     0.5  [get_clocks clk]

set_input_delay  0    -clock clk [get_ports {rst rgb_in i_valid mode}]
set_output_delay 0.5  -clock clk [get_ports {edge_x edge_y o_valid}]
set_load         0.2  [get_ports {edge_x edge_y o_valid}]
set_drive        1    [get_ports {rst rgb_in i_valid mode}]


set_operating_conditions -max_library slow -max slow

set_max_fanout 20 [all_inputs]
