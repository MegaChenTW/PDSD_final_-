# FINAL_WG_COMPARISON — DFF 與 Latch 送測候選

- [FINAL_DFF_V4_5.md](FINAL_DFF_V4_5.md) 說明 258 級 Delay Line、九個固定 tap、FSM，以及從 V1 到 V4.5 的設計取捨。
- [FINAL_LATCH_V7_6.md](FINAL_LATCH_V7_6.md) 從 latch 基礎、縮小版 phase 範例講到正式 33-lane RTL、借時、setup／hold 與 6.5 ns 選擇。

## 兩版比較

| 指標 | FINAL_DFF | FINAL_LATCH |
|---|---|---|
| WG1／WG2、A、Top | 雙 V4.5、pipe3、Registered Top | 雙 V7.6、base、Registered Top |
| WG 架構 | 258 級 DFF delay line；固定 tap；72-bit window 正緣暫存 | 33 lanes × 8 stages 的低相位 latch；phase 選取；72-bit horizontal DFF 與邊界旗標 |
| 單顆 WG 映射 storage cells | 2,162 DFF、0 latch | 108 DFF、2,112 TLATX1 |
| 單顆 WG Area | 56,365.56（20 ns slow 歷史單元測量） | 44,290.26（10 ns slow 歷史單元測量） |
| 正式全晶片 Area | 134,415.41 | **105,126.78** |
| 正式 Clock Period | **6.0 ns** | **6.5 ns** |
| 正式 Setup Slack，DC 原始報告 | **+0.17 ns MET** | **0.00 ns MET，`Slack > 0` 待助教確認** |
| 獨立 Fast Hold 診斷 | +0.1469 ns（6 ns 探索中的對應映射） | +0.1375 ns（既有 6.5 ns DDC） |
| 獨立 latch 診斷 | 不適用 | 最小剩餘借時 **1.4554 ns**；Latch-to-DFF setup **+0.2765 ns** |
| 四圖 GLS cycles | 66,616 | 66,592 |
| 四圖 GLS time | 399,696 ns | 432,848 ns |
| Cost，Area × 四圖 GLS time | 53,725,301,886.429888 | **45,503,914,486.130464** |
| 官方 RTL／SDF GLS | 4/4、4/4，GLS 0 timing violations | 4/4、4/4，GLS 0 timing violations |
| 自建 RTL／SDF GLS | 6/6、6/6，GLS 0 timing violations | 6/6、6/6，GLS 0 timing violations |

單顆面積列是兩份**不同週期**的歷史報告，保留各自的量測條件。全晶片面積包含兩顆 WG、A、B 及 Registered Top，所以差額也反映 A profile。兩份正式全晶片結果使用[助教原始 Tcl](../Documentation/edge_detection_engine/SYN/DC_syn.tcl) 與[原始 SDC](../Documentation/edge_detection_engine/SYN/edge_detection_engine.sdc)，SDC 只改週期。Fast Hold 與 Borrowing 為額外分析，另列來源，正式 Cost 使用助教四圖模擬。

官方 GLS 四圖各驗 16,384 筆。自建 directed／random 共六個完整幀，每種 RTL／GLS 執行各比對 98,304 筆，另用中途 reset 測恢復。測試涵蓋零補邊、兩種 Mode、Sobel 閾值、順序、像素數及 Valid。

## 選擇原則

- **若助教接受 latch time borrowing 下的 `0.00 ns MET`，可考慮 FINAL_LATCH。** 它的正式 Cost 比 FINAL_DFF 低 **15.30%**，且 6.5 ns 的 Latch-to-DFF setup 比 6.0 ns 多 0.25 ns。透明區間、phase 控制與佈局後時序需要較多檢查。
- **若助教嚴格要求正 Setup Slack，優先採用 FINAL_DFF。** V4.5 的正緣 register 與固定 tap 比較容易分析，官方報告有 +0.17 ns。代價是全晶片面積較大。
- **目前兩套均保留。** 證據是 pre-layout STA／SDF GLS 與有限測資，Hidden TB 及 post-layout corner 仍有待驗證。

### V5.1 Register Reuse

V5.1 將 delay line 延長一級像素，從更新後的 tap 取得與 V4.5 相同的資料，再以四個同步邊界旗標做組合補零。它省去獨立的 72-bit window 資料輸出暫存。用同一 6 ns 正式流程驗證雙 V5.1，官方與自建 RTL／GLS 均通過，Cost 低 1.95%。全晶片 critical path 改為 WG1 的邊界旗標到 Median，setup 為 +0.12 ns。V4.5 的官方 +0.17 ns 裕量較大，因此保留為 FINAL_DFF，V5.1 作低 Cost 備援。

## 證據索引

以下是專案工作區與工作站留存的原始實驗位置。報告、波形與網表保存在原實驗目錄。表中 Member C 工作區路徑以 `Member_C_Window_Generator/` 為起點。

| 文件中的資料 | 原始證據 |
|---|---|
| RTL 與章節標題 | [V4.5](../RTL/window_generator.v)、[V7.6](../RTL/window_generator_v7_6.v)。兩份正式整合 RTL 分別在對應 `FINAL_DFF/RTL/edge_detection_engine.v` 與 `FINAL_LATCH/RTL/edge_detection_engine.v` |
| 正式 6 ns、6.5 ns 的面積、時序、Cost 和測試 | `Runs/Final_Candidates_2026-12-07/final_results.json`、`FINAL_CANDIDATES_ZH.md`。同目錄的 `FINAL_DFF/`、`FINAL_LATCH/` 各有 `SYN/report/{area.log,timing.log,edge_detection_engine_syn.qor}`、`SIM/gls.log`、`SIM_RTL/rtl.log` 及 `EXTRA_RTL/extra.log`、`EXTRA_GLS/extra.log` |
| 共同 Golden 與 Valid/Reset 測試 | 同一正式目錄的 `generate_patterns.py`、`tb_extra.v` 和 `verified_vectors/threshold_coverage.csv`；助教原始[官方 TB](../Documentation/edge_detection_engine/SIM/tb.v) |
| 6.0／6.5 ns Latch 借時、Latch-to-DFF、Fast Hold | `Runs/Final_Candidates_2026-12-07/Latch_6ns_vs_6p5ns/REPORT.md`、`comparison.json`、兩個 `STA/report/` 內的 `latch_borrow.log`、`latch_downstream.log`、`tb_hold.log` |
| 4.75 ns 探索與 DFF 6 ns 的額外 Fast Hold | `Runs/Full_Chip_Cost_2026-12-07/REPORT.md`、`full_chip_cost_results.csv`；四位小數來源 `evidence/precision_uncertainty/45_45_pipe3_6ns/nominal_hold.log` |
| V1～V4.5 的歷史改版 | `RTL/V7_area_opt/comparison.md` 的 20 ns 表與工作站 `Member_C_Window_Generator/RTL/V4_control_opt/V4_5/v1_to_v4_5_comparison.md` |
| V4.5 單元報告、V5.1 Register Reuse／6 ns 比較 | `Runs/Historical_DFF_2026-12-07/REPORT.md`、`full_chip_results.json`、`History/V4.5_20ns/v4_5_{area,timing,reference}.rpt`、`History/V5.1_20ns/v5_1_{area,timing,reference}.rpt` |
| Circular、V7.5、V7.6 單顆架構與 area | `RTL/V8_area_opt/study.md`、`RTL/V7_area_opt/comparison.md` 與 `RTL/V7_area_opt/reports/v7_6/v7_6_{area,timing,reference}.rpt` |

正式實驗的工作站目錄為 `final_candidates_2026-12-07.mI8y8LfE`，V5.1 回查目錄為 `historical_dff_2026-12-07.WT5YPExp`。兩者皆在工作站的 Member C 專案目錄。
