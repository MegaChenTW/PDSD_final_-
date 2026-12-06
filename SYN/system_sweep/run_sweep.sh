#!/bin/bash
# Total-synthesis sweep: same total_top.v, different C window_generator variant.
# A_DIR/B_DIR must point at implemented A/B RTL (the main RTL/ is still skeleton).
# Usage:
#   A_DIR=/path/to/a RTL B_DIR=/path/to/b RTL CLK_NS=10 ./SYN/system_sweep/run_sweep.sh
set -euo pipefail

ROOT=$(git rev-parse --show-toplevel)
A_DIR=${A_DIR:-$ROOT/RTL}
B_DIR=${B_DIR:-$ROOT/RTL}
CLK_NS=${CLK_NS:-10}
SERVER=${SERVER:-PDSD_server}
FILTER=${FILTER:-$HOME/PDSD_server/ssh-banner-filter.sh}
WORK=${WORK:-/tmp/opencode/system_sweep}
CSV=${CSV:-$ROOT/SYN/system_sweep/results.csv}
REPORT_DIR=${REPORT_DIR:-$ROOT/SYN/system_sweep/report}
SETUP=$ROOT/Documentation/edge_detection_engine/SYN/.synopsys_dc.setup
SDC_SRC=$ROOT/Documentation/edge_detection_engine/SYN/edge_detection_engine.sdc

for f in "$A_DIR/rgb_to_gray.v" "$A_DIR/sobel.v" \
         "$B_DIR/mean_filter.v" "$B_DIR/median_filter.v"; do
    [ -f "$f" ] || { echo "missing $f" >&2; exit 1; }
done
if grep -q 'TODO(Member A)' "$A_DIR/rgb_to_gray.v" "$A_DIR/sobel.v"; then
    echo "A_DIR still has skeleton modules; set A_DIR to implemented A RTL" >&2
    exit 1
fi
if grep -q 'TODO(Member B)' "$B_DIR/mean_filter.v" "$B_DIR/median_filter.v"; then
    echo "B_DIR still has skeleton modules; set B_DIR to implemented B RTL" >&2
    exit 1
fi

mkdir -p "$WORK" "$REPORT_DIR"
echo "variant,area,cells,arrival_ns,slack_ns,status" > "$CSV"

run_one () {
    variant=$1
    window=$2
    stage=$WORK/$variant
    rm -rf "$stage"
    mkdir -p "$stage"
    cp "$ROOT/SYN/system_sweep/total_top.v" "$stage/edge_detection_engine.v"
    cp "$A_DIR/rgb_to_gray.v" "$A_DIR/sobel.v" "$stage/"
    cp "$B_DIR/mean_filter.v" "$B_DIR/median_filter.v" "$stage/"
    cp "$window" "$stage/window_generator.v"
    cp "$SETUP" "$stage/.synopsys_dc.setup"
    sed "s/set cycle 20.0/set cycle ${CLK_NS}.0/" "$SDC_SRC" > "$stage/design.sdc"
    cat > "$stage/run.tcl" <<'TCL'
set TOP edge_detection_engine
file mkdir report output
read_verilog rgb_to_gray.v
read_verilog window_generator.v
read_verilog mean_filter.v
read_verilog median_filter.v
read_verilog sobel.v
read_verilog edge_detection_engine.v
current_design $TOP
link
source -echo -verbose design.sdc
set_fix_multiple_port_nets -all -buffer_constants [get_designs *]
compile -map_effort high -area_effort high
compile -map_effort high -area_effort high -inc
report_area > report/area.log
report_reference > report/reference.log
report_timing > report/timing.log
report_qor > report/qor.log
write_sdf output/design.sdf
write -format verilog -hierarchy -output output/design_syn.v
exit
TCL

    echo "=== $variant (${CLK_NS} ns) ==="
    ssh -T "$SERVER" "rm -rf ~/PDSD_total_sweep/$variant; mkdir -p ~/PDSD_total_sweep/$variant" >/dev/null
    rsync -az -e "$FILTER" "$stage/" "$SERVER:~/PDSD_total_sweep/$variant/"
    ssh -T "$SERVER" "source /usr/cad/lib/.tcshrc >& /dev/null; cd ~/PDSD_total_sweep/$variant; rm -f dc.log; dc_shell -f run.tcl >& dc.log; echo DC_STATUS=\$status" 2>&1 | tee "$stage/status.txt"
    rsync -az -e "$FILTER" "$SERVER:~/PDSD_total_sweep/$variant/report/" "$stage/report/"
    cp "$stage/report/area.log" "$REPORT_DIR/${variant}_area.log" 2>/dev/null || true
    cp "$stage/report/timing.log" "$REPORT_DIR/${variant}_timing.log" 2>/dev/null || true
    python3 - "$variant" "$stage" "$CSV" <<'PY'
import sys, re, pathlib
variant, stage, csv = sys.argv[1], pathlib.Path(sys.argv[2]), sys.argv[3]
a=(stage/'report/area.log').read_text(errors='replace')
t=(stage/'report/timing.log').read_text(errors='replace')
def g(pat,s):
    m=re.search(pat,s); return m.group(1) if m else 'TBD'
area=g(r'Total cell area:\s*([0-9.]+)',a)
cells=g(r'Number of cells:\s*([0-9]+)',a)
arr=g(r'data arrival time\s*([0-9.]+)',t)
slack=g(r'slack \((?:MET|VIOLATED)\)\s*([-0-9.]+)',t)
status='MET' if 'slack (MET)' in t else ('VIOLATED' if 'slack (VIOLATED)' in t else 'TBD')
with open(csv,'a') as f:
    f.write(f'{variant},{area},{cells},{arr},{slack},{status}\n')
print(f'{variant}: area={area} cells={cells} arrival={arr} slack={slack} {status}')
PY
}

run_one v4_5 "$ROOT/RTL/window_generator.v"
run_one v7_5 "$ROOT/RTL/windows_generator_v7_5.v"
run_one v7_6 "$ROOT/RTL/windows_generator_v7_6.v"
run_one v8_8 "$ROOT/RTL/windows_generator_v8_8.v"
echo "CSV: $CSV"
cat "$CSV"
