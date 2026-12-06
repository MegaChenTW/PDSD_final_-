# Discuss with GPT — full-top 10 ns sweep

Date: 2026-12-07  
Target: **10 ns** whole-system synthesis  
Scope: full top (A + B + C) with the current `main` RTL  
Data: `SYN/system_sweep/full_sweep_10ns.csv`

## 1. Context

The current top is:

```text
rgb_to_gray -> window_generator u_w1
            -> mean_filter / median_filter
            -> mode MUX
            -> window_generator u_w2
            -> sobel
```

- A: `rgb_to_gray` / `sobel` v1 selected (0-cycle).
- B: current `mean_filter.v` / `median_filter.v` on `main`.
- C: four window variants, instantiated twice:
  - `v4_5` = `RTL/window_generator.v`
  - `v7_5` = `RTL/window_generator_v7_5.v`
  - `v7_6` = `RTL/window_generator_v7_6.v`
  - `v8_8` = `RTL/window_generator_v8_8.v`
- A profiles:
  - `base` = RGB v1 + Sobel v1
  - `pipe3` = RGB v2 + Sobel v3
  - `pipe4` = RGB v3 + Sobel v4
  - `mix` = RGB v2 + Sobel v4

Synthesis: DC `S-2021.06-SP2`, tsmc13 `slow.db`, official setup/SDC, 10 ns
constraint, `compile -map_effort high -area_effort high`.

## 2. Results

| Window | A profile | Area | Cells | Arrival | Slack | Status |
|---|---|---:|---:|---:|---:|---|
| v4_5 | base | 128,070.53 | 5,824 | 8.14 | +1.76 | MET |
| v4_5 | pipe3 | 133,719.48 | 6,036 | 5.94 | +4.14 | MET |
| v4_5 | pipe4 | 135,221.68 | 6,095 | 6.52 | +3.65 | MET |
| v4_5 | mix | 134,468.03 | 6,060 | 5.94 | +4.14 | MET |
| v7_5 | base | **102,108.80** | 6,622 | 7.95 | 0.00 | MET |
| v7_5 | pipe3 | 107,766.23 | 6,835 | 7.95 | 0.00 | MET |
| v7_5 | pipe4 | 109,261.64 | 6,893 | 7.95 | 0.00 | MET |
| v7_5 | mix | 108,514.79 | 6,859 | 7.95 | 0.00 | MET |
| v7_6 | base | 104,159.26 | 6,916 | **7.07** | 0.00 | MET |
| v7_6 | pipe3 | 109,816.69 | 7,129 | 7.07 | 0.00 | MET |
| v7_6 | pipe4 | 111,312.10 | 7,187 | 7.07 | 0.00 | MET |
| v7_6 | mix | 110,565.24 | 7,153 | 7.07 | 0.00 | MET |
| v8_8 | base | 130,767.70 | 7,856 | 10.44 | **−0.54** | **VIOLATED** |
| v8_8 | pipe3 | 113,915.91 | 7,369 | 7.48 | 0.00 | MET |
| v8_8 | pipe4 | 115,346.82 | 7,456 | 7.48 | 0.00 | MET |
| v8_8 | mix | 114,397.97 | 7,402 | 7.48 | 0.00 | MET |

## 3. What stands out

1. **Smallest area: `v7_5/base` (102.1k), 7.95 ns, slack 0.00.**
   - About 20% smaller than `v4_5/base` (128.1k).
   - Critical path is inside `u_w1`'s interleaved latch chain, not A or B.
   - Slack 0.00 is **latch time borrowing**, not real margin.

2. **Fastest arrival: `v7_6/base` (7.07 ns), area 104.2k, slack 0.00.**
   - Only ~2k larger than v7_5, but 0.88 ns faster.
   - Again the critical path is the `u_w1` latch chain.

3. **A pipeline does not help v7_5/v7_6 at all.**
   - Their window latch path is the bottleneck; adding A pipeline only adds
     5–7k area.
   - This is important: do not select a pipeline A profile just because it is
     "faster" in isolation.

4. **v4_5 is the only version with real positive margin.**
   - `v4_5/base`: 128.1k, 8.14 ns, +1.76 ns.
   - `v4_5/pipe3`: 133.7k, 5.94 ns, +4.14 ns; critical path becomes
     `u_w1/w7_reg -> u_median/min_high_q_reg`, i.e. B's median becomes visible.
   - `v4_5/pipe4`: 135.2k, 6.52 ns; critical path is A gray's partial-sum stage.

5. **v8_8 is interesting but risky.**
   - `v8_8/base` fails at 10 ns (10.44 ns, −0.54).
   - `v8_8/pipe3` meets at 7.48 ns with 113.9k area; this is smaller than
     v4_5/base and meets 10 ns.
   - But the critical path is still a `u_w2` latch chain and slack is 0.00.

6. **RTL sanity**
   - `v4_5/base` official pat1–pat4 RTL and 20 ns GLS already PASS.
   - `v7_5/base` and `v7_6/base` also pass pat1–pat4 RTL at 20 ns (4/4).
   - This sweep is synthesis-only; the v7/v8 variants have not all been
     top-level GLS-tested.

## 4. Questions for your agent

Please review this as an architecture/signoff reviewer:

1. **Latch time borrowing:** v7_5/v7_6/v8_8-pipe3 all show slack 0.00 because
   the window uses level-sensitive latches. Is that acceptable for 10 ns
   signoff, or should we treat only `v4_5` (+1.76 ns) as safe? What should C
   provide to make the latch timing trustworthy (constraints, GLS, etc.)?

2. **Area vs margin:** v7_5/base is 102.1k vs v4_5/base 128.1k (20% saving),
   but v7_5 has 0.00 slack. For the course score (`Area × time`), is it worth
   taking the latch-risk version, or should we keep v4_5/base for margin?

3. **v8_8/pipe3:** 113.9k, 7.48 ns, 0.00 slack, meets 10 ns. It is smaller than
   v4_5/base and faster. Is this a better compromise than v7_5/base, or is
   v8_8's base failure a red flag?

4. **A selection:** A v1 is already selected and is the smallest. The sweep
   confirms A pipeline only helps when the critical path is A/w2→edge
   (`v4_5`, `v8_8`), not when the window latch is critical. Should we keep A
   v1 for the final submission, and keep v2/v3 only as 3 ns backups?

5. **10 ns GLS:** the official TB samples at negedge; at 10 ns that is 5 ns
   after posedge, but the SDF path is 8.14 ns, so official GLS shows false
   mismatches. We have 20 ns GLS 4/4 PASS. Do we:
   - stay at 20 ns for official GLS, or
   - change the GLS TB sampling (if allowed), or
   - use a separate 10 ns GLS TB for internal signoff?

6. **Next experiments:** should we run an 8 ns sweep of the shortlist
   (`v7_5/base`, `v7_6/base`, `v8_8/pipe3`, `v4_5/pipe3`), or first ask C to
   optimize the latch path? Which gives the best return?

## 5. My current recommendation (for discussion, not final)

- If C confirms latch timing is safe: **v7_5/base** is the area winner at 10 ns.
- If we want a real timing margin: **v4_5/base** (+1.76 ns) is the conservative
  choice; `v4_5/pipe3` gives +4.14 ns at +5.6k area.
- If we want a middle ground: **v8_8/pipe3** (113.9k, 7.48 ns) is smaller than
  v4_5 and faster, but still zero-margin latch logic.
- Do **not** add A pipeline to v7_5/v7_6; it only adds area.
- Before final selection, run top-level RTL/GLS on the chosen window variant
  and settle the 10 ns GLS TB sampling question.

## 6. Reproduce

```sh
./SYN/system_sweep/run_full_sweep.sh
# or override: CLK_NS=8 ./SYN/system_sweep/run_full_sweep.sh
```

Raw CSV: `SYN/system_sweep/full_sweep_10ns.csv`  
Script: `SYN/system_sweep/run_full_sweep.sh`

## 7. Raw critical paths

- v4_5/base: `u_w2/w6_reg[1] -> edge_x[0]` (8.14 ns)
- v4_5/pipe3: `u_w1/w7_reg[3] -> u_median/min_high_q_reg[0]` (5.94 ns)
- v4_5/pipe4: `u_gray/p_b_s2_reg[2] -> u_gray/sum_s3_reg[15]` (6.52 ns)
- v7_5/*: `u_w1/.../gen_stage[14] -> gen_stage[15]` (7.95 ns)
- v7_6/*: `u_w1/.../gen_stage[6] -> gen_stage[7]` (7.07 ns)
- v8_8/base: `u_w2/.../gen_stage[9] -> edge_x[6]` (10.44 ns)
- v8_8/pipe3: `u_w2/.../gen_stage[8] -> gen_stage[9]` (7.48 ns)
