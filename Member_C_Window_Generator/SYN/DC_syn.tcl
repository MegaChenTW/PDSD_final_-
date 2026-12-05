# Unit synthesis only; run through Scripts/run_syn.sh.
set target_library $::env(TARGET_LIB)
set link_library "* $target_library $::env(LINK_LIB)"
set top window_generator
file mkdir work report output
define_design_lib WORK -path work
analyze -format verilog $::env(RTL_FILE)
elaborate $top
current_design $top
link
source $::env(SDC_FILE)
check_design > report/check_design.log
compile
report_area > report/area.log
report_timing -max_paths 10 > report/timing.log
report_qor > report/qor.log
report_constraint -all_violators > report/constraints.log
report_power > report/power.log
write -format verilog -hierarchy -output output/window_generator_syn.v
write -format ddc -hierarchy -output output/window_generator.ddc
write_sdf output/window_generator.sdf
exit
