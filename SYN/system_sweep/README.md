# System synthesis sweep

Temporary integration harness for comparing C's window-generator variants at
the whole-system level.

## Why A_DIR / B_DIR are required

`main` currently contains skeletons for A (`rgb_to_gray`, `sobel`) and B
(`mean_filter`, `median_filter`). The sweep must use implemented RTL, so the
script requires:

```sh
A_DIR=/path/to/implemented/a B_DIR=/path/to/implemented/b \
  ./SYN/system_sweep/run_sweep.sh
```

`A_DIR` must contain `rgb_to_gray.v` and `sobel.v`.
`B_DIR` must contain `mean_filter.v` and `median_filter.v`.
The first exploratory report used a 1-cycle pipeline estimate for B; point
`B_DIR` at the final B RTL for production runs.

## Variants

The script runs:

- `v4_5`: `RTL/window_generator.v`
- `v7_5`: `RTL/window_generator_v7_5.v`
- `v7_6`: `RTL/window_generator_v7_6.v`
- `v8_8`: `RTL/window_generator_v8_8.v`

Each run copies `SYN/system_sweep/total_top.v` as the top, the selected window
file as `window_generator.v`, and uses the official DC setup + SDC with the
clock changed to `CLK_NS` (default 10).

## Output

- `SYN/system_sweep/results.csv`
- per-variant reports under `REPORT_DIR` (default
  `/tmp/opencode/system_sweep_report/`)

The server working directories are `~/PDSD_total_sweep/<variant>` and can be
removed after the run.

## Notes

- The top is a temporary sweep wrapper, not the official submission top.
- The 0.00 slack of v7_5/v7_6 comes from latch time borrowing; do not read it
  as extra margin.
- No GLS is done by this script.

## Full-top 10 ns sweep

`run_full_sweep.sh` runs the complete top with the current B RTL and a matrix of
C window variants × A profiles:

| A profile | rgb_to_gray | sobel |
|---|---|---|
| `base` | `rgb_to_gray.v` v1 | `sobel.v` v1 |
| `pipe3` | `rgb_to_gray_v2.v` | `sobel_v3.v` |
| `pipe4` | `rgb_to_gray_v3.v` | `sobel_v4.v` |
| `mix` | `rgb_to_gray_v2.v` | `sobel_v4.v` |

C variants: `v4_5`, `v7_5`, `v7_6`, `v8_8`.

```sh
./SYN/system_sweep/run_full_sweep.sh
# or: CLK_NS=8 ./SYN/system_sweep/run_full_sweep.sh
```

Output: `SYN/system_sweep/full_sweep_10ns.csv`, plus per-run logs under
`/tmp/opencode/full_sweep_report/`. This is synthesis-only; it does not run GLS.
