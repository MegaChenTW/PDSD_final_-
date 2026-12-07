#!/bin/bash
# Full-top 10 ns sweep: C window variants x A implementation profiles.
# B is fixed to the current main RTL (mean_filter.v / median_filter.v).
set -euo pipefail

ROOT=$(git rev-parse --show-toplevel)
SERVER=${SERVER:-PDSD_server}
FILTER=${FILTER:-$HOME/PDSD_server/ssh-banner-filter.sh}
CLK_NS=${CLK_NS:-10}
WORK=${WORK:-/tmp/opencode/full_sweep}
CSV=${CSV:-$ROOT/SYN/system_sweep/full_sweep_${CLK_NS}ns.csv}
REPORT_DIR=${REPORT_DIR:-/tmp/opencode/full_sweep_report}
SETUP=$ROOT/Documentation/edge_detection_engine/SYN/.synopsys_dc.setup
SDC_SRC=$ROOT/Documentation/edge_detection_engine/SYN/edge_detection_engine.sdc
TOP=$ROOT/SYN/system_sweep/total_top.v

mkdir -p "$WORK" "$REPORT_DIR"
echo "window,a_profile,area,cells,arrival_ns,slack_ns,status,startpoint,endpoint" > "$CSV"

run_one () {
    window_name=$1
    window_file=$2
    a_name=$3
    a_rgb=$4
    a_sobel=$5

    tag="${window_name}__${a_name}"
    stage=$WORK/$tag
    rm -rf "$stage"
    mkdir -p "$stage"

    cp "$TOP" "$stage/edge_detection_engine.v"
    cp "$a_rgb" "$stage/rgb_to_gray.v"
    cp "$a_sobel" "$stage/sobel.v"
    cp "$ROOT/RTL/mean_filter.v" "$stage/"
    cp "$ROOT/RTL/median_filter.v" "$stage/"
    cp "$window_file" "$stage/window_generator.v"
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
report_timing > report/timing.log
report_qor > report/qor.log
write_sdf output/design.sdf
write -format verilog -hierarchy -output output/design_syn.v
exit
TCL

    echo "=== $tag (${CLK_NS} ns) ==="
    ssh -T "$SERVER" "rm -rf ~/PDSD_full_sweep/$tag; mkdir -p ~/PDSD_full_sweep/$tag" >/dev/null
    rsync -az -e "$FILTER" "$stage/" "$SERVER:~/PDSD_full_sweep/$tag/"
    ssh -T "$SERVER" "source /usr/cad/lib/.tcshrc >& /dev/null; cd ~/PDSD_full_sweep/$tag; rm -f dc.log; dc_shell -f run.tcl >& dc.log; echo DC_STATUS=\$status" > "$stage/status.txt" 2>&1
    cat "$stage/status.txt"
    rsync -az -e "$FILTER" "$SERVER:~/PDSD_full_sweep/$tag/report/" "$stage/report/"
    cp "$stage/report/area.log" "$REPORT_DIR/${tag}_area.log" 2>/dev/null || true
    cp "$stage/report/timing.log" "$REPORT_DIR/${tag}_timing.log" 2>/dev/null || true

    python3 - "$window_name" "$a_name" "$stage" "$CSV" <<'PY'
import sys, re, pathlib
window, a_name, stage, csv = sys.argv[1], sys.argv[2], pathlib.Path(sys.argv[3]), sys.argv[4]
a=(stage/'report/area.log').read_text(errors='replace')
t=(stage/'report/timing.log').read_text(errors='replace')
def g(pat,s):
    m=re.search(pat,s); return m.group(1).strip() if m else 'TBD'
area=g(r'Total cell area:\s*([0-9.]+)',a)
cells=g(r'Number of cells:\s*([0-9]+)',a)
arr=g(r'data arrival time\s*([0-9.]+)',t)
slack=g(r'slack \((?:MET|VIOLATED)\)\s*([-0-9.]+)',t)
status='MET' if 'slack (MET)' in t else ('VIOLATED' if 'slack (VIOLATED)' in t else 'TBD')
start=g(r'Startpoint:\s*([^\n]+)',t)
end=g(r'Endpoint:\s*([^\n]+)',t)
with open(csv,'a') as f:
    f.write(f'{window},{a_name},{area},{cells},{arr},{slack},{status},"{start}","{end}"\n')
print(f'{window}/{a_name}: area={area} cells={cells} arrival={arr} slack={slack} {status}')
PY
}

for w in "v4_5:$ROOT/RTL/window_generator.v" \
         "v7_5:$ROOT/RTL/window_generator_v7_5.v" \
         "v7_6:$ROOT/RTL/window_generator_v7_6.v" \
         "v8_8:$ROOT/RTL/window_generator_v8_8.v"; do
    wname=${w%%:*}; wfile=${w#*:}
    for a in "base:$ROOT/RTL/rgb_to_gray.v:$ROOT/RTL/sobel.v" \
             "pipe3:$ROOT/RTL/rgb_to_gray_v2.v:$ROOT/RTL/sobel_v3.v" \
             "pipe4:$ROOT/RTL/rgb_to_gray_v3.v:$ROOT/RTL/sobel_v4.v" \
             "mix:$ROOT/RTL/rgb_to_gray_v2.v:$ROOT/RTL/sobel_v4.v"; do
        IFS=: read -r aname argb asob <<< "$a"
        run_one "$wname" "$wfile" "$aname" "$argb" "$asob"
    done
done

echo "CSV: $CSV"
cat "$CSV"
