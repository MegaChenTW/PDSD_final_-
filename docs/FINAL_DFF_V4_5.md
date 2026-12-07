# FINAL_DFF — Window Generator V4.5

本文件以 128×128、8-bit 的 FINAL_DFF 為例。系統的兩顆 WG 都用 V4.5，A 採 pipe3，top 對外部輸入、輸出各加一組正緣 registers。建議先把 WG 想成連續讀取 raster stream 的「九個固定回看位置」，再對照控制與 STA。量測範圍與檔名見[證據索引](FINAL_WG_COMPARISON.md#證據索引)。

## 1. 設計概述

Mean、Median、Sobel 都需要中心像素周圍的 3×3 鄰域。輸入每拍只有一個像素。以 128 像素寬為例，垂直方向相差一列代表相差 128 筆。因此 WG 用 Line Buffer 保存前兩列的資訊，並在右下鄰點可用時，輸出中心對應的 window。邊緣仍要產生 window，超出畫面的點補零。

| 介面 | 規則 |
|---|---|
| `clk`、`rst` | 正緣更新，控制暫存器有非同步高有效 reset |
| `pixel_in[DATA_WIDTH-1:0]`、`i_valid` | `i_valid` 表示當前像素可接收。一幀由左到右、由上到下，開始後輸入連續有效 |
| `w0…w8`、`o_valid` | 由左上到右下排列，`w4` 是中心。下游在正緣見到 `o_valid` 為 1 時取用 |
| 幀間 | 一幀輸出完成後進入 `S_DONE`，下一幀前重新 reset |

RTL 對照 [RTL/window_generator.v](../RTL/window_generator.v) 的 module port 與 `1. Parameter Definition`。系統依序為 Registered Top → RGB → WG1 → Mean/Median → WG2 → Sobel → Top 輸出 registers。WG1、WG2 各自根據自己的中心座標補零。

## 2. Hardware Architecture

```mermaid
flowchart LR
  P["pixel_in D0"] --> D["258 級 DFF Delay Line"]
  P --> T["9 個固定 tap"]
  D --> T
  T --> Z["按中心座標補零"]
  C["FSM、fill 計數、row/col"] --> Z
  C --> V["o_valid DFF"]
  Z --> R["72-bit Window Registers"]
  R --> O["w0 到 w8"]
```

令 `Dk` 為本次取樣正緣**之前**可看到的第 k 級資料，`D0` 是此拍的 `pixel_in`。中心要等一列再多一個像素，故中心看回 `W+1` 拍。鄰點偏移為 `dy, dx` 時，tap 索引是 `W+1 − dy×W − dx`。

| 位置 | 公式 | W=128 | W=4 |
|---|---|---|---|
| 上列 `w0,w1,w2` | `2W+2, 2W+1, 2W` | 258, 257, 256 | 10, 9, 8 |
| 中列 `w3,w4,w5` | `W+2, W+1, W` | 130, 129, 128 | 6, 5, 4 |
| 下列 `w6,w7,w8` | `2, 1, 0` | 2, 1, 0 | 2, 1, 0 |

4×4 示意圖如下。A 到 P 是像素名稱，0 表示畫面外的補零值。

```text
輸入影像       A 為中心（收到 F 時）    F 為中心（收到 K 時）
A B C D        0 0 0                    A B C
E F G H        0 A B                    E F G
I J K L        0 E F                    I J K
M N O P
```

收到 F 的正緣，位於 `D5` 的 A 成為中心。左邊與上方雖有原始 tap，遮罩會清成零。收到 K 時，`D10,D9,D8` 正好是 A、B、C，其餘 tap 補齊以 F 為中心的另外兩列。程式見 [RTL/window_generator.v](../RTL/window_generator.v) 的 `8`、`11`、`13–14`。

## 3. RTL 詳細講解

### 參數與資料暫存

| 訊號或常數 | 預設值與用途 |
|---|---|
| `IMG_WIDTH`、`IMG_HEIGHT`、`DATA_WIDTH` | 128、128、8。畫面寬決定線性位移，資料寬決定各資料 bus |
| `FRAME_SIZE`、`CENTER_DELAY`、`MAX_DELAY` | `W×H=16384`、`W+1=129`、`2W+2=258`。分別供幀長、初始等待與最遠 tap 使用 |
| `delay_line[1:MAX_DELAY]` | 258 組 8-bit DFF，共 2,064 個資料位元。每個正緣複製前一級 |
| `raw_w*`、`padded_w*` | 每條 8-bit。固定 tap 先形成 raw 值，邊界遮罩再產生 padded 值 |
| `w0…w8` | 9 組 8-bit 輸出 DFF，每拍鎖存 padded 值，與同拍更新的 `o_valid` 配對 |

`shift_data = pixel_in`，delay line 每拍移動，即使 `i_valid=0` 或正在 flush。`shift_en` 保留給 fill 計數器使用。這種做法可拿掉數千個 data-bit enable 選擇器，需依賴連續有效輸入的介面契約。RTL 對照 `1`、`3`、`7–8`、`11`、`14`。

### FSM 與控制訊號

`state` 和 `next_state` 在 RTL 各為 3 bit，足以表示五個狀態。`next_state` 由組合邏輯計算，`state` 在正緣更新。此為 RTL 編碼，DC 可在映射時重新編碼。

| 狀態 | 動作及轉移 |
|---|---|
| `S_IDLE` | 等第一筆 `accept_input`，一般轉 `S_FILL`。若該筆已是短幀最後一筆則轉 `S_FLUSH` |
| `S_FILL` | 等 `step_cnt==CENTER_DELAY−1` 且接受該筆後轉 `S_STREAM`。若先收完幀則轉 `S_FLUSH` |
| `S_STREAM` | 對當前中心產生 window。接收 `last_input` 時轉 `S_FLUSH` |
| `S_FLUSH` | 不再接收輸入。資料線繼續移動，直到 `window_ready && last_window` |
| `S_DONE` | 保持到 reset |

`receiving` 在 IDLE／FILL／STREAM 成立。`accept_input = !rst && receiving && i_valid`。`streaming` 與 `flushing` 是狀態解碼。`shift_en = !rst && (accept_input || flushing)`。一般尺寸的 `window_ready = !rst && ((streaming && i_valid) || flushing)`，因為 FSM 已完成 fill。若 `FRAME_SIZE <= CENTER_DELAY`，generate 分支再要求 `step_cnt==CENTER_DELAY`，讓短幀先補足對齊拍數。RTL 對照 `2`、`4–6`、`9`。

### 計數、補零與 reset

| 訊號 | 更新規則及理由 |
|---|---|
| `step_cnt` | `clog2(CENTER_DELAY+1)`，預設 8 bit。reset 歸零，`shift_en` 時正緣加一，129 飽和後維持 |
| `row`、`col` | 預設各 7 bit，可表示 0～127。當前值表示**本次要輸出的中心**。僅在 `window_ready` 時推進。到列尾時下一列的 col 歸零，最後座標保持 |
| `LAST_INPUT_WINDOW/ROW/COL` | 預設線性值 `16383−129=16254`，即座標 (126,126)。在 STREAM 用中心座標辨認最後輸入。短幀分支用 `step_cnt==FRAME_SIZE−1` |
| `is_top/bottom/left/right` | 由當前中心組合解碼。`last_window = is_bottom && is_right` |
| `o_valid` | 1-bit 非同步清零 DFF，其他時間每正緣取 `window_ready` |

遮罩依序為 `top|left, top, top|right, left, 無, right, bottom|left, bottom, bottom|right`。同拍將 padded 值鎖進 `w0…w8`，將 ready 鎖進 `o_valid`，下一個正緣下游可看到配好的一組值。reset 清零 `state`、`step_cnt`、`row`、`col`、`o_valid`。資料線與輸出資料 DFF 持續更新，無有效資料時由 `o_valid` 阻擋取用。對照 `9–15`。

## 4. Timing and Data Flow

以 `E0` 表示 WG 接受第一筆像素的正緣。表內區分「該拍後 WG 輸出已更新」和「下游在哪一拍正緣讀取」。

| 正緣 | Input | WG 在該拍產生的 window |
|---|---|---|
| `E0` | 像素 0 進 `delay_line[1]` | 開始 fill，valid 為 0 |
| `E128` | 像素 128 | fill 達 129，狀態進 STREAM |
| `E129` | 像素 129 | (0,0) 已有足夠鄰點，正緣後輸出第一個有效 window，供 `E130` 下游取樣 |
| `E130…E16382` | 持續每拍一筆 | 依 row-major 每拍一窗 |
| `E16383` | 最後一筆輸入，中心 (126,126) | 仍正常輸出，正緣後轉 FLUSH |
| `E16384…E16512` | `i_valid` 可拉低，輸入值不限 | 仍輸出後 129 窗，到 (127,127) 為止 |
| `E16513` | 下一幀前需 reset | 下游於此正緣讀最後一窗。此拍後 WG valid 歸零 |

有效中心從 (0,0) 單向推進到 (127,127)，而 `S_DONE` 之後無新窗，因此恰有 `E16512−E129+1=16384` 窗。flush 的 dummy 像素只會落到超出畫面範圍的 tap，邊界遮罩會清零。

## 5. Optimization Strategy

下表是**單顆 WG** 的歷史 20 ns 記錄。V1 到 V4.1 為早期 GUI 量測，後續使用 DC shell。差值用於閱讀歷史趨勢，完整映射條件未必跨階段完全一致。[歷史量測來源](FINAL_WG_COMPARISON.md#證據索引)

| 版本 | 修改及理由 | 單顆 Area | 與前列差值約 | 取捨 |
|---|---|---:|---:|---|
| V1 | 原始設計，建立起始值 | 98,439.01 | — | data reset 與 enable 成本高 |
| V2 | 拿掉 data reset，保留控制 reset | 81,385.24 | −17,053.77 | 無效資料可為舊值或 X |
| V3.1 | 拿掉 shift enable mux，delay line 自由移動 | 59,660.22 | −21,725.02 | 幀內資料需連續有效 |
| V3.2 | 輸出暫存每拍更新，改用 valid 控制取用 | 58,915.06 | −745.16 | invalid 輸出會變動 |
| V4.1 | fill counter 改飽和，15 bit 縮為 8 bit | 58,433.00 | −482.06 | counter 只記錄填滿進度 |
| V4.2 | 用最後中心辨認完成，刪 window counter | 57,341.57 | −1,091.43 | 依賴正確座標更新 |
| V4.3 | 用結束輸入對應的中心座標，刪 input counter | 56,441.95 | −899.62 | 短幀另有區分 |
| V4.4 | 簡化 ready 與座標更新 | 56,447.04 | +5.09 | 以些微面積換取較短控制路徑 |
| V4.5 | 移除 dummy data mux，靠補零阻隔越界資料 | 56,365.56 | −81.48 | 正確性依賴邊界遮罩 |

## 6. Synthesis and Verification

| 範圍 | 實測結果 |
|---|---|
| 單顆 V4.5，20 ns slow | Area 56,365.56（combinational 925.08、noncombinational 55,440.48）；2,162 DFF、0 latch |
| 單顆 V4.5 critical path | `col_reg[2]` → `col_reg[0]`，arrival 2.08 ns，setup +17.71 ns MET |
| 單顆回歸 | 11/11 full-frame RTL、11/11 SDF GLS、10/10 參數 RTL、dummy flush RTL／GLS 各 3/3 |
| 全晶片 FINAL_DFF，6.0 ns | Area 134,415.41；官方 slow setup +0.17 ns MET；`u_gray/rg_s1_reg[4]` → `u_gray/p77_s2_reg[15]` |
| 官方四圖 | RTL／SDF GLS 各 4/4；每圖 16,384 筆；GLS 0 timing violations |
| 共同自建測試 | RTL／SDF GLS 各 6/6，分別核對 98,304 筆完整幀，另核對中途 reset 前 691 筆；GLS 0 timing violations |
| 正式 Cost | 66,616 cycles × 6 ns = 399,696 ns；Area × 總時間 = 53,725,301,886.429888 |

自建 Python golden 先用官方 golden 交叉驗證，再獨立計算灰階、兩次補零、mean／median 與 Sobel 閾值。Directed 圖加上兩張固定種子 random 圖，各跑兩種模式。除了像素值，TB 也核對輸出順序、連續 valid、輸出筆數、reset 恢復及擾動 invalid RGB 的 flush。正式用[助教原始 DC Tcl](../Documentation/edge_detection_engine/SYN/DC_syn.tcl) 與[原始 SDC](../Documentation/edge_detection_engine/SYN/edge_detection_engine.sdc)，SDC 只改週期。來源見[證據索引](FINAL_WG_COMPARISON.md#證據索引)的單元歷史、正式合成與自建測試。

## 7. Advantages and Limitations

DFF 只在正緣取樣，普通 register-to-register path 的資料要求以 clock edge 為基準。WG 的固定 tap 可直接接線，時序判讀較少牽涉透明區間、phase decoder 和借時。V5.1 的 6 ns 全晶片 Cost 低 1.95%，且通過相同測試。保留 V4.5 為 FINAL_DFF，是因為官方 setup 裕量 +0.17 ns 高於 V5.1 的 +0.12 ns，V5.1 仍完整保留為低 Cost 研究與備援。

目前證據為 pre-layout。實體 clock tree、routing parasitics 與全部 corner 仍需後續驗證。所有結果均建立在已測的輸入協定與測資上。

## 8. Summary

V4.5 每拍移動一次像素，以固定 tap 選出 3×3 鄰域，用中心座標補零，再把 window 和 valid 對齊送出。它在 6 ns 的官方報告有正 setup slack，且通過官方與自建 RTL／GLS，是目前優先保留的正緣 DFF 版本。
