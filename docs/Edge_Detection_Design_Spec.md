# Edge Detection Engine — 分工與介面規格（更新版）

本文件統一三位組員的責任、開發目錄與 RTL 介面，作為平行開發及系統整合的共同依據。內部模組介面為團隊約定，官方 Top Module 與測試環境仍以助教提供的原始檔案為準。

> 各模組的面積、timing、TB 與 GLS 進度請看
> [Performance Checklist](../PERFORMANCE_CHECKLIST.md)。

## 1. 組員分工

| Member | 負責項目 | 工作內容 |
|---|---|---|
| A | RGB to Gray | 灰階轉換 RTL、單元驗證及合成分析 |
| A | Sobel Operator / Threshold | Gx、Gy、邊緣判斷 RTL、單元驗證及合成分析 |
| B | Mean Filter | 平均值運算 RTL、單元驗證及合成分析 |
| B | Median Filter | 中位數運算 RTL、單元驗證及合成分析 |
| B | Golden Model | 依數學規格建立完整 Python Reference Model |
| B | System Verification | 系統功能驗證、Corner Cases、隨機測試及整合除錯協助 |
| C | Window Generator | Line Buffer、3×3 Window、Zero Padding；同一模組實例化兩次 |
| C | Window Control Logic | Window Generator 的 Counter、Valid、Fill、Flush |
| 共同 | Top Module | 整合全部子模組、Mode Selection 及資料／控制訊號 |
| 共同 | System Synthesis | 整體合成、Area 與 Timing 分析 |
| 共同 | Gate-level Simulation | SDF 驗證及 Timing Debug |

整體整合、系統合成及 Gate-level Simulation 由三人共同負責，依當時進度與時間餘裕彈性分配，不固定由 C 負責。

各模組負責人須提供 RTL、Unit Testbench、介面及時序說明、驗證結果，並協助修正整合時發現的自身模組問題。各自保留設計紀錄與 Human–AI Collaboration Log。

## 2. 系統資料流

```mermaid
flowchart TD
    RGB[RGB Input] --> G[RGB to Gray - A]
    G --> W1[Window Generator 1 + Zero Padding - C]
    W1 --> M[Mean Filter - B]
    W1 --> N[Median Filter - B]
    M --> X[Mode Selection MUX - 共同]
    N --> X
    X --> W2[Window Generator 2 + Zero Padding - C]
    W2 --> S[Sobel + Threshold - A]
    S --> E[edge_x / edge_y]
```

兩個 Filter 共用第一組 Window Generator。第二組 Window Generator 使用相同 RTL、獨立儲存狀態，接收選定的濾波結果。所有資料依 raster order 傳遞（由左至右、由上至下）。

## 3. 開發檔案架構

```text
Final_Project/
├── RTL/
│   ├── edge_detection_engine.v   # 共同整合
│   ├── rgb_to_gray.v            # A
│   ├── window_generator.v       # C，實例化兩次
│   ├── mean_filter.v            # B
│   ├── median_filter.v          # B
│   └── sobel.v                  # A
├── Unit_Test/
│   ├── tb_rgb_to_gray.v
│   ├── tb_window_generator.v
│   ├── tb_mean_filter.v
│   ├── tb_median_filter.v
│   └── tb_sobel.v
├── Reference_Model/
│   └── golden_model.py
├── SYN/
│   ├── DC_syn.tcl
│   ├── constraint.sdc
│   ├── report/
│   └── output/
├── Simulation/
│   ├── RTL_SIM/
│   └── GLS/
├── pattern/                     # 保留官方測試資料與相對路徑
├── AI_Log/
└── Documentation/
```

上述為開發目錄約定，不取代官方繳交格式。整合者須確認官方 TCL、testbench 的 RTL 讀取方式與相對路徑；若官方只讀取 top 檔，須依其允許方式納入子模組，避免重複編譯。官方檔案名稱、內容及允許修改範圍以原始套件為準。Window Control Logic 由 C 負責；Mode MUX 由整合者負責，兩者均不強制獨立成檔案。

## 4. 介面與資料格式

### 4.1 共通規格

| 項目 | 規格 |
|---|---|
| Clock | 單一 clk，posedge 取樣 |
| Reset | rst，active-high asynchronous；reset 後控制與 valid 初始化 |
| Valid | active-high；資料與 valid 必須對齊；frame 內有效資料連續，不要求支援 Valid Bubble |
| 影像尺寸 | 128 × 128，共 16,384 pixels |
| RGB | 24-bit，R=[23:16]、G=[15:8]、B=[7:0] |
| 灰階／濾波資料 | 8-bit unsigned |
| Window | 九個 8-bit unsigned pixels，共 72 bits |
| Mode | 0：Mean；1：Median；整張影像處理期間固定 |
| 邊緣輸出 | edge_x、edge_y 各 8 bits，僅 0 或 255 |

### 4.2 Top Module（官方介面）

以下依先前已討論的 port 名稱及位寬整理；正式宣告的 port 順序與名稱應直接沿用助教原始模板，不以此示意覆蓋。

```verilog
module edge_detection_engine (
    input         clk,
    input         rst,
    input         i_valid,
    input  [23:0] rgb_in,
    input         mode,
    output [7:0]  edge_x,
    output [7:0]  edge_y,
    output        o_valid
);
```

### 4.3 RGB to Gray（A）

```verilog
module rgb_to_gray (
    input         clk,
    input         rst,
    input         i_valid,
    input  [23:0] rgb_in,
    output        o_valid,
    output [7:0]  gray_out
);
```

運算：`Gray = (77R + 150G + 29B) >> 8`。加總需至少 16-bit unsigned；直接截位，不四捨五入。

### 4.4 Window Generator（C）

```verilog
module window_generator (
    input        clk,
    input        rst,
    input        i_valid,
    input  [7:0] pixel_in,
    output       o_valid,
    output [7:0] w0, w1, w2,
    output [7:0] w3, w4, w5,
    output [7:0] w6, w7, w8
);
```

Window 排列固定如下，`w4` 為中心 Pixel：

| | Column c-1 | Column c | Column c+1 |
|---|---|---|---|
| Row r-1 | w0 | w1 | w2 |
| Row r | w3 | w4 | w5 |
| Row r+1 | w6 | w7 | w8 |

超出影像範圍的位置輸出 0。兩組 Window Generator 各自執行 Zero Padding。每組接收連續 16,384 個有效 Pixel，輸出連續 16,384 組有效 Window，自行管理 Fill、Counter 與 Flush。不要求支援 frame 中途的 Valid Bubble。

### 4.5 Mean Filter（B）

```verilog
module mean_filter (
    input        clk,
    input        rst,
    input        i_valid,
    input  [7:0] w0, w1, w2,
    input  [7:0] w3, w4, w5,
    input  [7:0] w6, w7, w8,
    output       o_valid,
    output [7:0] pixel_out
);
```

運算：九個數值加總後整數除以 9，直接捨去餘數。Sum 最大為 2295，需至少 12-bit unsigned；包含 Padding Zero 仍固定除以 9。

### 4.6 Median Filter（B）

```verilog
module median_filter (
    input        clk,
    input        rst,
    input        i_valid,
    input  [7:0] w0, w1, w2,
    input  [7:0] w3, w4, w5,
    input  [7:0] w6, w7, w8,
    output       o_valid,
    output [7:0] pixel_out
);
```

運算：九個 unsigned 數值的第五小值，包含重複值與 Padding Zero。

### 4.7 Mode Selection（共同整合）

```verilog
assign filtered_data  = mode ? median_data  : mean_data;
assign filtered_valid = mode ? median_valid : mean_valid;
```

Data 與 Valid 必須同步選擇。兩種 Filter 不強制具有相同 latency，但各自須維持連續有效輸出及正確的輸出順序，且 mode 在整張影像處理完成前不得改變。

### 4.8 Sobel（A）

```verilog
module sobel (
    input        clk,
    input        rst,
    input        i_valid,
    input  [7:0] w0, w1, w2,
    input  [7:0] w3, w4, w5,
    input  [7:0] w6, w7, w8,
    output       o_valid,
    output [7:0] edge_x,
    output [7:0] edge_y
);
```

- `Gx = -w0 + w2 - 2*w3 + 2*w5 - w6 + w8`
- `Gy = -w0 - 2*w1 - w2 + w6 + 2*w7 + w8`
- Gx、Gy 範圍為 -1020 至 1020，需至少 11-bit signed；運算前須正確擴展位寬及符號。
- `edge_x = 255` iff `abs(Gx) > 128`，否則為 0。
- `edge_y = 255` iff `abs(Gy) > 128`，否則為 0。
- Gx 偵測垂直邊緣，Gy 偵測水平邊緣；恰好 ±128 時輸出 0。

## 5. 介面時序協定

1. 所有模組於 clk 上升緣取樣；`i_valid=1` 表示該緣輸入有效，`o_valid=1` 表示該緣輸出可被下游取樣。
2. 無 ready/backpressure 訊號。各模組須能接收連續有效輸入；一旦開始輸出當前 frame 的有效資料，須連續每拍輸出一筆，直到該 frame 的全部有效資料輸出完成。不得遺失、重複或重新排列資料。
3. 官方輸入每張影像連續 16,384 個有效 RGB Pixel。團隊內部統一採用 frame 內連續有效資料的 Streaming Protocol，不要求支援中途 Valid Bubble。Window Generator 以有效輸入數量辨識 frame 結束；接收完整張影像後自行進入 Flush。第一筆有效輸入前、Pipeline Fill 期間及全部有效輸出結束後，仍允許 valid 為 0。
4. Window Generator 收完一張影像後，須自行完成 Flush，直到輸出全部有效 Window；Flush 的 dummy data 不計入真實輸入數量。
5. 每個模組的輸出資料與 valid 同步延遲；無效週期的資料不供下游使用。Reset 後不得輸出舊 frame 的有效資料。
6. 系統每張影像恰好輸出 16,384 組有效 edge_x/edge_y，依 raster order；依團隊內部協定，輸出開始後連續每拍一組。輸入結束不代表輸出立即結束。
7. 不固定各算術模組 latency 或 Pipeline 級數；各負責人須在整合前提供實際 latency 及 valid 時序。Window Generator 的實際 latency 亦須由 C 明確記錄。


8. 每張影像開始前須完成 Reset；完成當前 frame 的全部有效輸出後，須停止有效輸出，等待下一次 Reset。
9. Mean / Median Filter 可具有不同的固定 latency；Mode MUX 須同步選擇 Data 與 Valid，mode 在整張影像處理期間（含 Flush）保持不變。

**官方與內部規格的區別：** 官方保證 RGB 輸入連續，並以有效輸出數量與 raster order 判定結果；內部各模組（含最終輸出）採用無 Bubble 的連續串流是團隊自行制定的更嚴格約定，不代表官方強制所有輸出連續。取消 Bubble 支援不代表取消 Valid、Reset、Fill 或 Flush 控制。

