#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# scripts/check_conventions.sh
#
# 只檢查「這條 branch 新增或改到的檔案」，避免舊檔案的歷史債一次爆出來。
# CI 會對每個 PR 執行；本機也可以先跑一次再 push。
#
#   ./scripts/check_conventions.sh                 # 對 origin/main
#   ./scripts/check_conventions.sh --base origin/feat/b
#   ./scripts/check_conventions.sh --all           # 檢查所有 tracked 檔案
#
# Exit code: 0 = 通過（可能有 warning），1 = 有 error，2 = 參數或環境錯誤。
# ---------------------------------------------------------------------------
set -uo pipefail

base="origin/main"
mode="diff"

usage() {
    sed -n '3,12p' "$0" | sed 's/^# \{0,1\}//'
}

while [ $# -gt 0 ]; do
    case "$1" in
        --base) base="${2:-}"; shift 2 ;;
        --all)  mode="all"; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "unknown argument: $1" >&2; usage >&2; exit 2 ;;
    esac
done

repo=$(git rev-parse --show-toplevel) || exit 2
cd "$repo" || exit 2

errors=0
warnings=0
err()  { echo "ERROR   $*"; errors=$((errors + 1)); }
warn() { echo "WARNING $*"; warnings=$((warnings + 1)); }

if [ "$mode" = "all" ]; then
    mapfile -t files < <(git ls-files)
else
    git rev-parse --verify -q "$base" >/dev/null || {
        echo "ERROR   base ref '$base' 不存在；先 git fetch origin" >&2
        exit 2
    }
    mapfile -t files < <(git diff --name-only --diff-filter=ACMR "$base"...HEAD)
fi

echo "==== check_conventions: ${#files[@]} file(s), mode=$mode, base=$base ===="

# 1. 合併衝突標記 -----------------------------------------------------------
text_re='\.(v|sv|vh|md|sh|tcl|sdc|py|yml|yaml|csv|txt|json|cfg)$'
for f in "${files[@]}"; do
    [ -f "$f" ] || continue
    [[ "$f" =~ $text_re ]] || continue
    if grep -qE '^(<<<<<<<|=======$|>>>>>>>)' "$f"; then
        err "$f: 檔案內還有合併衝突標記"
    fi
done

# 2. 不該進版控的產物 -------------------------------------------------------
for f in "${files[@]}"; do
    case "$f" in
        *.vcd|*.fsdb|*.wlf|*.shm|*.sdf|*.ddc|*.svf|*.vpd|*.log)
            err "$f: 模擬／合成產物不可進版控（見 .gitignore）" ;;
        SYN/report/*|SYN/output/*)
            case "$f" in
                */.gitkeep) ;;
                *) err "$f: DC 報告與 netlist 不可進版控" ;;
            esac ;;
        Simulation/*)
            case "$f" in
                */.gitkeep) ;;
                *) err "$f: Simulation/ 只放產物，不可進版控" ;;
            esac ;;
        __pycache__/*|*.pyc|INCA_libs/*|worklib/*|csrc/*|simv*)
            err "$f: 工具產物不可進版控" ;;
    esac
done

# 3. 大檔案 -----------------------------------------------------------------
for f in "${files[@]}"; do
    [ -f "$f" ] || continue
    size=$(wc -c <"$f")
    if [ "$size" -gt 20000000 ]; then
        err "$f: $((size / 1000000)) MB，超過 20 MB 上限；改用 Git LFS 或雲端連結"
    fi
done

# 4. RTL 檔名與 module 名稱一致 ---------------------------------------------
for f in "${files[@]}"; do
    case "$f" in
        RTL/*.v) ;;
        *) continue ;;
    esac
    [ -f "$f" ] || continue
    mod=$(grep -m1 -oE '^[[:space:]]*module[[:space:]]+[A-Za-z_][A-Za-z0-9_]*' "$f" |
          awk '{print $2}')
    stem=$(basename "$f" .v)
    base_mod=$(printf '%s' "$stem" | sed -E 's/_v[0-9].*$//')
    if [ -z "$mod" ]; then
        err "$f: 找不到 module 宣告"
    elif [ "$mod" != "$stem" ] && [ "$mod" != "$base_mod" ]; then
        err "$f: module 名稱 '$mod' 與檔名 '$stem' 不一致（版本檔請用 <module>_v<N>.v）"
    fi
done

# 5. Top 必須保留單檔官方 flow 的 include 區塊 -------------------------------
top="RTL/edge_detection_engine.v"
if printf '%s\n' "${files[@]}" | grep -qx "$top"; then
    for mod in rgb_to_gray window_generator mean_filter median_filter sobel; do
        if grep -qE "^[[:space:]]*${mod}[[:space:]]+u_" "$top"; then
            if ! grep -qE "^\`include[[:space:]]+\"\.\./RTL/${mod}\.v\"" "$top"; then
                err "$top: 實例化 ${mod} 卻缺少 \`include \"../RTL/${mod}.v\"（官方單檔 tb flow 會失敗）"
            fi
        fi
    done
fi

# 6. RTL 檔頭欄位（warning，不擋 PR）----------------------------------------
for f in "${files[@]}"; do
    case "$f" in
        RTL/*.v) ;;
        *) continue ;;
    esac
    [ -f "$f" ] || continue
    for field in Version Approach Selected; do
        grep -qE "^//[[:space:]]*${field}:" "$f" ||
            warn "$f: 檔頭缺少 '$field:'（見 docs/RTL_Naming_Convention.md）"
    done
done

echo "==== $errors error(s), $warnings warning(s) ===="
[ "$errors" -eq 0 ]
