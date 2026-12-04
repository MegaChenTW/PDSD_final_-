# ============================================================================
# Timing constraints (skeleton)
# Owner : Member C
# TODO  : replace the placeholder period with the real target frequency.
# ============================================================================

create_clock -name clk -period 10 [get_ports clk]
set_clock_uncertainty 0.10 [get_clocks clk]

# TODO(Member C): confirm with the course spec before enabling.
# set_input_delay  2.0 -clock clk [remove_from_collection [all_inputs] [get_ports clk]]
# set_output_delay 2.0 -clock clk [all_outputs]
# set_driving_cell -lib_cell ... [all_inputs]
# set_load ... [all_outputs]
