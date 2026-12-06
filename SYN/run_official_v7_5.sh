#!/usr/bin/env bash
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
period=${1:-16.0}
if [[ ! "$period" =~ ^[0-9]+([.][0-9]+)?$ ]] || ! awk -v p="$period" 'BEGIN { exit !(p > 0) }'; then
    echo "Usage: $0 [positive clock period in ns]" >&2
    exit 2
fi

run_dir=$(mktemp -d "${RUN_PARENT:-${TMPDIR:-/tmp}}/pdsd-v75.XXXXXXXX")
echo "RUN_DIR=$run_dir"
cp -R "$repo/Documentation/edge_detection_engine/." "$run_dir/"
rtl="$repo/RTL"
# The official flow reads one file. Include the selected implementation once.
cat "$rtl/edge_detection_engine.v" "$rtl/rgb_to_gray.v" \
    "$rtl/mean_filter.v" "$rtl/median_filter.v" \
    "$rtl/window_generator_v7_5.v" "$rtl/sobel.v" \
    > "$run_dir/RTL/edge_detection_engine.v"

tb="$run_dir/SIM/tb.v"
sdc="$run_dir/SYN/edge_detection_engine.sdc"
sed -i -E "s/(CLK_PERIOD[[:space:]]*=[[:space:]]*)[0-9.]+/\1$period/" "$tb"
sed -i -E "s/^(set cycle[[:space:]]+)[0-9.]+/\1$period/" "$sdc"
# FSDB dumping requires a separately installed PLI. Disable only the waveform
# calls in the temporary copy, preserving all stimulus, checks and SDF loading.
sed -i '/^[[:space:]]*\$fsdbDump/d' "$tb"

check_patterns() {
    local log=$1 pattern
    for pattern in 1 2 3 4; do
        if ! grep -Eq "^PASS pat $pattern mode [01] +16384 pixels" "$log"; then
            echo "Missing passing pat$pattern in $log" >&2
            return 1
        fi
    done
    if grep -Eq '^FAIL|^MISMATCH' "$log"; then
        echo "Unexpected failure in $log" >&2
        return 1
    fi
    grep -E '^PASS pat|TOTAL cycles' "$log"
}

cd "$run_dir/SIM"
"${NCVERILOG:-ncverilog}" tb.v +access+r +nclibdirname+rtl_work -l rtl.log > rtl.console 2>&1
check_patterns rtl.log

cd "$run_dir/SYN"
"${DC_SHELL:-dc_shell}" -f DC_syn.tcl > synthesis.log 2>&1
test -s output/edge_detection_engine_syn.sdf
test -s output/edge_detection_engine_syn.v
if grep -q '^Error:' synthesis.log; then
    echo "DC reported errors in $PWD/synthesis.log" >&2
    exit 1
fi
grep 'Total cell area' report/area.log
grep 'slack (' report/timing.log

cd "$run_dir/SIM"
"${NCVERILOG:-ncverilog}" tb.v +access+r +define+GLS +ncnowarn+CUVWSP \
    +sdf_verbose +nclibdirname+gls_work -l gls.log > gls.console 2>&1
check_patterns gls.log
grep 'SDF statistics' gls.log
if grep -qi 'timing violation' gls.log; then
    echo "Timing violations found in $PWD/gls.log" >&2
    exit 1
fi
