#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
VERSION=${1:-V1_baseline}
[[ -f "$ROOT/Config/setup.local.sh" ]] || { echo 'Create Config/setup.local.sh first'; exit 1; }
source "$ROOT/Config/setup.local.sh"
: "${TARGET_LIB:?Set TARGET_LIB}" "${CLK_PERIOD:?Set CLK_PERIOD}"
export TARGET_LIB CLK_PERIOD LINK_LIB=${LINK_LIB:-}
export RTL_FILE="$ROOT/RTL/$VERSION/window_generator.v" SDC_FILE="$ROOT/SYN/constraint.sdc"
[[ -f "$RTL_FILE" ]] || exit 1
OUT="$ROOT/Runs/$VERSION/SYN/clk_$CLK_PERIOD"
mkdir -p "$OUT"; cd "$OUT"
cp "$RTL_FILE" rtl_snapshot.v; cp "$SDC_FILE" constraint_snapshot.sdc
printf 'version=%s
period=%s
target=%s
link=%s
' "$VERSION" "$CLK_PERIOD" "$TARGET_LIB" "$LINK_LIB" > run_config.txt
dc_shell -f "$ROOT/SYN/DC_syn.tcl" | tee dc.log
