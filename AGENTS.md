# AGENTS.md — PDSD Final Edge Detection Engine

This file is the shared agreement for every human and every AI agent in this
repository (OpenCode, Codex, Claude Code, Cursor…). When an agent's default
behaviour conflicts with this file, this file wins.

本檔只寫「和 repo 管理有關」的規則。工具鏈、機器路徑、本機模擬指令一律留在
不進版控的 `AGENTS.local.md`，不要推進 repo。

Read also: `README.md`, `docs/Edge_Detection_Design_Spec.md`,
`docs/Git_Workflow.md`, `docs/Agent_Conventions.md`.

## Hard rules (non-negotiable)

1. Never push to `main`; open a PR from your `feat/<member>` branch and
   `git rebase main` before opening it. Resolve your own conflicts.
2. Only touch files you own (see Ownership). `README.md`, `AGENTS.md`, `docs/`,
   `.gitignore`, `.github/`, `scripts/` are shared — say so in the PR and notify
   the group first.
3. Keep the `` `include "../RTL/*.v" `` block in `RTL/edge_detection_engine.v`.
   The official flow compiles one file; removing it breaks `ncverilog tb.v`.
4. Never commit generated artifacts (`*.vcd`, `*.fsdb`, `*.sdf`, `SYN/report/`,
   `SYN/output/`, `Simulation/`, `__pycache__/`).
5. Commit and PR titles use `type(scope): ...`. A PR without real test evidence
   (what ran, result, date) is not reviewable and will be sent back.
6. Do not fabricate measurements. If something was not run, write "未測".
7. Do not pick a module variant (V4.5 / V7.5 / V7.6 …) on your own. Ask.

## Project state

- 128 × 128 RGB edge detection engine: RGB→Gray → 3×3 window → mean/median →
  second 3×3 window → Sobel + threshold.
- Team split:
  - A = RGB→Gray + Sobel/Threshold
  - B = mean/median + golden model + system verification
  - C = window generator + control/top + synthesis/GLS
- `main` is the integration branch and must always compile; it only takes PRs.
- Member branches are `feat/a`, `feat/b`, `feat/c`. They stay alive and are
  reused for every PR.

## Directory semantics

| Path | Rule |
|---|---|
| `Documentation/` | Course/TA handouts and official templates only. Read-only. |
| `docs/` | Team design notes, interfaces, timing, measurements, verification. |
| `RTL/` | Synthesizable RTL. |
| `Unit_Test/` | Per-module self-checking testbenches. |
| `Reference_Model/` | B's Python golden model. |
| `SYN/` | C's synthesis flow; `report/` and `output/` are generated. |
| `Simulation/` | Generated simulation output, never committed. |
| `pattern/` | Official test data. Keep the relative paths. |
| `AI_Log/` | Human–AI collaboration logs. |

## Ownership

| Owner | Files |
|---|---|
| A | `RTL/rgb_to_gray.v`, `RTL/sobel.v`, matching `Unit_Test/tb_*.v` |
| B | `RTL/mean_filter.v`, `RTL/median_filter.v`, `Reference_Model/`, matching TBs |
| C | `RTL/window_generator*.v`, `RTL/edge_detection_engine.v`, `SYN/`, matching TB |

Do not overwrite another member's module; ask them or open an issue instead.

## Convention gate

```sh
./scripts/check_conventions.sh     # changed files only, vs origin/main
./scripts/run_unit_tests.sh        # all self-checking unit TBs
```

CI runs both on every PR. `.github/pull_request_template.md` is mandatory: fill
the 測過什麼 table with real commands, results and dates.

## Interface changes

If a port, bit width or valid/latency convention changes, update
`docs/Edge_Detection_Design_Spec.md` and notify A/B/C in the same PR.
