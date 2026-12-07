# FINAL_LATCH — Window Generator V7.6

本文件從低相位 latch 為什麼能保存整列資料開始，再對照實際 Verilog 與 6.5 ns 量測。FINAL_LATCH 兩顆 WG 均使用 V7.6，A 採 base，使用 Registered Top。對照版本與資料位置見[比較與證據索引](FINAL_WG_COMPARISON.md)。

## 1. Basic Concepts 與設計概述

DFF 在指定 clock edge 取樣，此設計用正緣 DFF。Level-sensitive latch 在 gate 有效期間是 **transparent**，輸出可跟隨輸入。Gate 關閉後才維持最後值。以庫中的單顆 cell 為例，`TLATX1` 面積約 16.974，`DFFQX1` 約 25.461。DFF 要實作邊緣取樣，常以兩段受不同相位控制的儲存結構實現，因此本專案的 DFF cell 較大。系統總面積還要包含解碼與讀取控制。

把同一條普通 shift register 全部換成用相同 gate 的 latch，會使相鄰級同時透明。一筆新資料可能在同一段透明時間穿過多級，跳過應有的延遲，稱為 **race-through**。V7.6 將相鄰級分配到不同 phase，並用低相位來開啟。接收 latch 在透明期間可接受較晚抵達的資料，直到關閉前的 setup 限制為止，這就是 **Time Borrowing**。實體時脈和 gate 延遲仍可能影響透明區間，需要驗證。

介面維持 `clk`、高有效 `rst`、`i_valid`、`pixel_in[DATA_WIDTH-1:0]`，輸出 3×3 的 `w0…w8` 與 `o_valid`。輸入為連續 raster stream，預設 128×128、8 bit，一幀後 reset。兩顆 WG 各自補零。Line Buffer 保存前一列、前兩列的資料，Horizontal Registers 再取每列的三個相鄰欄位。介面和共同 FSM 可先讀 [DFF 文件](FINAL_DFF_V4_5.md#3-rtl-詳細講解)。

## 2. Phase-interleaved Architecture

### 教學示意，5 lanes、4 像素寬

以下是說明 phase 運作的小例子，**正式設計為 33 lanes、128 像素寬**。假設 `LANES=5`、`STRIDE=4`、`W=4`，用 lane 1 追蹤像素 P。為使表格易讀，假設 P 在 `E0` 進 `recent[1]`，且 `E0` 後 phase 為 1。Phase counter 在正緣更新，latch 在該正緣之後的低電位區間才可能打開。

| 正緣後的低相位 | phase | lane 1 的動作 |
|---|---:|---|
| `E0` 後 | 1 | Stage 0 打開，取到 P |
| `E1`～`E3` 後 | 2、3、4 | 兩級保持 |
| `E4` 後 | 0 | Stage 1 打開，從 Stage 0 接 P |
| `E5` 後 | 1 | Stage 0 可接新資料，Stage 1 仍保持 P |

在 `E4` 正緣**之前**，舊 phase 是 4，符合一列延遲讀取條件 `(1+4−1)%5=4`，所以 `previous[1]` 於 `E4` 取到 Stage 0 的 P。`E8` 前 phase 是 3，符合兩列讀取條件 `(1+8−1)%5=3`，所以 `oldest[1]` 於 `E8` 取到 Stage 1 的 P。這裡的差一拍來自「寫 latch 用正緣後的 phase，讀 DFF 用正緣前的 phase」。

### 正式 33-lane 架構

```mermaid
flowchart LR
  I["pixel_in"] --> R["recent[1..3] 正緣 DFF"]
  R --> L["33 lanes，每 lane 8 級低相位 latch"]
  P["phase 0 到 32"] --> L
  P --> M["逐位 phase 選 lane 再 OR"]
  L --> M
  M --> Q["previous 與 oldest 各 3 組正緣 DFF"]
  R --> O["三列各三個 tap"]
  Q --> O
  O --> Z["已註冊邊界旗標控制組合補零"]
  C["FSM、row/col、window_ready"] --> Z
  C --> V["o_valid DFF"]
```

正式 RTL 選 `LANES=33`，所以 `STRIDE=LANES−1=32`，能整除 128。每條 lane 的 Stage 0 隔 33 拍接收新的像素。相鄰級開啟 phase 反向減一，phase counter 卻正向加一，所以目的級在 **32 拍後**才接到來源值，比來源級下一次覆寫早一拍。第一級先把像素寫進 lane。後續級間距是 32 拍，選定 tap 再配合讀取 phase 對齊到 128 與 256。容量為 `33×8×8=2,112` latch bits。33 lanes 讓整列延遲對齊且儲存容量接近兩列的 2,048 bits，讀 lane 的成本也會隨 lanes 增加。

仍以 P 在 `E0` 入 `recent[1]`、正緣後 phase=1 為例。每級只會在表列低相位接收 P。正式 phase 持續跑動，對實際幀而言，第一筆像素分配在哪一 lane 取決於當下 phase。公式對任一 lane 都成立。

| 事件 | 寫入時的 phase，或 DFF 正緣前的讀取 phase | 動作 |
|---|---:|---|
| `E0` 後低相位 | 1 | Stage 0 接 P |
| `E32`、`E64`、`E96` 後低相位 | 0、32、31 | Stage 1、2、3 接續保存 P |
| `E128` 正緣 | 29，`(1+128−1)%33` | `previous[1]` 由 `chain[4]` 取 P |
| `E128`、`E160`、`E192`、`E224` 後低相位 | 30、29、28、27 | Stage 4、5、6、7 接續保存 P |
| `E256` 正緣 | 25，`(1+256−1)%33` | `oldest[1]` 由 `chain[8]` 取 P |

以任一輸入拍 `n` 為起點，正緣後的 phase 為 lane 編號 `l`。在 `n+W` 正緣前，phase 為 `(l+W−1)%LANES`，正好對應 `previous_line` 的讀取條件，`2W` 同理。這說明 tap 的位置與 phase 選擇缺一不可。

## 3. RTL 詳細講解

程式對照 [RTL/window_generator_v7_6.v](../RTL/window_generator_v7_6.v) 的 `1–14`。建議依下列順序讀 `8. Circular Line Buffers and Horizontal Taps`，再讀輸出對齊與控制。

| 區塊與訊號 | RTL 功能及設計原因 |
|---|---|
| `gen_single_column` | `IMG_WIDTH==1` 時用 `line_one`、`line_two` 正緣 DFF 延遲一及兩筆，給單欄影像 |
| `gen_interleaved`、`LANES` | 寬度小於 32 時使用 `IMG_WIDTH+1`，其餘用 33。`STRIDE=LANES−1` |
| `MID`、`LAST` | 整數除法 `(W−1)/STRIDE`、`(2W−1)/STRIDE`。128 寬分別是 3、7，故每 lane 產生 Stage 0～7 |
| `phase` | `clog2(LANES)`，正式為 6 bit。非同步高有效 reset 清零，每正緣遞增，32 回到 0；不受 `i_valid` 控制 |
| `gen_lane`、`gen_stage` | 展開 lane 與級數。每 lane 的 `chain[0]` 都連到 `recent[1]`。只有指定 phase 的 Stage 0 透明，完成輸入分配 |
| `OPEN_PHASE`、`gate_open` | `OPEN_PHASE=(lane+LANES−stage%LANES)%LANES`。僅當 `!clk && phase==OPEN_PHASE` 時可寫 |
| `stored`、`chain` | 每級 `stored` 為 8 bit。`always @(*)` 內只有 `if (gate_open) stored <= chain[stage]`，其餘保持，推導 latch。`chain[stage+1]` 為該級輸出 |
| `gen_tap`、`gen_output` | 每一資料位元依讀取 phase 逐 lane AND，再 OR 成 `previous_line`、`oldest_line`。讀 `chain[MID+1]` 與 `chain[LAST+1]` |
| `recent`、`previous`、`oldest` | 每組各三個 8-bit 正緣暫存器，索引 1 是最新資料，2、3 是往左的鄰點。三組共 72 個資料 DFF bits |
| `raw_w0…raw_w8` | 依 `oldest[3:1]`、`previous[3:1]`、`recent[3:1]` 的元素順序排列，中心是 `previous[2]` |
| `output_top/bottom/left/right` | 四個 1-bit 邊界旗標在正緣鎖住當前中心的邊界狀態，與三排 horizontal taps 一起更新；組合遮罩將超出畫面的輸出改為零 |

三組 horizontal registers 用非阻塞賦值鎖存同一正緣前的值。例如 `E129` 後，bottom row 使用 `x[127],x[128],x[129]`，middle row 中心為 `x[0]`，本來跨行的左鄰點與畫面外的 top row 由旗標補零。與 V4.5 都在這拍後輸出第一窗，此版補零放在 horizontal registers 之後。

FSM、`step_cnt`、`row/col` 與 `o_valid` 沿用這個版本實際存在的五狀態控制和短幀分支。`CENTER_DELAY=W+1`，`step_cnt` 預設 8 bit、`row/col` 各 7 bit。IDLE 等 first valid，FILL 飽和到 129，STREAM 每拍輸出一窗，最後一筆輸入後進 FLUSH，最後中心出完進 DONE。一般尺寸用中心 (126,126) 識別最後輸入，短幀用 fill count。`E129…E16512` 恰好 16,384 窗，`E130…E16513` 為下游取樣。`E16383` 收完輸入後仍有 129 窗。reset 清 phase、狀態、計數器和 `o_valid`。資料 latch、horizontal registers 及邊界旗標沒有 reset，透過有效窗起始與補零避免使用無效資料。時間原點和逐拍表見 [DFF Data Flow](FINAL_DFF_V4_5.md#4-timing-and-data-flow)。

## 4. Timing Analysis

Setup 要求資料在取樣截止前穩定，Hold 要求取樣後仍保持一段時間。接收端是 latch 時，出發與接收的 phase、透明窗尾端及庫裡的 timing arc 共同決定截止。DC 報告的 `Max Time Borrow` 是該 latch 路徑可用的最大借時，`Actual Time Borrow` 是該路徑已用掉的量。相減得到該路徑剩餘空間。Latch-to-DFF 路徑的 DFF 接收端有自己的正緣 setup 截止，這條路徑也要直接檢查。

助教原始 6.5 ns `report_timing` 顯示 **0.00 ns MET**。借時路徑在工具的報告算法中可以顯示 0.00 ns，`MET` 表示這次分析判定滿足要求。它不能證明數值嚴格大於零。**助教是否接受這種 0.00 MET，仍待確認。**

| 6.5 ns 既有 DDC 的額外診斷 | 實測 | 判讀 |
|---|---:|---|
| 全晶片受檢 latch 最小剩餘借時 | **1.4554 ns** | 3.1221 − 1.6667 ns；4,224 個端點，各取兩條報告路徑 |
| Worst Latch-to-DFF Setup Slack | **+0.2765 ns** | WG1 lane 15 Stage 7 的 `stored_reg[7]` → `u_w1/oldest_reg[1][7]` |
| Fast Hold Slack | **+0.1375 ns** | 最差路徑 `mode` → `u_w2/recent_reg[1][4]` |
| 診斷的全晶片最差 Slow Setup | 0.0000 ns MET | 仍由 latch-to-latch 路徑回報 |

上述診斷在獨立工作階段讀同一版既有 DDC，slow max／fast min，依 TB 的 falling-edge I/O 事件改用診斷參考點。它補充助教原始報告，未改正式 SDC 或網表。**剩餘借時是受檢 latch 路徑的局部值，與全晶片 setup slack 是不同量。** 原始與診斷分別見[正式合成及 Latch 比較來源](FINAL_WG_COMPARISON.md#證據索引)。

## 5. Optimization History

| 版本 | 主要想法及實測 |
|---|---|
| V4.5 DFF | 用整條 DFF delay line 加輸出暫存。單顆 20 ns Area 56,365.56 |
| V6.1 Circular Latch Buffer | 用 circular storage 與 rotating one-hot address，2,032 latch bits。10 ns 重跑單顆 Area 56,082.10，讀取網路及指標吃掉儲存節省 |
| V7.5 | 17 lanes、16-cycle stride，2,176 latch bits。10 ns 單顆 Area 43,373.66 |
| V7.6 | 33 lanes、32-cycle stride，2,112 latch bits。10 ns 單顆 Area 44,290.26，更多 lane 的讀取控制提高組合面積 |

V7.5 和 V7.6 的單顆面積可在同一 10 ns WG study 中比較。系統 Cost 由**兩顆 WG、A/B 及 top 的總面積，乘以官方四圖實際 GLS 時間**，同時受映射、週期和 cycles 影響。V7.6 的低 Cost 由整合後驗證得到，不能由單元 arrival 直接換算。[架構演進及整合實測來源](FINAL_WG_COMPARISON.md#證據索引)

## 6. Final Clock Period Selection

同為雙 V7.6、A base、Registered Top。每個週期是各自 DC 映射的網表，保留對應的 SDF 和實測記錄。

| 週期及用途 | 全晶片 Area | 官方 setup | 最小剩餘借時／最差 Latch-to-DFF（ns） | 官方 RTL／GLS | 自建 RTL／GLS | Cost（×10⁹） |
|---|---:|---|---|---|---|---:|
| 4.75 ns，探索 | 115,039.59 | 0.00 MET | 0.69／0.0000 MET（探索診斷） | 4/4、4/4 | 未執行 | 36.388 |
| 6.0 ns，備援 | 105,498.51 | 0.00 MET | 1.2054／+0.0265 | 4/4、4/4 | 6/6、6/6 | 42.152 |
| **6.5 ns，FINAL_LATCH** | **105,126.78** | **0.00 MET** | **1.4554／+0.2765** | **4/4、4/4** | **6/6、6/6** | **45.504** |

三點的官方 GLS 都沒有回報 timing violation。4.75 ns 是歷史探索，沒有執行這輪自建測資，接到 DFF 的 setup 裕量很薄。6.0 和 6.5 ns 跑過相同的額外測資，Fast Hold 同為 +0.1375 ns。依穩定性優先，選 6.5 ns，因為受檢最差 setup 路徑和最小剩餘借時都多 **0.25 ns**。它比 6.0 ns 多花 Cost，但仍比 6 ns FINAL_DFF 的 53.725 × 10⁹ 低約 15.30%。

## 7. Synthesis、Verification、Advantages and Limitations

| 範圍 | 實測結果 |
|---|---|
| 單顆 V7.6，10 ns slow | Area 44,290.26；combinational 5,470.72；2,112 TLATX1 和 108 DFF；arrival 6.44 ns，setup 0.00 ns MET |
| 單顆回歸 | RTL／SDF GLS 各 11/11 full-frame；參數 RTL 10/10；dummy RTL／GLS 各 3/3 |
| 全晶片 FINAL_LATCH，6.5 ns | Area 105,126.78；官方 critical path 是 WG1 lane 23 的 Stage 6 → Stage 7，0.00 ns MET |
| 官方四圖 | RTL／SDF GLS 各 4/4；每圖 16,384 筆。GLS 合計 66,592 cycles、432,848 ns，0 timing violations |
| 獨立 Golden／自建測試 | RTL／SDF GLS 各 6/6，每次 98,304 筆完整幀，另核對 reset 前 697 筆。檢查兩種模式、正反號閾值附近、順序、筆數、valid 與 reset 恢復；GLS 0 timing violations |
| 實際 Cost | 45,503,914,486.130464，Area × 四圖 GLS 總時間 |

架構優勢是用面積較小的 latch 儲存列延遲，保留每拍一窗的吞吐。代價是 phase 控制、讀取選擇、透明區間與 STA 判讀較複雜。現有結果是 **pre-layout**，實體 clock skew、routing、pulse width 及更多 corner 仍待驗證。有限測資的通過結果不能保證所有 Hidden TB。助教對 `0.00 ns MET` 在 `Slack > 0` 規則下的接受與否仍待確認。[報告及驗證來源](FINAL_WG_COMPARISON.md#證據索引)

## 8. Summary

V7.6 把每筆像素分配到對應 phase 的 lane，逐級隔 32 拍傳遞，依相位讀回上一列和上兩列，最後用 horizontal DFF 與補零形成 3×3 window。6.5 ns 在已驗證版本中兼顧較低 Cost 與較大的 Latch-to-DFF 裕量，正式採用仍取決於助教如何判定 latch 路徑的 0.00 ns MET。
