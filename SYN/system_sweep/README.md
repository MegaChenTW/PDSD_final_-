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
- `v7_5`: `RTL/windows_generator_v7_5.v`
- `v7_6`: `RTL/windows_generator_v7_6.v`
- `v8_8`: `RTL/windows_generator_v8_8.v`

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
