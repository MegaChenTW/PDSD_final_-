read_verilog window_generator.v
current_design window_generator
link
set_fix_multiple_port_nets -all -buffer_constants
create_clock -name clk -period 20 -waveform {0 10} [get_ports clk]
compile
report_area > v4_5_area.rpt
report_power > v4_5_power.rpt
report_timing > v4_5_timing.rpt
report_reference > v4_5_reference.rpt
report_timing -delay max -max_paths 10 -nworst 1 > v4_5_timing_top10.rpt
write -format verilog -hierarchy -output v4_5_window_generator_syn.v
write_sdf -version 1.0 -context verilog v4_5_window_generator_syn.sdf
write -format ddc -hierarchy -output v4_5_window_generator_syn.ddc
exit
