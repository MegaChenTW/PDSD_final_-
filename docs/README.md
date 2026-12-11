# docs — 團隊文件區

這裡放團隊自己的討論與設計紀錄；課程與助教提供的原始資料在
[`../Documentation/`](../Documentation/)，不要混在一起。

## 索引

- [`Edge_Detection_Design_Spec.md`](Edge_Detection_Design_Spec.md) — 分工、系統架構、模組介面與時序協定
- [`A_Design_Notes.md`](A_Design_Notes.md) — A：RGB→Gray / Sobel 的設計決策、驗證與合成結果
- [`A_Timing_Variants.md`](A_Timing_Variants.md) — A：版本命名、5 ns/3 ns 變體與 latency
- [`RTL_Naming_Convention.md`](RTL_Naming_Convention.md) — RTL 檔名、版本與檔頭註解規範
- [`Git_Workflow.md`](Git_Workflow.md) — branch 策略、commit 格式、PR、衝突處理與常用指令
- [`Agent_Conventions.md`](Agent_Conventions.md) — PR #7 事故紀錄、agent 約束規則與 CI 檢查機制
- [`Performance_Checklist_5ns.md`](Performance_Checklist_5ns.md) — DC 5 ns 下 14 個模組的面積／arrival 與 full chip 優化重點
- [`System_Synthesis_Report_2026-12-06_1612.md`](System_Synthesis_Report_2026-12-06_1612.md) — 10 ns 系統合成與 window 版本比較
- [`Full_System_Validation_2026-12-07.md`](Full_System_Validation_2026-12-07.md) — pat1–pat4 RTL/GLS 與全系統合成結果
- [`FINAL_WG_COMPARISON.md`](FINAL_WG_COMPARISON.md) — C：最終 DFF／Latch 的驗證、時序與送測選擇
- [`FINAL_DFF_V4_5.md`](FINAL_DFF_V4_5.md) — C：V4.5 DFF Delay Line 與 RTL 講解
- [`FINAL_LATCH_V7_6.md`](FINAL_LATCH_V7_6.md) — C：V7.6 Latch Phase Interleaving 與 RTL 講解
- B、C 的設計紀錄建議命名為 `B_Design_Notes.md`、`C_Integration_Notes.md`

## 命名建議

| 檔案 | 內容 |
|---|---|
| `A_Design_Notes.md` | A 的 RTL 決策、latency、驗證結果 |
| `B_Verification.md` | B 的 golden model 與系統驗證計畫 |
| `C_Integration_Notes.md` | C 的 window/control/top、整合與 GLS |
| `Synthesis_Report.md` | server 合成的 area/timing 數據 |

量測數據請註明來源（RTL sim / DC / GLS）與日期，避免把估算值當成 signoff。
