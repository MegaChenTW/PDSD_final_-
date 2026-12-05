# Window Generator V4.2 實作與驗證

2026-12-05（台北時間）

## RTL 與測試平台

- 原始 V4.1 RTL 和 TB 分別備份為 `window_generator.v.v4_1.bak` 和 `tb_window_generator128x128.v.v4_1.bak`。
- 移除 `WINDOW_CNT_WIDTH`、`window_cnt` 和計數區塊。以 `is_bottom && is_right` 產生 `last_window`，在 `window_ready && last_window` 時離開 `S_FLUSH`。
- 座標只在 `window_ready && !last_window` 時更新。到最右欄時 col 歸零且 row 加一，其他情況 col 加一。
- 保留 V4.1 飽和步進計數器、V3.2 資料路徑、介面、Zero Padding 與連續輸入規格。TB 保留 11 個測項，更新 Netlist、SDF、版本與 FSDB 名稱。GLS 使用目錄內的 tsmc13.v，與原 TB 指向的模型逐位元相同。FSDB 路徑已更新，正式測試未開啟選用的波形輸出。

## 驗證

NC-Verilog 15.20-s039。RTL 與 GLS 均為 11 PASS、0 FAIL、0 errors，11 個測項均記錄首筆與 Flush Latency 為 130 cycles。GLS 使用 `+access+r +define+GLS +ncnowarn+CUVWSP +sdf_verbose`，保留 timing checks。RTL、GLS 和 SDF log 無 timing violation 或 Cadence warning/error/fatal 訊息。CUVWSP 依指定選項抑制。

| SDF 類型 | 已回標 / 總數 | 覆蓋率 |
| --- | ---: | ---: |
| Path delays | 2875 / 5704 | 50.40% |
| Timing checks | 8918 / 10108 | 88.23% |
| hold | 0 / 64 | 0.00% |
| width | 4395 / 4758 | 92.37% |
| setuphold | 4523 / 5286 | 85.57% |

NC-Verilog 回報 SDF annotation 成功。覆蓋率限制了 timing 結果可驗證的範圍，尤其是獨立 hold 檢查。

## 合成與 V4.1 基準比較

Design Compiler S-2021.06-SP2，沿用原 `.synopsys_dc.setup`、slow.db／fast.db、20 ns 時脈及 0/10 ns waveform、一般 `compile`。Area、Power、Timing 報告採 slow library。先前 Design Vision GUI 的完整有效設定未能核實，工具前端及可能的 GUI session 設定差異無法排除。DC 報告有 VER-318、OPT-998、TIM-134、PWR-414、PWR-415。OPT-998 指 slow 與 fast 的 PVT 不同，TIM-134 指理想時脈 fanout 為 2177，功耗由工具傳播活動率估計。

| 指標 | V4.1 | V4.2 | 變化 |
| --- | ---: | ---: | ---: |
| Total Cell Area | 58432.995856 | 57341.567702 | -1.87% |
| Combinational Area | 2274.515970 | 1417.328990 | -37.69% |
| Noncombinational Area | 56158.479885 | 55924.238712 | -0.42% |
| Sequential Cells | 2191 | 2177 | -14 |
| DFFRX1 | 55 | 41 | -14 |
| DFFQX1 | 2136 | 2072 | -64 |
| DFFTRX1 | 0 | 64 | +64 |
| Critical Path Arrival | 3.03 ns | 3.03 ns | 0.00 ns |
| Timing Slack | 16.76 ns | 16.77 ns | +0.01 ns |
| Total Power | 1.9870 mW | 1.9840 mW | -0.15% |

V4.1 的 DFFTRX1 數量由兩種已列 DFF 數量加總等於全部 sequential cells 推得。合成啟動時，DC 的預設記錄機制改寫本目錄原有的 `command.log` 與 `filenames.log`。原始 GUI 日誌未能保存。V4.2 的 DC 指令記錄在 `v4_2_dc_work/command.log`，合成輸出在 `v4_2_synthesis.log`。

## Top 10 路徑

| 排名 | 起點 → 終點 | Arrival (ns) | Slack (ns) |
| --- | --- | ---: | ---: |
| 1 | input_cnt_reg[0] → input_cnt_reg[14] | 3.03 | 16.77 |
| 2 | input_cnt_reg[0] → input_cnt_reg[13] | 2.91 | 16.88 |
| 3–9 | state_reg[0] → row_reg[6]、[5]、[4]、[0]、[1]、[3]、[2]，按報告順序 | 2.82 | 16.97 |
| 10 | input_cnt_reg[0] → input_cnt_reg[12] | 2.73 | 17.05 |

V4.1 最慢的 window_cnt_reg[0] → window_cnt_reg[13] 隨計數器移除。V4.1 第二慢的輸入計數器路徑成為 V4.2 第一慢且數值相同。其餘七條路徑經 FSM 解碼和座標更新共用邏輯抵達 row 暫存器。

## V4.3 建議

先比較分段 input_cnt 進位與縮短計數寬度的方案。若縮短計數寬度，應在驗證接受最後一個 pixel 的同拍即可轉入 FLUSH 後，再考慮用終點判斷取代 FRAME_SIZE 可達計數值。為保留可參數化行為，加入非 2 次冪尺寸與小尺寸驗證。接著檢查 state 到 row enable 共用解碼的延遲，避免將關鍵路徑轉移到 row。沿用相同 20 ns 條件比較五份報告，再重跑原 11 項 RTL 與有 timing checks 的 GLS。

## 產物

合成腳本為 `synth_v4_2.tcl`。Netlist、SDF 與 DDC 使用 `v4_2_window_generator_syn` 檔名前綴。五份報告為 `v4_2_area.rpt`、`v4_2_power.rpt`、`v4_2_timing.rpt`、`v4_2_reference.rpt`、`v4_2_timing_top10.rpt`。驗證記錄為 `v4_2_rtl.log`、`v4_2_gls.log`、`v4_2_sdf_annotation.log`。
