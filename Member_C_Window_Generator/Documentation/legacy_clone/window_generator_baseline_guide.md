# Window Generator V1 Baseline — RTL 與 Testbench 讀碼指南

> Member C｜PDSD Final Project｜TSMC 130 nm｜繁體中文
>
> 本文件依據先前提供的 `window_generator.v`（開發 ZIP 的 V1_baseline 及對話中的完整版本）與對話中獨立的 `tb_window_generator_128x128.v` 撰寫。ZIP 中原本的共用 `tb_window_generator.v` 是另一份較短的 TB，不是本文主要解說對象。GitHub `feat/c` 分支的實際檔案目前未能讀取，因此無法確認你在工作站加入的 include、FSDB 或其他修改是否完全一致。ZIP 的 RTL 將 padding 直接寫在輸出 always block，完整對話版本則先產生 `padded_w0` 等 wire，兩者描述的核心行為相同。使用者回報獨立 128×128 TB 的結果為 10 PASS、0 FAIL、0 errors；未重新執行模擬。

## 0. 閱讀目標

讀完後應能不依賴 AI，說明：(1) 為何需 258 個 pixel register；(2) 為何第一個 window 不用等 258 拍；(3) 各 counter 和 FSM 如何協調；(4) bubble 時為何資料保持但 valid 必須更新；(5) 最後 129 組 window 如何輸出；(6) TB 如何判斷每個 window 正確，而非只是看到波形有變動；(7) 後續移除 reset/enable 為何可能降低面積。

## 1. 系統位置與介面

```mermaid
flowchart LR
 G[RGB to Gray] --> W1[Window Generator 1]
 W1 --> F[Mean or Median]
 F --> W2[Window Generator 2]
 W2 --> S[Sobel]
```

兩個 instance 使用相同 RTL，但第一組保存灰階 pixel、第二組保存濾波後 pixel。各自擁有獨立資料與控制暫存器。Window Generator 不執行 mean、median 或 Sobel 算術，也不需要 mode。

| Port | 方向 | 說明 |
|---|---|---|
| clk | input | 上升緣取樣 |
| rst | input | active-high asynchronous reset |
| i_valid | input | 該上升緣的 pixel 有效 |
| pixel_in | input, 8 bits | raster order 的單筆 pixel |
| w0～w8 | output reg, 各 8 bits | 依 row-major 排列的 3×3 window |
| o_valid | output reg | 該上升緣下游可接收一組 window |

```text
w0 w1 w2
w3 w4 w5     w4 = center
w6 w7 w8
```

一個 frame 需接收 N=16384 個有效 pixel 並輸出 N 個 window。無 ready/backpressure。共同 v2 規格要求內部資料連續，V1 額外容忍中途 bubble；下一張 frame 之前需 reset。V1 不是支援任意連續 frame 的串流介面。

## 2. RTL：Parameter、位寬與訊號

### 2.1 Parameter

```verilog
parameter IMG_WIDTH=128, IMG_HEIGHT=128, DATA_WIDTH=8;
localparam FRAME_SIZE=IMG_WIDTH*IMG_HEIGHT;
localparam MAX_DELAY=2*IMG_WIDTH+2;
localparam CENTER_DELAY=IMG_WIDTH+1;
```

W 是影像寬、H 是高。MAX_DELAY 是最遠鄰居與當前輸入的 raster index 差，CENTER_DELAY 是中心與當前輸入的差。小型 4×4 TB 可以用 parameter override，不需改 RTL。本文以 W,H>=2 且合理整數位寬為設計範圍；其他尺寸未在回報的正式測試中證實。

`clog2(value)` 對 value-1 反覆右移計算 ceil(log2(value))，且至少回傳 1，避免零位寬。這是 elaboration 時的常數計算，不是每拍運算的硬體。`ICW/SCW/WCW/RW/CW` 分別是 input、step、window、row、col 位寬；完整版本名稱較長但意義相同。

| 暫存器 | 128×128 位寬 | 意義與範圍 |
|---|---:|---|
| delay_line[1:258] | 2064 | 258 個 8-bit 歷史 pixel |
| input_cnt | 15 | 真實接收數量，0～16384 |
| step_cnt | 15 | 已完成 shift 次數，0～16513 |
| window_cnt | 14 | 待產生中心 index，0～16383，最後飽和 |
| row / col | 各 7 | 待產生中心座標，0～127 |
| state | 3 | 5 個 FSM 狀態 |
| w0～w8 | 72 | 已產生的 window |
| o_valid | 1 | 已產生的 window 是否有效 |

合計宣告的資料暫存位元 2136，控制 62，總計 2198 bits；不等於合成後 cell count。`next_state` 是組合訊號（Verilog 使用 reg 宣告不代表一定合成 FF）；`integer i` 是迴圈索引，不應當成 32-bit 資料暫存器計入。

### 2.2 Datapath 與 Control Path

```mermaid
flowchart TD
 I[pixel_in] --> M[Input MUX]
 Z[Dummy zero] --> M
 M --> L[258 pixel delay registers]
 M --> T[Fixed taps including D0]
 L --> T
 T --> P[Boundary masking]
 P --> O[72-bit output register]
 O --> OUT[w0 through w8]
 V[i_valid and rst] --> C[FSM and counters]
 C --> M
 C --> L
 C --> P
 C --> O
 C --> Q[Valid register]
 Q --> OV[o_valid]
```

## 3. RTL：Delay Line 和固定 Taps

### 3.1 逐拍移動

```verilog
always @(posedge clk or posedge rst) begin
    if (rst) begin
        for (i=1; i<=MAX_DELAY; i=i+1) delay_line[i]<=0;
    end else if (shift_en) begin
        delay_line[1]<=shift_data;
        for (i=2; i<=MAX_DELAY; i=i+1)
            delay_line[i]<=delay_line[i-1];
    end
end
```

D0 = shift_data，是目前準備被取樣的資料，不是 FF。D1～D258 是過去資料。`<=` 為 nonblocking assignment：所有 RHS 讀取更新前的值，所有 FF 同時更新。`for` 是固定次數展開的硬體連線，不是用 258 拍跑迴圈。當 `shift_en=0` 時，所有資料保持；當 rst=1 時，不需等待 clk 即清零。

### 3.2 從 raster order 推導 tap

以目前輸入 index n 為右下角，中心 q=n-(W+1)。對相對中心座標 (dr,dc)，其原始線性 index 是 q+dr*W+dc，因此延遲 d=(W+1)-dr*W-dc。

| tap | 一般式 | W=128 | W=4 |
|---|---:|---:|---:|
| w0 | 2W+2 | 258 | 10 |
| w1 | 2W+1 | 257 | 9 |
| w2 | 2W | 256 | 8 |
| w3 | W+2 | 130 | 6 |
| w4 | W+1 | 129 | 5 |
| w5 | W | 128 | 4 |
| w6 | 2 | 2 | 2 |
| w7 | 1 | 1 | 1 |
| w8 | 0 | 0 | 0 |

以 4×4 影像 P0～P15 為例，E10 前 D0=P10、D1=P9、D5=P5、D10=P0：

```text
原始影像              E10 前的 window (center=P5)
P0 P1 P2 P3           P0 P1 P2
P4 P5 P6 P7           P4 P5 P6
P8 P9 P10 P11         P8 P9 P10
P12 P13 P14 P15
```

`raw_w0=delay_line[2*IMG_WIDTH+2]` 等是固定接線，不需要 dynamic address mux。沒有直接使用的 delay tap 仍要保存，因為資料之後會移動至需要的位置。

### 3.3 上升緣前後與 NBA

E10 前 D10=P0。E10 時 Output Register 讀取 P0，同時 Delay Line 排程更新 D10=P1；E10 後 w0=P0，而 D10=P1。兩個 always block 不需要指定執行先後。下游在 E10 仍讀到上一拍輸出，在 E11 才讀到 E10 新存入的 window。

## 4. RTL：FSM 與控制訊號

### 4.1 狀態機

```mermaid
stateDiagram-v2
 [*] --> IDLE
 IDLE --> FILL: accept_input
 FILL --> STREAM: step_cnt == CENTER_DELAY-1 and accept_input
 FILL --> FLUSH: last real input (priority)
 STREAM --> FLUSH: last real input
 FLUSH --> DONE: capture final window
 DONE --> DONE
```

Reset 從任何 state 回 IDLE；圖為主要正常路徑。`always @(posedge clk or posedge rst)` 保存 state；`always @(*)` 用 `next_state=state` 預設保持，再依條件覆寫。預設賦值可避免 latch。`default` 回 IDLE。

| State | 行為 | 轉移的關鍵 |
|---|---|---|
| S_IDLE | 等待第一筆；i_valid=1 當拍就接收 P0 | accept_input |
| S_FILL | 填入歷史資料，尚未有 window | step_cnt == CENTER_DELAY-1 且 accept_input |
| S_STREAM | 接收 pixel 同時產生 window | input_cnt == FRAME_SIZE-1 且 accept_input |
| S_FLUSH | 自行送 dummy zero、產生剩餘 window | window_cnt == FRAME_SIZE-1 且 window_ready |
| S_DONE | 不再產生新 window | 等 reset |

上列轉移比較的是上升緣前的 counter，而非更新後的值。S_FILL 中檢查最後真實輸入的分支優先於轉 STREAM，避免特殊小尺寸時忽略 frame 結束。

### 4.2 控制訊號逐行解讀

```verilog
assign receiving = (state==S_IDLE)||(state==S_FILL)||(state==S_STREAM);
assign flushing = (state==S_FLUSH);
assign done = (state==S_DONE);
assign accept_input = !rst && receiving && i_valid && (input_cnt<FRAME_SIZE);
assign shift_en = !rst && (accept_input||flushing);
assign window_ready = shift_en && (step_cnt>=CENTER_DELAY) && !done;
assign shift_data = flushing ? {DATA_WIDTH{1'b0}} : pixel_in;
```

- receiving 涵蓋 IDLE，否則會漏掉 P0。
- accept_input 只接受真實有效 pixel，flush dummy 不計入 input_cnt。
- shift_en 控制實際資料移動，接收有效 pixel 或 flush 才為 1。
- window_ready 判斷本拍是否可新產生 window，不是已存入輸出暫存器的 valid。
- shift_data 在 flush 使用零；正常期間即使 pixel_in 無效也無妨，因為 shift_en=0。

| 情境 | accept_input | shift_en | window_ready |
|---|---:|---:|---:|
| IDLE 無輸入 | 0 | 0 | 0 |
| FILL 有輸入但歷史不足 | 1 | 1 | 0 |
| 接收階段 bubble | 0 | 0 | 0 |
| STREAM 有輸入 | 1 | 1 | 1 |
| FLUSH（正式尺寸） | 0 | 1 | 1 |
| DONE | 0 | 0 | 0 |

## 5. RTL：Counters 如何協調

`input_cnt` 在 accept_input 才 +1；`step_cnt` 在 shift_en 才 +1，因此 flush 時兩者分離。`window_cnt` 在 window_ready 才 +1，且最後 index 不再遞增。`row`、`col` 同樣在新 window 被 capture 時前進：col 到 W-1 則歸零並換下一列。它們追蹤的是待產生 window 的中心，而不是目前輸入的座標，也不是剛存入輸出 register 的中心。

在所有有效移動中，尚未 DONE 時，待產生中心 index = step_cnt - CENTER_DELAY（step_cnt>=CENTER_DELAY）。這是可用於 debug 的 invariant。row*W+col = window_cnt。後續可研究將冗餘 counter 合併，但 V1 先保留直觀控制。對 128 寬度，row/col 可以從 14-bit index 切出 [13:7] 與 [6:0]；一般非 2 次方寬度不能直接這樣做。

## 6. RTL：Zero Padding

raw tap 只知道線性歷史位置，不知道影像邊界。假設中心在右側 col=W-1，raw_w5 可能讀到下一列首個 pixel，這不是正右方鄰居；需要遮罩。

```verilog
wire is_top=(row==0), is_bottom=(row==IMG_HEIGHT-1);
wire is_left=(col==0), is_right=(col==IMG_WIDTH-1);
```

| 位置 | 變成 0 的條件 |
|---|---|
| w0 | top 或 left |
| w1 | top |
| w2 | top 或 right |
| w3 | left |
| w4 | 永不遮罩 |
| w5 | right |
| w6 | bottom 或 left |
| w7 | bottom |
| w8 | bottom 或 right |

例：4×4 影像依序輸入 1～16。

```text
中心=1（左上）     中心=4（右上）     中心=16（右下）
0 0 0             0 0 0             11 12 0
0 1 2             3 4 0             15 16 0
0 5 6             7 8 0              0  0 0
```

完整對話 RTL 使用 padded_w0～padded_w8 組合 wire；ZIP RTL 在 `w0 <= (is_top||is_left)?0:raw_w0` 直接做同一件事。不要把 dummy zero 和 boundary masking 混為一談：dummy 讓延遲鏈繼續前進，mask 才決定所有越界位置是零。兩級 Window Generator 都需要獨立 padding。

## 7. RTL：Registered Output、Bubble 與 Flush

```verilog
always @(posedge clk or posedge rst) begin
    if(rst) begin /* w0～w8 <= 0 */ end
    else if(window_ready) begin /* capture padded window */ end
end
always @(posedge clk or posedge rst)
    if(rst) o_valid<=0; else o_valid<=window_ready;
```

上段為示意節錄，非可直接替換 RTL。Data register 只在 window_ready 為 1 時更新；o_valid 則每拍更新。若將 o_valid 也放入 `if(window_ready)` 且沒有 else 清零，bubble 時會保持 1，下游誤把同一筆資料再接收一次。

### 7.1 Bubble 例子（4×4）

表內均為上升緣前取樣值。W0 表示以 P0 為中心的 window。

| Edge | E5 | E6 | E7 | E8 | E9 |
|---|---|---|---|---|---|
| pixel_in | P5 | P6 | X | P7 | P8 |
| i_valid | 1 | 1 | 0 | 1 | 1 |
| shift_en | 1 | 1 | 0 | 1 | 1 |
| window_ready | 1 | 1 | 0 | 1 | 1 |
| 下游接收 | — | W0 | W1 | — | W2 |

E7 即使輸入無效，下游仍應接收前一拍生成的 W1；E7 後 o_valid 清零，E8 不重複接收。E8 接收 P7 後才重新產生 W2。Bubble 支援只能保留延後的資料，不能修復真正遺失的 pixel。

### 7.2 第一筆輸出與 Flush 的精確推導

第一組中心 P0 所需的右下 pixel 為 P129，其餘超出影像的部分由 padding 清零。因此不需等 258 筆輸入。令 E0 為第一個有效輸入的上升緣；無 bubble 時 E129 取樣 P129，同時 capture 第一組 window，E130 下游才取樣。

| Edge | 本拍輸入 | 本拍 capture 中心 | state（緣後） | step_cnt（緣後） |
|---|---|---|---|---:|
| E0 | P0 | — | FILL | 1 |
| E128 | P128 | — | STREAM | 129 |
| E129 | P129 | P0 | STREAM | 130 |
| E16383 | P16383 | P16254 | FLUSH | 16384 |
| E16384 | dummy | P16255 | FLUSH | 16385 |
| E16512 | dummy | P16383 | DONE | 16513 |
| E16513 | — | — | DONE | 16513 |

- 真實輸入階段產生 N-CENTER_DELAY=16255 組 window。
- Flush 期間產生 129 組，合計 16384。
- 最後一筆輸出於 E16513 被下游取樣；該緣後 o_valid=0。
- 無 bubble 的中心輸入至對應下游取樣 latency=130 cycles；第一筆到最後一筆輸出的 inclusive cycle count=16514（不包含 TB reset/等待）。
- 在第一組 capture 前插入 B 個 bubble，first latency=130+B；在整個輸入 frame 插入 B_total 個 bubble，最後輸出相對第一筆輸入延後 B_total 拍。最後真實輸入至最後輸出仍為 130 拍，因 flush 不依賴 i_valid。

DONE 不可立即取消已在輸出 register 的最後一筆 valid，否則少一組 window。

## 8. Testbench：整體架構與 Verilog 基礎

這裡專指獨立 `tb_window_generator_128x128.v` 的十測項版本。TB 是模擬用的，不合成。`initial`、`task`、`$display`、`$random`、`#` 等在本 TB 中用來產生刺激、控制測試與檢查結果。

```mermaid
flowchart TD
 A[Main initial] --> B[run_test]
 B --> C[generate_image]
 B --> D[reset_dut]
 B --> E[send_image at negedge]
 E --> F[DUT at posedge]
 C --> G[image array]
 G --> H[get_pixel and generate_expected_window]
 F --> I[Output monitor at posedge]
 H --> I
 I --> J[Compare 72 bits and count valid]
 J --> K[Summary and ALL PASS]
```

### 8.1 Parameter 與 DUT

IMG_WIDTH=128、IMG_HEIGHT=128、DATA_WIDTH=8、FRAME_SIZE=16384。CENTER_DELAY=129、LATENCY=130 用於檢查設計承諾的時序。CYCLE=20 ns，TIMEOUT=1000 是每張影像送完後等待剩餘輸出的最大週期數。MAX_PRINT=20 用來限制大量錯誤訊息，不是最大允許錯誤數。

`ifdef GLS` 選擇沒有 parameter override 的合成 netlist；正常 RTL 使用 parameter override。`$sdf_annotate("window_generator.sdf", DUT)` 將 SDF delay 套到 DUT instance。GLS 時需另外編譯 netlist、TSMC13 cell model，並讓 TB 的 CYCLE 與 SDC 一致。不能把 RTL 和同名 netlist 同時編譯。`DUMP_WAVE` 控制 VCD；若工作站自行加入 FSDB，dump scope 必須是實際 TB module name `tb_window_generator_128x128`。

`always #(CYCLE/2) clk=~clk` 使 20 ns clock 每 10 ns 翻轉。若將 CYCLE 設為奇數整數，整數除法可能截掉半週期；使用 `CYCLE/2.0` 可避免此問題。這是後續調時脈時應檢查的點，不是本次 20 ns 測試失敗的證據。

### 8.2 TB 變數如何分類

| 變數 | 功能 |
|---|---|
| image[0:FRAME_SIZE-1] | 保存完整 reference image |
| exp_w0～exp_w8 | 目前預期的九個 pixel |
| input_count / output_count | TB 自己計算的有效輸入、輸出數量 |
| cycle_count | TB 監控期間的上升緣數量 |
| first/last_input_cycle | 首末有效輸入取樣時間 |
| first/last_output_cycle | 首末有效輸出取樣時間 |
| fill_bubble_count | 第一組 capture 之前輸入暫停拍數 |
| error_count | 當前測項累計錯誤 |
| total_error_count | 全部測項累計錯誤 |
| pass_count / fail_count | 通過與失敗的測項數 |
| checking | 開關 monitor |
| bubble_mode | 是否允許該測項輸出中途不連續 |
| seed | 固定起始亂數 seed，便於重現 |

TB 計數器是獨立 reference，沒有讀取 DUT 的內部 counter 才宣告正確。

## 9. Testbench：Reference Model 與刺激

### 9.1 get_pixel 與 generate_expected_window

```verilog
function [7:0] get_pixel;
    input integer r;
    input integer c;
    begin
        if ((r<0)||(r>=IMG_HEIGHT)||(c<0)||(c>=IMG_WIDTH))
            get_pixel=0;
        else get_pixel=image[r*IMG_WIDTH+c];
    end
endfunction
```

TB 使用完整影像直接做二維座標查詢，而不是複製 DUT 的 shift register。這是刻意使用不同演算法建立獨立 golden reference：若 DUT tap 有 off-by-one error，reference 不會一起犯同一種錯誤。

`generate_expected_window(index)` 先算 r=index/IMG_WIDTH、c=index%IMG_WIDTH，再依序讀九個相鄰座標，例如 exp_w0=get_pixel(r-1,c-1)，exp_w4=get_pixel(r,c)，exp_w8=get_pixel(r+1,c+1)。integer 有號座標允許 -1，先檢查邊界再讀 image，避免負 index。TB 的除法不會增加 DUT 合成面積。

### 9.2 generate_image 與十個 Test Cases

| TC | Pattern | Bubble | 驗證目的 |
|---|---|---|---|
| 01 | k % 256 | 否 | 線性順序及 tap mapping |
| 02 | random | 否 | 廣泛資料變化、降低重複 pattern 掩蓋錯誤 |
| 03 | all 255 | 否 | 邊界補零清楚可見 |
| 04 | all 0 | 否 | 零值、前一 frame 歷史清除 |
| 05 | checkerboard | 否 | 鄰近交替變化 |
| 06 | vertical edge | 否 | column 方向跳變 |
| 07 | horizontal edge | 否 | row 方向跳變 |
| 08 | corner / center impulses | 否 | 四角與內部單點定位 |
| 09 | sequential | 是 | bubble 與順序 |
| 10 | random | 是 | bubble 與隨機資料結合 |

TC06/07 是用來驗證 window 的輸入影像，不代表 TB 已驗證 Sobel 演算法。TC01 的數值會每 256 筆重複，因此不能只依靠它；全 0/255 也可能掩蓋某些 tap 錯誤，需搭配 random 和 impulse。

### 9.3 reset_dut

在下降緣將 checking=0、rst=1、i_valid=0，經四個 clock 後在下降緣解除 reset。重新初始化計數與錯誤數，然後 checking=1。刻意在下降緣改變 input/reset，避免和 DUT 正在取樣的上升緣產生 race。各測項有獨立 reset，但 seed 與全局 pass/error 計數保留。

### 9.4 send_image

逐筆在下降緣送 image[k] 並令 i_valid=1，下一個上升緣 DUT 才取樣。Bubble 模式在 k=10、129、256、8192、16383 前插入 3 個無效拍，另每 257 筆插入 1 個無效拍。此設計覆蓋 FILL、STREAM、換列附近、最後真實 pixel 前。正式尺寸下這些位置不重疊：5*3+63=78 個 bubble；第一組 capture 前有 k=10 與 129 各 3 拍，所以 fill_bubble_count=6。最後一筆送完，在下一個下降緣 i_valid=0，等待 DUT 自行 flush。

## 10. Testbench：Monitor 是如何判定正確的？

monitor 使用 `always @(posedge clk)`，在 DUT nonblocking 更新前讀取輸出，與真正下游取樣方式一致。測試刺激都在 negedge 改變，因此正常 RTL 無同緣 input race。

1. 監控啟用且未 reset 時 cycle_count++。
2. i_valid===1 時計入 input_count，保存第一筆與最後一筆的 cycle。
3. 若已開始輸入，且 input_count<=CENTER_DELAY，在無效拍累加 fill_bubble_count。
4. 檢查 o_valid 是否為確定的 0 或 1，X/Z 記錯。
5. o_valid===1 時，若 output_count>=N，判定額外輸出；否則按 output_count 產生 expected window。
6. 比較 `{w0,w1,...,w8} !== {exp_w0,...,exp_w8}`。`!==` 為 case inequality，X/Z 不會因一般 `!=` 的未知結果而被忽略。
7. 第一筆輸出檢查 first_output_cycle-first_input_cycle == LATENCY+fill_bubble_count。
8. 無 bubble 測項確認 cycle_count == last_output_cycle+1，檢查穩態 throughput。
9. 更新 last_output_cycle 及 output_count，直到所有 window 比完。

例如第一組 expected window 的中心 P0，若 DUT w5 誤讀成 P2，72-bit concatenation 比對立即失敗，log 會列出 window index、row/col、expected 與 actual 矩陣。`output_count` 作為 raster index，因此也能發現大多數遺失、重複或重排；當資料內容完全相同時，某些順序錯誤可能不可觀察，故需多種 pattern 與 timing checks。

## 11. Testbench：run_test 與最終結果

`run_test(id,pattern_type,enable_bubble)` 依序 generate_image → reset_dut → send_image → 等待 output_count 到 N 或 timeout → 再觀察 20 拍 → 檢查 input_count、output_count、o_valid、flush latency → 印 summary。

`last_output_cycle-last_input_cycle==LATENCY` 是最後一筆真實 pixel 到最後一組下游取樣的距離。`last_output_cycle-first_input_cycle+1` 是 inclusive processing cycles，乘上 CYCLE 得 TB 定義的處理時間，不包含 reset、各測項間的等待時間；不是正式系統 cost 的測量結果。

在本 RTL 預期：連續輸入 first latency=130，flush latency=130，processing cycles=16514；上述 bubble stimulus 若完整一致，first latency=136，flush latency=130，processing cycles=16592。這些數字是從程式推導，非重新擷取的 log。

```text
128x128 TESTBENCH FINAL RESULT
Passed Tests : 10
Failed Tests : 0
Total Errors : 0
ALL PASS
```

這是使用者回報的結果，對應 10 張影像、163840 組 window、1474560 個 pixel 欄位比較（依前述 TB 未改驗證邏輯為前提）。`NO_BUBBLE` define 會跳過 TC09/10，供 V3 使用。全域 timeout 是額外保護，避免 TB 意外卡住。

### 11.1 目前驗證的限制

- 未在此環境重新執行 ncverilog，亦未取得工作站完整 log、實際波形與 repository 最新 code。
- TB 有檢查 bubble frame 的資料、第一筆及最後一筆時序，但未逐拍比對每個 bubble 的預期 valid 位置；可以增加獨立預期 valid scoreboard。
- 目前只在每張 frame 前 reset，沒有專門的 mid-frame reset 測項，也沒有明確檢查 reset 期間 o_valid 每一拍的值（checking 關閉）。
- DONE 只額外觀察有限拍數，不是形式驗證；PASS 不代表任意輸入與任意尺寸全部正確。
- 4×4、128×128 unit test 不是完整 RGB→Filter→Sobel 系統驗證，也不代表 SDF GLS 或 timing 已通過。

## 12. 波形閱讀與自行 Debug

| 要觀察的情況 | 建議加入波形的訊號 | 應看到的行為 |
|---|---|---|
| Reset | rst,state,input_cnt,step_cnt,window_cnt,o_valid | 清零，IDLE |
| 第一筆 | i_valid,pixel_in,accept_input,shift_en | IDLE 當拍接收 P0 |
| Fill 結束 | step_cnt,window_ready,w4,o_valid | E129 capture；E130 下游取樣 |
| 换列 | row,col,window_cnt,is_left,is_right | col 127→0、row +1 |
| Bubble | i_valid,shift_en,step_cnt,window_ready,o_valid | delay line 停，valid 延一拍清零 |
| Flush | state,input_cnt,step_cnt,shift_data,window_cnt | input_cnt 固定；dummy 0；繼續輸出 |
| Done | state,window_ready,o_valid | 最後一筆送完才停止 |

若全部 window 的位置都差一格，先查 D0/D1 定義與 NBA 取樣；若只有邊界錯，查 row/col 與 masking；若少一筆，查 IDLE 首筆與 DONE 末筆；若 bubble 才失敗，查 shift_en 與 valid 是否同步。

## 13. 下一步最佳化如何對應目前 RTL

| 版本 | 改動 | 驗證重點 |
|---|---|---|
| V1 | reset + enable + bubble 支援 | 保留原始 RTL、TB、log、合成數據 |
| V2 | 移除資料 FF reset，保留控制 reset | 前 frame 殘值、邊界 masking、有效資料不可 X；全部 10 TC |
| V3 | 移除 delay line enable，利用連續 frame | 上游連續性、idle/fill/flush/done 的 control；8 個連續 TC |
| V4（選做） | counter/FSM/row-col 簡化 | 比對 index、數量、時序 |
| V5（選做） | output register 取捨 | 新 latency、整體 timing path、整合 |

V3 不代表把 valid 整個刪掉，亦非只刪除一行 `if(shift_en)` 就必然完成；需確認無效時的資料不會被誤認為有效 frame 資料，且其餘 counter 控制仍正確。V1、V2、V3 的公平效能比較應使用相同的連續輸入 workload、相同 library 與 constraints；V1/V2 的額外 bubble 功能另外驗證。是否真的降低 area、power、clock period，要以 DC 與 GLS 結果為準。最終 cost 是整體系統 cell area × simulation time，不是單一模組的 FF 數或 critical path delay。

## 14. 自我檢查（先自己回答，再看答案）

1. D0 是否為 FF？為什麼 258 個 FF 足夠取得九個 pixel？
2. 為何 input_cnt 需要 15 bits，window_cnt 只要 14 bits？
3. P129 進入時 first window 的九個有效位置為何？
4. 為什麼 row/col 是中心座標，而非輸入 pixel 座標？
5. Bubble 時為何 o_valid 不可保持上一拍的 1？
6. 為何 flush 不看 i_valid？何時結束？
7. 為何 E16512 進 DONE 後，E16513 仍要讓下游取樣？
8. TB 為什麼不複製 DUT 的 delay line 來當 golden model？
9. TB 的 `!==` 與 `!=` 差異是什麼？
10. 為什麼 V3 必須先確認其他組員的輸出連續？

**參考答案：** (1) D0 是當前輸入；固定 tap 最大差為 2W+2。(2) input_cnt 要表示 16384，window_cnt 最大只到 16383。(3) 左上角有效 w4=P0、w5=P1、w7=P128、w8=P129，其餘零。(4) 需遮罩中心的空間鄰居。(5) 避免下游重複取樣。(6) frame 已收完，內部 dummy 推動最後 129 個中心；capture 最後 window 後 DONE。(7) registered output 要在下一個 edge 才被下游接收。(8) 避免相同實作錯誤造成假 PASS。(9) case inequality 可確定識別 X/Z 差異。(10) 無 enable 的 delay line 會把無效拍當作空間相鄰資料，破壞 window。
