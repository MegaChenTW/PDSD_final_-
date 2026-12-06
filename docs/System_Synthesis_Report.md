# System synthesis report — window-generator variant sweep

Date: 2026-12-06  
Branch: `main`  
Owner: integration sweep (temporary top, not the official final top)

## What was synthesized

The same total-integration top (`SYN/system_sweep/total_top.v`) was synthesized
with four C window-generator variants:

| Run | Window RTL |
|---|---|
| `v4_5` | `RTL/window_generator.v` (V4.5 baseline) |
| `v7_5` | `RTL/windows_generator_v7_5.v` |
| `v7_6` | `RTL/windows_generator_v7_6.v` |
| `v8_8` | `RTL/windows_generator_v8_8.v` |

A and B were taken from the current feature work because `main` still has their
skeleton files:

- A: `feat/a` base `rgb_to_gray` + `sobel`
- B: an assumed 10 ns pipeline (integration estimate; not B's final RTL);
  both filters are 1-cycle latency for this sweep
- C: the selected window file, instantiated twice

The top is a temporary wrapper: gray → window 1 → mean/median → mode MUX →
window 2 → Sobel. It is not the official top and is not intended for submission.

## Synthesis settings

- Server: `PDSD_server`, DC `S-2021.06-SP2`
- Library: tsmc13 `slow.db` + `dw_foundation.sldb`
- Setup: official
  `Documentation/edge_detection_engine/SYN/.synopsys_dc.setup`
- Constraint: official edge-detection SDC, clock changed to **10 ns**
  (input delay 0, output delay 0.5, clock uncertainty 0.1, clock latency 0.5)
- Flow: `compile -map_effort high -area_effort high`, then `-inc`, then
  `report_area`, `report_timing`, `report_qor`

## Results (10 ns)

| Variant | Total cell area | Cells | Arrival | Slack | Status |
|---|---:|---:|---:|---:|---|
| `v4_5` | 132,483.77 | 6,336 | 8.74 ns | +1.41 ns | MET |
| `v7_5` | **106,528.83** | 7,135 | 7.95 ns | 0.00 ns | MET |
| `v7_6` | 108,579.29 | 7,429 | **7.07 ns** | 0.00 ns | MET |
| `v8_8` | 131,358.39 | 8,435 | 10.23 ns | **−0.33 ns** | **VIOLATED** |

`report_area` total cell area; interconnect is not included.

## Critical paths

### v4_5

```text
u_mean/sum_q_reg[2] -> u_w2/delay_line_reg[1][7]
8.74 ns, slack +1.41 ns
```

This is the B mean-filter output crossing the mode MUX into window 2's input
register. It confirms that the filter-output-to-window-2 boundary is a real
system path, not just a module-level number.

### v7_5 / v7_6

The worst path is inside the first window generator's interleaved latch
structure:

- v7_5: `u_w1/.../gen_stage[14] -> gen_stage[15]`, 7.95 ns, slack 0.00
- v7_6: `u_w1/.../gen_stage[6] -> gen_stage[7]`, 7.07 ns, slack 0.00

These variants use level-sensitive latches and time borrowing, so a reported
slack of 0.00 means the path exactly consumes the borrowed time; there is no
extra margin. They are still MET at 10 ns, but need careful integration.

### v8_8

```text
u_w2/.../gen_stage[9] -> edge_x[7] (output port)
10.23 ns, slack -0.33 ns
```

It does not close at 10 ns with this top.

## Interpretation

- **Smallest area:** `v7_5` (106.5k), about 20% smaller than `v4_5`, but with
  zero timing margin.
- **Fastest arrival:** `v7_6` (7.07 ns), slightly larger area than `v7_5`.
- **Safest at 10 ns:** `v4_5` has +1.41 ns slack, but it is ~26k larger in area.
- **Reject for 10 ns:** `v8_8` is over the period and also larger than `v7_5` /
  `v7_6`.

For the score `Area × simulation time`, `v7_5` is attractive if the latch-based
timing can be signed off with margin. If the team wants a safer 10 ns closure,
`v4_5` is the conservative choice; `v7_6` is the speed-oriented middle ground.

The two window-generator instances dominate total area. A+B together are much
smaller; the main area lever is the window variant and its storage structure,
not the A/B arithmetic.

## Caveats

- A/B on `main` are still skeletons; this run used feature-work RTL, so the
  numbers are an integration estimate, not a submission result.
- B is an assumed 10 ns pipeline estimate, not B's final implementation.
- The top is a temporary wrapper and does not include final valid/reset
  integration review by C.
- v7_5/v7_6/v8_8 use latches; their 0.00 slack is time-borrowing, not margin.
- No gate-level simulation was run for this sweep.

## Reproduce

The sweep is scripted at `SYN/system_sweep/run_sweep.sh`; see
`SYN/system_sweep/README.md`. Point `A_DIR` and `B_DIR` at implemented A/B RTL,
then run:

```sh
A_DIR=/path/to/a B_DIR=/path/to/b CLK_NS=10 \
  ./SYN/system_sweep/run_sweep.sh
```

Results are written to `SYN/system_sweep/results.csv` and the per-variant logs
under `/tmp/opencode/system_sweep_report/` for the run used here.

## Next step

Before selecting a window variant, re-run the same sweep with B's final RTL and
then check the filter-output → window-2 input register boundary explicitly.
After that, repeat the winning variant at the intended clock (for example 8 ns
or 7 ns) and run GLS.
