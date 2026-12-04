# ============================================================================
# Design Compiler synthesis script (skeleton)
# Owner : Member C
# Usage : dc_shell -f SYN/DC_syn.tcl
# ============================================================================

set TOP      edge_detection_engine
set RTL_DIR  ./RTL
set REPORT_DIR ./SYN/report
set OUTPUT_DIR ./SYN/output

set search_path [list . $RTL_DIR]

# TODO(Member C): point these at the libraries provided by the course.
# set target_library  "..."
# set link_library    "* $target_library"

# TODO(Member C): list every RTL file explicitly, or use analyze -f verilog.
# analyze -format verilog [list \
#     $RTL_DIR/rgb_to_gray.v \
#     $RTL_DIR/window_generator.v \
#     $RTL_DIR/mean_filter.v \
#     $RTL_DIR/median_filter.v \
#     $RTL_DIR/sobel.v \
#     $RTL_DIR/edge_detection_engine.v \
# ]
# elaborate $TOP
# link

source ./SYN/constraint.sdc

# TODO(Member C): compile, then write reports and netlist.
# compile_ultra
# report_area   > $REPORT_DIR/area.rpt
# report_timing > $REPORT_DIR/timing.rpt
# write -format verilog -hierarchy -output $OUTPUT_DIR/${TOP}_syn.v
# write_sdf $OUTPUT_DIR/${TOP}_syn.sdf
