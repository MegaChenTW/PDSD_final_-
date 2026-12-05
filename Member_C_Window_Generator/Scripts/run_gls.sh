#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
VERSION=${1:-V1_baseline}; POLICY=${2:-bubble}
source "$ROOT/Config/setup.local.sh"
: "${CELL_VERILOG:?Set CELL_VERILOG}" "${CLK_PERIOD:?Set CLK_PERIOD}"
SYN="$ROOT/Runs/$VERSION/SYN/clk_$CLK_PERIOD/output"
OUT="$ROOT/Runs/$VERSION/GLS/clk_${CLK_PERIOD}_${POLICY}"
mkdir -p "$OUT"; cd "$OUT"
cp "$SYN/window_generator.sdf" .
args=(+access+r +define+GLS +define+CLK_PERIOD=$CLK_PERIOD)
[[ "$POLICY" == continuous ]] && args+=(+define+NO_BUBBLE)
ncverilog "$CELL_VERILOG" "$SYN/window_generator_syn.v" "$ROOT/Testbench/tb_window_generator.v" "${args[@]}" | tee sim.log
grep -q 'ALL PASS' sim.log && ! grep -q 'FAIL errors=' sim.log
