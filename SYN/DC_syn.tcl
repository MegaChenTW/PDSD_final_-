# ============================================================================
# Design Compiler synthesis script for the integrated edge detection engine.
# Run from the SYN directory:
#   dc_shell -f DC_syn.tcl
# The clock period is set in constraint.sdc.
# ============================================================================
set SYN_DIR [file dirname [file normalize [info script]]]
set RTL_DIR [file normalize $SYN_DIR/../RTL]

file mkdir $SYN_DIR/report
file mkdir $SYN_DIR/output

read_verilog $RTL_DIR/rgb_to_gray.v
read_verilog $RTL_DIR/window_generator.v
read_verilog $RTL_DIR/mean_filter.v
read_verilog $RTL_DIR/median_filter.v
read_verilog $RTL_DIR/sobel.v
read_verilog $RTL_DIR/edge_detection_engine.v

current_design edge_detection_engine
link
source -echo -verbose $SYN_DIR/constraint.sdc

set_fix_multiple_port_nets -all -buffer_constants [get_designs *]
compile -map_effort high -area_effort high
compile -map_effort high -area_effort high -inc

report_area   > $SYN_DIR/report/area.log
report_timing > $SYN_DIR/report/timing.log
report_qor    > $SYN_DIR/report/qor.log
write_sdf $SYN_DIR/output/edge_detection_engine_syn.sdf
write -format verilog -hierarchy -output $SYN_DIR/output/edge_detection_engine_syn.v
exit
