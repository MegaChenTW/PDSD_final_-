#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# scripts/run_unit_tests.sh
#
# 跑 A/B/C 的 self-checking unit testbench，印出 PASS/FAIL 並在失敗時非零退出。
# 本機與 CI 共用；參數一律相對於指定目錄（B 的 TB 用 `include "./..."`）。
#
#   ./scripts/run_unit_tests.sh
# ---------------------------------------------------------------------------
set -uo pipefail

repo=$(git rev-parse --show-toplevel) || exit 2
cd "$repo" || exit 2

command -v iverilog >/dev/null || { echo "ERROR iverilog 不在 PATH" >&2; exit 2; }
command -v vvp >/dev/null || { echo "ERROR vvp 不在 PATH" >&2; exit 2; }

tmp=$(mktemp -d "${TMPDIR:-/tmp}/pdsd-tb.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

failed=0
run_tb() {
    local name=$1 dir=$2 tb=$3
    shift 3
    local vvp="$tmp/${name}.vvp"
    local log="$tmp/${name}.log"

    if ! (cd "$dir" && iverilog -g2012 -o "$vvp" "$tb" "$@") >"$log" 2>&1; then
        echo "FAIL   $name: 編譯失敗"
        sed -n '1,8p' "$log" | sed 's/^/       /'
        failed=$((failed + 1))
        return
    fi
    if ! vvp "$vvp" >"$log" 2>&1; then
        echo "FAIL   $name: 模擬回傳非零"
        tail -8 "$log" | sed 's/^/       /'
        failed=$((failed + 1))
        return
    fi
    if grep -qE '^(FAIL|ERROR)|Failed Tests *: *[1-9]|Total Errors *: *[1-9]' "$log"; then
        echo "FAIL   $name: $(grep -E '^(FAIL|ERROR)|Failed Tests|Total Errors' "$log" | tail -1)"
        failed=$((failed + 1))
        return
    fi
    echo "PASS   $name — $(grep -E '^(PASS|ALL PASS)' "$log" | tail -1)"
}

# A：combinational 模組
run_tb rgb_to_gray      .   Unit_Test/tb_rgb_to_gray.v RTL/rgb_to_gray.v
run_tb sobel            .   Unit_Test/tb_sobel.v       RTL/sobel.v

# B：TB 內用 `include "./mean_filter.v"`，必須在 RTL/ 下編譯
run_tb mean_filter      RTL ../Unit_Test/tb_mean_filter.v
run_tb median_filter    RTL ../Unit_Test/tb_median_filter.v

# C：TB 沒有 include，直接給 RTL 檔
run_tb window_generator .   Unit_Test/tb_window_generator.v RTL/window_generator.v

echo "==== unit tests: $failed failure(s) ===="
[ "$failed" -eq 0 ]
