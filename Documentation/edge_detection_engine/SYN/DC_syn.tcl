# Do not modify the following code !!!
set SYN_DIR [file dirname [file normalize [info script]]]
set RTL_DIR [file normalize $SYN_DIR/../RTL]

file mkdir report
file mkdir output

read_verilog $RTL_DIR/edge_detection_engine.v
current_design edge_detection_engine
link

source -echo -verbose $SYN_DIR/edge_detection_engine.sdc

set_fix_multiple_port_nets \
    -all \
    -buffer_constants [get_designs *]

compile -map_effort high -area_effort high
compile -map_effort high -area_effort high -inc

report_area   > report/area.log
report_timing > report/timing.log
report_qor    > report/edge_detection_engine_syn.qor

write -format ddc     -hierarchy -output output/edge_detection_engine_syn.ddc
write_sdf output/edge_detection_engine_syn.sdf
write_file -format verilog -hierarchy -output output/edge_detection_engine_syn.v
