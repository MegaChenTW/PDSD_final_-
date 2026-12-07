# AGENTS.md — PDSD Final Edge Detection Engine

This file is the working agreement for humans and AI agents in this repository.
Read it together with `README.md` and `docs/Edge_Detection_Design_Spec.md`.

> **Scope — 本檔進版控，一體適用。** 任何 agent（OpenCode、Codex、Claude Code、
> Cursor…）與人類組員都必須遵守；agent 的預設行為與本檔衝突時，以本檔為準。
> 送出 PR 前必須通過 `scripts/check_conventions.sh` 與 `scripts/run_unit_tests.sh`
> （CI 也會跑）。規範的來由與事故紀錄見 `docs/Agent_Conventions.md`。
> 沒有讀完本檔就動 RTL 的 PR 會被退回。

## Hard rules (non-negotiable)

1. Never push to `main`; always open a PR from your `feat/<member>` branch, and
   `git rebase main` before opening it. Resolve your own conflicts.
2. Only touch files you own. `RTL/edge_detection_engine.v`, `README.md`,
   `AGENTS.md`, `docs/`, `.gitignore`, `.github/`, `scripts/` are shared — say so
   in the PR and notify the group first.
3. Keep the `` `include "../RTL/*.v" `` block in `RTL/edge_detection_engine.v`.
   The official flow compiles one file; removing it breaks `ncverilog tb.v`.
4. Never commit generated artifacts (`*.vcd`, `*.fsdb`, `*.sdf`, `SYN/report/`,
   `SYN/output/`, `Simulation/`, `__pycache__/`).
5. Commit and PR titles use `type(scope): ...`; a PR without test evidence
   (what ran, result, date) is not reviewable and will be sent back.
6. Do not fabricate measurements. If something was not run, write "未測".
7. Do not pick a module variant (V4.5 / V7.5 / V7.6 …) on your own. Ask.

## Project state

- 128 × 128 RGB edge detection engine: RGB→Gray → 3×3 window → mean/median →
  second 3×3 window → Sobel + threshold.
- Team split: A = RGB→Gray + Sobel/Threshold; B = mean/median + golden model +
  system verification; C = window generator + control/top + synthesis/GLS.
- Integration branch is `main`. Members work on `feat/a`, `feat/b`, `feat/c` and
  open PRs into `main`. Do not push directly to `main`.
- A's `rgb_to_gray` and `sobel` are currently **combinational, 0-cycle latency**.
  Do not add pipeline stages to A "for speed" unless integrated synthesis proves
  A is on the critical path. The score is area × (cycles × period), so an
  unnecessary pipeline is a double loss.

## Directory semantics

- `Documentation/` — course/TA handouts and official reference files only
  (PDFs, official RTL/TB/SYN templates, patterns). Treat as read-only. Do not
  put team design notes here.
- `docs/` — team discussion, design decisions, module interfaces, timing,
  measurement and verification records. Add `docs/<member>_*.md`.
- `RTL/` — synthesizable RTL. `Unit_Test/` — per-module self-checking TBs.
  `Reference_Model/` — B's Python golden model. `SYN/` — C's synthesis flow.
  `Simulation/` — generated simulation outputs (ignored). `pattern/` — official
  test data, keep relative paths. `AI_Log/` — human–AI collaboration logs.
- `docs/Edge_Detection_Design_Spec.md` is the team interface contract. If a port
  or valid/latency convention changes, update it and notify A/B/C.

## Ownership

- A: `RTL/rgb_to_gray.v`, `RTL/sobel.v`, `Unit_Test/tb_rgb_to_gray.v`,
  `Unit_Test/tb_sobel.v`.
- B: `RTL/mean_filter.v`, `RTL/median_filter.v`, `Reference_Model/golden_model.py`,
  `Unit_Test/tb_mean_filter.v`, `Unit_Test/tb_median_filter.v`.
- C: `RTL/window_generator.v`, `RTL/edge_detection_engine.v`, `SYN/*`,
  `Unit_Test/tb_window_generator.v`, GLS.
- Shared files (`README.md`, `AGENTS.md`, `docs/`, `.gitignore`) need a heads-up
  in the group chat before editing. Do not overwrite another member's module.

## A implementation rules

- `rgb_to_gray`: use the reduced form
  `77*(R + 2G) - 4G + 29*B`, output `sum[15:8]`. Keep the intermediate
  `p77+p29` in 17 bits (max 66300); the final sum is 65280 max.
  DC PPA: 2415 area / 8.37 ns, versus 2807 / 7.33 ns for the direct
  `77R+150G+29B` form. Fall back to direct only if integration shows A on the
  system critical path.
- `sobel`: share `S=w8-w0`, `D=w2-w6`; then
  `Gx = S + D + 2*(w5-w3)` and `Gy = S - D + 2*(w7-w1)`.
  Use 9-bit signed differences, 10-bit first-stage sums, 11-bit final Gx/Gy.
  DC PPA: 2746 area / 7.63 ns, versus 2807 / 7.61 ns for the 11-bit version.
- Threshold is strict: `|G| > 128` → 255, otherwise 0. `±128` must output 0.
  Two comparators are cheaper than an absolute-value adder (3350 area).
- No `/` or `%` except powers of two. No variable multipliers. Avoid `2*w`
  with an unsized literal; use `{w,1'b0}` or a sized shift.
- `o_valid = i_valid` while combinational. If latency changes, document it in
  `docs/` and tell C so the top-level valid alignment is updated.
- Reset: module ports are fixed, but combinational A modules do not consume
  `rst`. Do not add wide reset muxes without a reason.
- Verification status: RTL 1M random each, RGB exhaustive 16.7M, and
  SDF-annotated GLS on the server passed. Do not regress these.

## Local simulation (authoritative for RTL function)

Local machine has `iverilog`/`vvp` (no `dc_shell`). Run from the repo root:

```sh
iverilog -g2012 -Wall -o /tmp/tb_rgb.vvp \
    Unit_Test/tb_rgb_to_gray.v RTL/rgb_to_gray.v
vvp /tmp/tb_rgb.vvp

iverilog -g2012 -Wall -o /tmp/tb_sobel.vvp \
    Unit_Test/tb_sobel.v RTL/sobel.v
vvp /tmp/tb_sobel.vvp
```

Expected: `PASS: tb_rgb_to_gray` and `PASS: tb_sobel` with zero errors.
The official integrated flow uses `ncverilog tb.v +access+r` and is C's job.

## Server synthesis (authoritative for area/timing/GLS)

Synthesis must run on `PDSD_server`, not locally. The server is CentOS + **tcsh**.
VPN must be up. Verified access:

```sh
ssh -T PDSD_server 'source /usr/cad/lib/.tcshrc >& /dev/null; which dc_shell'
# /usr/cad/synopsys/synthesis/cur/amd64/syn/bin/dc_shell
```

Server notes live in:

- `~/PDSD_server/README.md` — SSH/banner/tcsh/rsync details.
- `~/PDSD_server/HW3_root/AGENTS.md` — verified DC headless flow, SDF/GLS notes,
  server path conventions.

Working copy convention (create it once with rsync; the server has no GitHub key):

```sh
rsync -av --exclude .git --exclude 'SYN/report/*' --exclude 'SYN/output/*' \
    -e ~/PDSD_server/ssh-banner-filter.sh \
    ./ PDSD_server:~/PDSD_final_-/
```

Run DC from the server copy with the official setup/SDC/toolchain:

```sh
ssh -T PDSD_server 'source /usr/cad/lib/.tcshrc >& /dev/null; \
  cd ~/PDSD_final_-/SYN; dc_shell -f DC_syn.tcl >& dc.log'
```

- `dc_shell` and `ncverilog` are **not** on `PATH` until
  `source /usr/cad/lib/.tcshrc` is executed.
- In tcsh, do **not** write `2>&1` or `2>/dev/null` inside a remote command;
  tcsh reports `Ambiguous output redirect`. Use `>&` or pipe a bash script.
- The official `DC_syn.tcl` reads only the top file. C owns integration and must
  make sure submodules are included without double compilation.
- Area signoff is `SYN/report/area.log`; timing is `SYN/report/timing.log`.
  Local `yosys`/estimate numbers are not a substitute.
- Do not copy GitHub credentials to the server. Push from the local repo.

## Verification expectations

- Unit TBs are self-checking and print `PASS`/`FAIL` plus a check count.
- A's directed cases cover: black/white/pure RGB, truncation boundary, flat
  windows, vertical/horizontal edges, impulse, `Gx/Gy = ±128` vs `±129`,
  maximum `±1020`, and invalid `i_valid` cycles.
- Integration must pass `pat1`–`pat4` and hidden patterns in raster order, with
  exactly 16384 `o_valid` outputs per frame and edges only 0 or 255.
- Do not commit `*.vcd`, `*.fsdb`, `*.sdf.X`, `INCA_libs/`, `worklib/`, DC
  reports/netlists, or other generated artifacts.

## Git rules

- Work on your member branch; pull `main` with rebase before pushing.
- Commit messages: `feat(rgb2gray): ...`, `fix(sobel): ...`, `docs(a): ...`.
- Open a PR into `main`. Do not delete the member branch; reuse it.
- Never `git push --force` to `main`. `--force-with-lease` only on your own
  branch, and only after confirming nobody else uses it.

## Convention gate

Run these before every push; CI runs the same two scripts on every PR:

```sh
./scripts/check_conventions.sh        # changed files only, vs origin/main
./scripts/run_unit_tests.sh           # five self-checking unit TBs
```

`check_conventions.sh` fails on: leftover conflict markers, generated artifacts
in the diff, files over 20 MB, `module` name vs filename mismatch under `RTL/`,
and a top file that dropped an `` `include `` for an instantiated module.
Missing `Version:` / `Approach:` / `Selected:` headers are warnings only.

The PR template in `.github/pull_request_template.md` is mandatory reading:
the "測過什麼" table must be filled with real commands and dates, not
"應該可以". Background and the 2026-12-07 incident are in
`docs/Agent_Conventions.md`.

