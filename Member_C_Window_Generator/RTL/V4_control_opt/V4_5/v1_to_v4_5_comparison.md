# Window Generator V1 至 V4.5 成果總表

以下為各版單元 DC 合成輸出。Area、cell 數與 timing 為報告原值，Power 為 DC 模型估算，未用實際切換活動量測。V1 的數據為本次在 V4_5/baseline_v1 隔離重跑原 V1 RTL。V2 至 V4.4 直接取歷史報告，未重新合成。不同版本的功能合約、歷史工具 session 設定可能不同，例如 V1 支援輸入 bubble，後續版本以連續輸入為前提。

未找到可核實的官方 top-level Cost 公式及完整 top-level 約束。因此推算欄使用明示的單元比較指標 **Total Cell Area × worst data arrival (ns) × DC Total Power (mW)**，並以重跑的 V1 正規化。此指標使用報告顯示精度，並非官方 Cost 或最佳可用時脈。

| 版本 | 主要修改 | Total Cell Area | Comb. Area | Seq. Cells | Arrival ns | Slack ns | DC Power mW | 推算 Cost | V1 = 100% |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| V1 | Baseline，保留 reset 與 shift enable | 97315.335292 | 26428.518893 | 2198 | 3.78 | 16.01 | 2.4200 | 890201.76 | 100.00% |
| V2 | 移除 Data Reset | 81385.239822 | 3247.126152 | 2198 | 4.38 | 15.41 | 2.3355 | 832529.50 | 93.52% |
| V3.1 | 移除 Delay-Line Shift Enable | 59660.216086 | 2542.705168 | 2198 | 3.79 | 16.00 | 1.9988 | 451953.10 | 50.77% |
| V3.2 | 移除 Output Register Enable | 58915.057448 | 2530.823370 | 2198 | 3.24 | 16.55 | 1.9949 | 380796.06 | 42.78% |
| V4.1 | Saturating Step Counter | 58432.995856 | 2274.515970 | 2191 | 3.03 | 16.76 | 1.9870 | 351802.28 | 39.52% |
| V4.2 | 移除 Window Counter | 57341.567702 | 1417.328990 | 2177 | 3.03 | 16.77 | 1.9840 | 344709.98 | 38.72% |
| V4.3 | 移除 Input Counter | 56441.945715 | 1001.465987 | 2162 | 2.49 | 17.30 | 1.9669 | 276429.00 | 31.05% |
| V4.4 | 簡化 Window Ready 與座標控制 | 56447.037915 | 1006.558187 | 2162 | 2.11 | 17.68 | 1.9668 | 234252.27 | 26.31% |
| V4.5 | 移除 Dummy Data MUX | 56365.562719 | 925.082990 | 2162 | 2.08 | 17.71 | 1.9675 | 230670.43 | 25.91% |

## 報告來源

- V1：V4.5 期間在獨立目錄以原 V1 RTL 重跑 DC。報告前綴 `baseline_v1/v1_replay`，後綴為 `_area.rpt`、`_timing.rpt`、`_power.rpt`。
- V2：既有 DC 報告。報告前綴 `../../V2_no_data_reset/v2`，後綴為 `_area.rpt`、`_timing.rpt`、`_power.rpt`。
- V3.1：既有 DC 報告。報告前綴 `../../V3_no_shift_enable/v3_1`，後綴為 `_area.rpt`、`_timing.rpt`、`_power.rpt`。
- V3.2：既有 DC 報告。報告前綴 `../../V3_no_shift_enable/v3_2`，後綴為 `_area.rpt`、`_timing.rpt`、`_power.rpt`。
- V4.1：既有 DC 報告。報告前綴 `../V4_1/v4_1`，後綴為 `_area.rpt`、`_timing.rpt`、`_power.rpt`。
- V4.2：既有 DC 報告。報告前綴 `../V4_2/v4_2`，後綴為 `_area.rpt`、`_timing.rpt`、`_power.rpt`。
- V4.3：既有 DC 報告。報告前綴 `../V4_3/v4_3`，後綴為 `_area.rpt`、`_timing.rpt`、`_power.rpt`。
- V4.4：既有 DC 報告。報告前綴 `../V4_4/v4_4`，後綴為 `_area.rpt`、`_timing.rpt`、`_power.rpt`。
- V4.5：本次 DC 報告。報告前綴 `v4_5`，後綴為 `_area.rpt`、`_timing.rpt`、`_power.rpt`。
