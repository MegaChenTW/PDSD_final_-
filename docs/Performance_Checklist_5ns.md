# Performance Checklist — DC 5 ns 全模組掃描

日期：2026-12-11
範圍：`RTL/` 下全部可合成 `.v`（14 個），加上 full chip 的階層分解
目的：找出 full chip 在 5 ns 約束下，面積與 critical path 該往哪裡優化

> 這份是 **5 ns 專用的掃描報告**，不是取代 root 的
> [`PERFORMANCE_CHECKLIST.md`](../PERFORMANCE_CHECKLIST.md)（那是 20 ns／10 ns 的
> 模組快照與繳交用數據）。兩者量測條件不同，數字不要混用。

## 1. 結論摘要

| 問題 | 答案 |
|---|---|
| Full chip 5 ns 面積（V4.5 配置） | **129,988.59**，6,113 cells |
| 面積被誰吃掉 | 兩顆 `window_generator` 合計 **112,797.33（86.8%）**，其中 98% 是暫存器 |
| A＋B 合計 | 16,867.07（13.0%），其中 A 只有 6,665.69（5.1%） |
| 5 ns critical path（V4.5 配置） | `u_w1/w6_reg[3]` → `u_median/max_low_q_reg[0]`，5.12 ns |
| 該先動哪裡 | ① 兩顆 WG 換 V7.6（現成，−16.5%、5 ns 仍 MET）② median 排序網路（要再往下才需要）③ 最後才是 A |

換句話說：**5 ns 下把 A 的 pipeline 加大是錯的方向**（面積變大、路徑也不是它），
真正的槓桿在 window generator 的儲存方式，以及 WG 輸出到 median 的那一段組合邏輯。

## 2. 量測方式

- Server：`PDSD_server`（`~/PDSD_perf5`），DC `S-2021.06-SP2`
- Library：tsmc13 `slow.db` + `dw_foundation.sldb`，官方
  `Documentation/edge_detection_engine/SYN/.synopsys_dc.setup`
- Flow：`compile -map_effort high -area_effort high`，再一次 `-inc`
- 報告來源：`report_area`、`report_timing`、`report_qor`、`report_area -hierarchy`
- 每個 module 一個獨立 stage；top 從 `SYN/` 目錄讀 `../RTL/edge_detection_engine.v`，
  讓 `` `include `` 的路徑與官方 flow 一致

統一約束（與官方 SDC 相同，只把 port 清單換成 `all_inputs`／`all_outputs`，因為
每個模組的 port 不同）：

```tcl
create_clock -period 5.0 [get_ports clk]
set_dont_touch_network [get_clocks clk]
set_clock_uncertainty 0.1 [get_clocks clk]
set_clock_latency     0.5 [get_clocks clk]
set in_ports [remove_from_collection [all_inputs] [get_ports clk]]
set_input_delay  0   -clock clk $in_ports
set_output_delay 0.5 -clock clk [all_outputs]
set_load  0.2 [all_outputs]
set_drive 1   $in_ports
set_operating_conditions -max_library slow -max slow
set_max_fanout 20 [all_inputs]
```

`data arrival time` 含 clock latency（0.5 ns）與 uncertainty，所以 arrival 可能略大於
5.0；判斷是否收斂請看 slack。

排除項目：`Unit_Test/*.v`（testbench，不可合成）、`Documentation/` 的官方範本。
`SYN/system_sweep/total_top.v` 是掃描用的臨時 top，功能與
`RTL/edge_detection_engine.v` 重複，不另外量。

Full-chip 的 variant 比較是用同一份 top，只把 `RTL/window_generator.v` 換成
`window_generator_v7_5.v`／`_v7_6.v`：三個檔案的 module 名稱都是
`window_generator`，所以 top 的 `` `include `` 不必改。

## 3. 模組層級結果（5 ns, slow）

| Module | Total area | Cells | Comb | Noncomb | Arrival (ns) | Slack (ns) |
|---|---:|---:|---:|---:|---:|---:|
| `edge_detection_engine`（top） | 129,988.59 | 6113 | 16,439.32 | 113,549.27 | 5.12 | +0.00 MET |
| `window_generator`（V4.5） | 56,985.11 | 2390 | 1,476.74 | 55,508.38 | 2.58 | +2.61 MET |
| `window_generator_v7_5` | 63,352.06 | 2783 | 4,367.41 | 58,984.65 | 4.95 | −0.08 VIOLATED |
| `window_generator_v7_6` | 47,623.95 | 2862 | 6,560.45 | 41,063.50 | 3.16 | −0.02 VIOLATED |
| `window_generator_v8_8` | 63,537.08 | 3009 | 6,529.90 | 57,007.18 | 4.05 | −0.10 VIOLATED |
| `rgb_to_gray`（v1） | 3,065.50 | 343 | 3,065.50 | 0.00 | 4.86 | +0.04 MET |
| `rgb_to_gray_v2` | 5,243.27 | 300 | 2,588.54 | 2,654.73 | 5.17 | +0.04 MET |
| `rgb_to_gray_v3` | 5,976.55 | 315 | 2,815.99 | 3,160.56 | 5.16 | +0.01 MET |
| `sobel`（v1） | 3,893.84 | 330 | 3,893.84 | 0.00 | 4.90 | +0.00 MET |
| `sobel_v2` | 4,818.92 | 284 | 2,832.96 | 1,985.96 | 5.20 | +0.02 MET |
| `sobel_v3` | 5,825.48 | 310 | 2,826.17 | 2,999.31 | 4.88 | +0.24 MET |
| `sobel_v4` | 6,574.03 | 334 | 2,832.96 | 3,741.07 | 4.52 | +0.65 MET |
| `mean_filter` | 4,805.34 | 367 | 3,204.69 | 1,600.65 | 5.08 | +0.05 MET |
| `median_filter` | 5,463.93 | 606 | 4,313.09 | 1,150.84 | 4.98 | +0.10 MET |

模組層級的 critical path 起點／終點：

| Module | Startpoint | Endpoint |
|---|---|---|
| `rgb_to_gray` | `rgb_in[1]`（input port） | `gray_out[4]` |
| `rgb_to_gray_v2` | `p_b_s2_reg[2]` | `sum_s3_reg[15]` |
| `sobel` | `w2[0]`（input port） | `edge_x[3]` |
| `mean_filter` | `biased_sum_q_reg[1]` | `times7_q_reg[13]` |
| `median_filter` | `w4[3]`（input port） | `min_high_q_reg[0]` |
| `window_generator`（V4.5） | `col_reg[2]` | `col_reg[0]` |
| `window_generator_v7_6` | `gen_lane[19].gen_stage[0].stored_reg` | `gen_lane[19].gen_stage[1].stored_reg` |

注意 V4.5 的 2.58 ns 是 **counter 的 carry chain**（`col_reg` 對 `col_reg`），不是
資料路徑；資料路徑（tap → 輸出暫存器）在 top 裡才是 5.12 ns 那條。

## 4. Full chip 階層分解（5 ns, V4.5 ×2）

`report_area -hierarchy` 的結果：

| Hierarchy | Absolute total | 佔比 | Comb | Noncomb |
|---|---:|---:|---:|---:|
| `edge_detection_engine` | 129,988.59 | 100.0% | 16,439.32 | 113,549.27 |
| └ `u_w1`（window 1） | 56,368.96 | **43.4%** | 580.51 | 55,443.87 |
| └ `u_w2`（window 2） | 56,428.37 | **43.4%** | 580.51 | 55,503.28 |
| └ `u_median` | 5,472.42 | 4.2% | 4,403.06 | 1,069.36 |
| └ `u_mean` | 4,728.96 | 3.6% | 3,204.69 | 1,600.65 |
| └ `u_sobel` | 3,926.09 | 3.0% | 3,926.09 | 0.00 |
| └ `u_gray` | 2,739.60 | 2.1% | 2,739.60 | 0.00 |
| └ top glue | 324.20 | 0.2% | 324.20 | 0.00 |

- 兩個 WG 相加 112,797.33，佔 **86.8%**；其中非組合（正反器／latch）佔 110,947，
  也就是說全晶片 **87.4% 的面積是 storage**。
- `buf/inv` 只有 1,637.99（1.3%），沒有異常的緩衝爆炸。
- top 內的 `u_w1`/`u_w2` 比各自獨立合成（56,985）略小，是跨模組最佳化與共用
  buffer 的結果，差距 <1%。

## 5. 5 ns critical path（top 10 條）

| # | Arrival | Slack | Startpoint | Endpoint |
|---:|---:|---:|---|---|
| 1–8 | 5.12 | +0.00 | `u_w1/w6_reg[3]` | `u_median/max_low_q_reg[0..7]` |
| 9 | 4.89 | +0.01 | `u_w2/w2_reg[0]` | `edge_x[2]` |
| 10 | 5.11 | +0.02 | `rgb_in[3]` | `u_w1/delay_line_reg[1][7]` |

解讀：

- 最慢的八條全部是 **WG1 的 tap 輸出 → median 的排序網路**（`max_low_q` 暫存器）。
  這條路徑不經過 mode MUX，也不經過 A；MUX 在 mean／median 之後才選。
- 第 9 條（`u_w2/w2_reg[0]` → `edge_x[2]`）才是 20 ns 時的 critical path
  （`u_w2/w6_reg[1]` → `edge_x[0]`）。5 ns 時它退到第二名，因為 median 變慢了。
- 第 10 條是輸入端到 WG1 delay line，屬於 I/O 路徑，空間不大。

## 6. 分析：full chip 可以著重優化哪裡

### 6.1 Window generator 的儲存（最大槓桿，86.8%）

三種 WG 的 **full-chip** 5 ns 實測（A/B 固定 v1，兩顆 WG 同版本）：

| WG 版本 ×2 | Full-chip area | vs V4.5 | Cells | Arrival | Slack | Critical path |
|---|---:|---:|---:|---:|---:|---|
| V4.5（`window_generator.v`） | 129,988.59 | — | 6,113 | 5.12 | **+0.00 MET** | `u_w1/w6_reg[3]` → `u_median` |
| V7.6（`window_generator_v7_6.v`） | **108,587.77** | **−16.5%** | 7,254 | 4.58 | **+0.00 MET** | `u_w1/lane[23].stage[6]` → `stage[7]` |
| V7.5（`window_generator_v7_5.v`） | 144,832.35 | +11.4% | 7,327 | 3.74 | **−0.09 VIOLATED** | `u_w2/lane[12].stage[4]` → `stage[5]` |

三次 DC 都收斂在 slack 0.00（或失敗），所以 **arrival 不能拿來比速度**，只能看 slack
是否 ≥ 0；arrival 只表示 DC 最後落在哪裡。

- **V7.6 是唯一同時「面積小、5 ns 仍 MET」的選項**：兩顆省 21,400.82（−16.5%）。
  代價是 slack 0.00、沒有工程餘裕，而且 latch 借時要靠 post-layout STA 確認。
  方向與 [`FINAL_WG_COMPARISON.md`](FINAL_WG_COMPARISON.md) 的 6.5 ns 結論一致。
- **V7.5 可以排除**：5 ns 下面積更大又 VIOLATED（−0.09）。
- 注意 module-level 與 top 的結論會相反：`window_generator_v7_6` 獨立合成是
  −0.02 VIOLATED，放進 top 卻是 +0.00 MET（跨模組最佳化與共用 buffer）。**比較
  variant 一定要看 top 的數字**，單顆只能當趨勢。
- 面積來源：V4.5 每顆 55,508 非組合 ≈ 2,064 bit × 26.9 area/bit（`DFFQX1` 25.46），
  想再往下只能減少每級要存的位元數（例如存差值）或換成 SRAM macro。

單顆模組的 5 ns 結果（與 top 對照用）：

| Variant | Area | vs V4.5 | 5 ns slack | 架構 |
|---|---:|---:|---:|---|
| V4.5 | 56,985.11 | — | +2.61 | 258 級 DFF delay line |
| V7.6 | 47,623.95 | **−16.4%** | −0.02 | 33 lanes × 8 級 low-phase latch |
| V7.5 | 63,352.06 | +11.2% | −0.08 | interleaved latch |
| V8.8 | 63,537.08 | +11.5% | −0.10 | interleaved latch |

### 6.2 WG 輸出到 median 的組合邏輯（5 ns 的真正瓶頸）

`u_median` 佔 5,472（4.2%），但它的 local comb 是 **4,403**，是全晶片最大的單一
組合邏輯塊（WG 每顆只有 580）。它同時坐在 critical path 上：

- 排序網路（`max_low_q` / `min_high_q`）一次要吃 9 個 8-bit tap。
- 若要 5 ns 以下，選項依序是：在 median 入口加一級暫存器（latency +1，要通知 C
  對 valid）、把 sorting network 拆成兩段、或改用 median-of-9 的部分排序
  （只需要第 5 大，不必全排序）。
- 這也是唯一「面積小但 timing 貴」的模組，投入報酬率比換 WG 架構高。

### 6.3 A 的 pipeline 版本（不要在 5 ns 用）

| Variant | Area | Arrival | Slack |
|---|---:|---:|---:|
| `rgb_to_gray` v1 | 3,065.50 | 4.86 | +0.04 |
| `rgb_to_gray_v2` | 5,243.27 | 5.17 | +0.04 |
| `rgb_to_gray_v3` | 5,976.55 | 5.16 | +0.01 |
| `sobel` v1 | 3,893.84 | 4.90 | +0.00 |
| `sobel_v2` | 4,818.92 | 5.20 | +0.02 |
| `sobel_v4` | 6,574.03 | 4.52 | +0.65 |

- 5 ns 下 v1 已經 MET（slack +0.04／+0.00），pipeline 版本只是多花
  2,178～2,911 的面積，而且不會讓全晶片變快——因為 critical path 不在 A。
- 只有在 3 ns 等級才需要 pipeline（見 root checklist 的 3 ns 表）。
- 若未來真的要壓到 4 ns 以下，先做 6.2，再回來看 A。

### 6.4 mean_filter

4,805（3.7%），arrival 5.08、slack +0.05。它的路徑是
`biased_sum_q_reg[1]` → `times7_q_reg[13]`，看起來是 `sum*1821>>14` 的乘法。
mode MUX 選 mean 時它也在路徑上，但目前不是最慢的。屬於「有空再修」等級。

## 7. 建議的下一步（依投資報酬率排序）

| 優先 | 動作 | 預期效果 | 風險 |
|---:|---|---|---|
| 1 | 兩顆 WG 換成 V7.6，並用 5.5 ns／6 ns 再掃一次確認 margin | 面積 −16.5%（−21,401） | latch 借時、post-layout corner |
| 2 | 把 median 的 sorting network 拆成兩段，或在 median 入口加一級暫存器 | 5 ns 下有機會多出 0.5–1 ns 餘裕 | latency +1 cycle，要通知 C 對 valid |
| 3 | median-of-9 改用部分排序（只取第 5 大） | 減少比較器層數與面積 | 需重跑 1M random 對 golden model |
| 4 | WG 改成存差值／較窄的 line buffer 表示 | 直接砍 storage 面積 | 需重新驗證 9 個 tap 的還原 |
| 5 | A 維持 v1，不動 | 0 | — |

## 8. 已知限制

- 這是 **pre-layout、無 wire load、只有 slow corner** 的合成結果；沒有 fast corner、
  沒有 hold 分析、沒有 post-layout STA。
- 5 ns 的 top slack 是 `+0.00 MET`，代表 DC 剛好收斂，沒有工程餘裕；實際 signoff
  建議用 4.5 ns 或 5.5 ns 再掃一次看趨勢。
- 模組層級用的是通用 port 約束（`all_inputs`／`all_outputs`），與官方 SDC 的 port
  清單不同；跨模組比較看趨勢即可，絕對值以 top 的階層報告為準。
- 沒有重跑 GLS。RTL 功能驗證仍是 `scripts/run_unit_tests.sh` 與官方 pat1–pat4。
- 原始 log 在 `PDSD_server:~/PDSD_perf5/SYN/report/`（`*_area.log`、`*_timing.log`、
  `top_area_hier.log`、`top_timing10.log`），本機副本不進版控。

## 9. 變更紀錄

| 日期 | 內容 |
|---|---|
| 2026-12-11 | 初版：14 個可合成 `.v` 的 5 ns 掃描、full chip 階層分解、10 條 worst path、優化建議 |
