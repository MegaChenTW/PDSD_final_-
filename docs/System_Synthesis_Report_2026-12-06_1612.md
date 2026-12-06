# 系統合成報告 — window_generator 版本掃描

日期時間：2026-12-06 16:12
分支：`main`
用途：比較 C 的不同 window_generator 版本在整體電路上的面積與速度。
注意：這是**臨時整合 top**，不是正式繳交 top。

## 命名規範

- 選定版本：`<module>.v`，檔案開頭標 `Version: v1`。
- 其他版本：`<module>_v<number>.v`，例如 `rgb_to_gray_v2.v`、
  `window_generator_v7_5.v`。
- 檔名必須和 module name 一致，不使用 `pipe3`、`windows_generator` 這類額外字串。
- 每個 RTL 檔開頭都要寫 `Version`、`Approach`、`Selected` 與 latency/PPA。

A 的選定版本是 **`rgb_to_gray.v` / `sobel.v` v1**：在 10 ns / 20 ns 約束下
面積最小（2415 / 2746），所以不需要用較大的 pipeline 版本。

## 合成設定

- Server：`PDSD_server`，DC `S-2021.06-SP2`
- Library：tsmc13 `slow.db` + `dw_foundation.sldb`
- Setup：官方 `Documentation/edge_detection_engine/SYN/.synopsys_dc.setup`
- SDC：官方 edge-detection SDC，clock 改為 **10 ns**
  - input delay 0、output delay 0.5、uncertainty 0.1、clock latency 0.5
- Flow：`compile -map_effort high -area_effort high`，再一次 `-inc`，
  然後 `report_area` / `report_timing` / `report_qor`

## 參與掃描的版本

同一個 temporary top：

```text
rgb_to_gray -> window_generator u_w1
            -> mean_filter / median_filter
            -> mode MUX
            -> window_generator u_w2
            -> sobel
```

A/B 使用目前 feature work 的版本（`main` 上仍是 skeleton）：

- A：v1 base `rgb_to_gray.v` + `sobel.v`
- B：1-cycle 的 10 ns pipeline estimate（不是 B 最終 RTL）
- C：每次替換其中一個 window 版本，兩個 instance 都用同一版

| Run | Window RTL |
|---|---|
| `v4_5` | `RTL/window_generator.v`（V4.5 base） |
| `v7_5` | `RTL/window_generator_v7_5.v` |
| `v7_6` | `RTL/window_generator_v7_6.v` |
| `v8_8` | `RTL/window_generator_v8_8.v` |

## 10 ns 結果

| 版本 | Total cell area | Cells | Arrival | Slack | 結果 |
|---|---:|---:|---:|---:|---|
| `v4_5` | 132,483.77 | 6,336 | 8.74 ns | +1.41 ns | MET |
| `v7_5` | **106,528.83** | 7,135 | 7.95 ns | 0.00 ns | MET |
| `v7_6` | 108,579.29 | 7,429 | **7.07 ns** | 0.00 ns | MET |
| `v8_8` | 131,358.39 | 8,435 | 10.23 ns | **−0.33 ns** | **VIOLATED** |

面積是 DC `report_area` 的 total cell area，不含 interconnect。

## Critical path

### v4_5

```text
u_mean/sum_q_reg[2] -> u_w2/delay_line_reg[1][7]
8.74 ns，slack +1.41 ns
```

這是 B mean filter 經過 mode MUX 進入第二個 window input register 的路徑，
代表 filter → window2 邊界不是單純的 module 內部路徑。

### v7_5 / v7_6

worst path 在 `u_w1` 的 interleaved latch chain：

- v7_5：`gen_stage[14] -> gen_stage[15]`，7.95 ns，slack 0.00
- v7_6：`gen_stage[6] -> gen_stage[7]`，7.07 ns，slack 0.00

這兩個版本使用 level-sensitive latch 與 time borrowing；slack 0.00 是
「剛好借完」，不是還有 0 ns 的設計餘量。

### v8_8

```text
u_w2/gen_stage[9] -> edge_x[7]
10.23 ns，slack −0.33 ns
```

在 10 ns 下不會過。

## 結論

- **面積最小：`v7_5`**，比 `v4_5` 少約 19.6%，但 slack 0.00。
- **速度最快：`v7_6`**，arrival 7.07 ns；面積只比 `v7_5` 多約 2%。
- **最保守：`v4_5`**，唯一有 +1.41 ns slack，但面積最大。
- **`v8_8` 先排除**：10 ns 不過，面積也沒有優勢。

若以 `Area × simulation time` 評分，在同樣 10 ns 下 `v7_5` 最有利；若需要
較安全的 timing margin，選 `v4_5`；`v7_6` 是速度與面積的中間選項。

兩個 window instance 是總面積的主要來源；A+B 的算術面積相對小很多，真正
影響總面積的是 window 的儲存結構。

## 限制

- A/B 在 `main` 還是 skeleton；這次使用 feature work 的 RTL，因此是
  整合估算，不是最終繳交結果。
- B 是 1-cycle 的 10 ns pipeline estimate，不是 B 的最終版本。
- 臨時 top 沒有經過 C 的最終 valid/reset 整合 review。
- v7_5 / v7_6 / v8_8 使用 latch；0.00 slack 是 time borrowing，不是 margin。
- 這輪沒有跑 full-chip gate-level simulation。

## 重現方式

```sh
A_DIR=/path/to/a B_DIR=/path/to/b CLK_NS=10 \
  ./SYN/system_sweep/run_sweep.sh
```

腳本：`SYN/system_sweep/run_sweep.sh`
CSV：`SYN/system_sweep/results.csv`
使用說明：`SYN/system_sweep/README.md`

## 下一步

1. 等 A/B 的最終 RTL 進 `main` 後，用同一支腳本重跑一次。
2. 先用 `v7_5` / `v7_6` 跑 8 ns、7 ns 的 period sweep，確認面積×時間最佳點。
3. 選定版本後再跑 full-chip GLS，特別是 filter → window2 的 register 邊界。
