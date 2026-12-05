#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
VERSION=${1:-V1_baseline}; SIZE=${2:-small}; POLICY=${3:-bubble}
RTL="$ROOT/RTL/$VERSION/window_generator.v"
[[ -f "$RTL" ]] || { echo "Missing RTL: $RTL"; exit 1; }
[[ "$SIZE" == small || "$SIZE" == full ]] || exit 1
[[ "$POLICY" == bubble || "$POLICY" == continuous ]] || exit 1
if [[ -f "$ROOT/Config/setup.local.sh" ]]; then source "$ROOT/Config/setup.local.sh"; fi
OUT="$ROOT/Runs/$VERSION/RTL_SIM/${SIZE}_${POLICY}"
mkdir -p "$OUT"; cd "$OUT"
args=(+access+r +define+CLK_PERIOD=${CLK_PERIOD:-20})
[[ "$SIZE" == small ]] && args+=(+define+SMALL)
[[ "$POLICY" == continuous ]] && args+=(+define+NO_BUBBLE)
ncverilog "$RTL" "$ROOT/Testbench/tb_window_generator.v" "${args[@]}" | tee sim.log
grep -q 'ALL PASS' sim.log && ! grep -q 'FAIL errors=' sim.log
