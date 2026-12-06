# Window Generator V1 Baseline — 從功能到程式設計

這份指南分成兩部分：先理解 Window Generator 如何產生 3×3 視窗，再理解 Testbench 如何驗證它。建議先讀圖和例子，再對照程式片段，不需要一開始就記住所有訊號。

## 1. 我們完成了哪些事情？

整個 Edge Detection Engine 的資料流如下：

```mermaid
flowchart LR
    A[RGB to Gray] --> B[Window Generator 1]
    B --> C[Mean / Median Filter]
    C --> D[Window Generator 2]
    D --> E[Sobel]
```

Window Generator 的工作是把每拍輸入的一個 8-bit Pixel，轉換成包含九個 Pixel 的 3×3 Window，供後面的 Filter 或 Sobel 使用。兩個 Window Generator 使用相同程式，但各有獨立的暫存器與控制電路。

### RTL 做了什麼？

| 功能 | 簡單說明 |
|---|---|
| Line Storage | 保存之前輸入的 Pixel |
| Window Extraction | 從歷史資料取出九個相鄰 Pixel |
| Zero Padding | 超出影像範圍的位置補零 |
| Fill | 等待第一組 Window 所需的資料到齊 |
| Streaming | 持續產生 Window，每拍最多一組 |
| Valid Bubble | 中途沒有有效輸入時暫停，不打亂資料 |
| Flush | 輸入結束後，繼續送出剩餘 Window |
| Reset / Done | 初始化，完成一張影像後停止 |
| Registered Output | 把 Window 和 Valid 存好，讓下游取樣 |

### Testbench 做了什麼？

TB 自己建立測試影像，逐筆送入 RTL，再利用影像座標計算正確答案。每收到一組有效 Window，就比較九個 Pixel，並檢查輸出數量與時序。

**RTL 是實際要合成的電路；TB 是檢查電路是否正確的考官。** TB 不會被合成。

## 2. 先理解 Window Generator 的目標

假設輸入影像只有 4×4，Pixel 數值如下：

```text
 1  2  3  4
 5  6  7  8
 9 10 11 12
13 14 15 16
```

硬體不是一次收到整張影像，而是每拍依序收到 1、2、3……16。這種由左至右、由上至下的順序稱為 Raster Order。

我們要依序產生以每一個 Pixel 為中心的 Window，例如：

```text
中心 = 1       中心 = 6       中心 = 16
0 0 0          1 2 3          11 12 0
0 1 2          5 6 7          15 16 0
0 5 6          9 10 11         0  0 0
```

每組 Window 都有九個位置。4×4 要輸出 16 組；128×128 要輸出 16,384 組。

觀察中心為 6 的例子：要收到 11 才能知道完整 Window，但此時 1 已經是很久之前的輸入。這就是需要 Line Storage 的原因。

## 3. RTL 資料路徑：如何取得九個 Pixel？

### 3.1 Tapped Delay Line（原始程式 Section 8）

如果保存整張 128×128 影像，需要 131,072 bits。但我們只需要附近三列的資料，因此使用一條固定延遲鏈。

```text
目前輸入 --> [D1] --> [D2] --> ... --> [D258]
   D0
```

D0 是目前的輸入資料，不是 Register。D1 保存上一次有效移動的資料，D2 保存再前一次的資料，以此類推。

```verilog
reg [DATA_WIDTH-1:0] delay_line [1:MAX_DELAY];

always @(posedge clk or posedge rst) begin
    if (rst) begin
        for (i = 1; i <= MAX_DELAY; i = i + 1)
            delay_line[i] <= {DATA_WIDTH{1'b0}};
    end
    else if (shift_en) begin
        delay_line[1] <= shift_data;
        for (i = 2; i <= MAX_DELAY; i = i + 1)
            delay_line[i] <= delay_line[i-1];
    end
end
```

這段程式做三件事：Reset 時清零；shift_en 為 1 時移動；否則保持原值。

`<=` 是 Non-blocking Assignment，所有暫存器讀取上升緣之前的數值，再同時更新。`for` loop 合成時展開成固定的硬體連線，不是用 258 拍執行一次迴圈。

### 3.2 為什麼是 258 個 Register？（Section 1、13）

回到 4×4 範例，當輸入 11 時，要產生中心為 6 的 Window。此時各位置與目前輸入的距離為：

```text
Pixel 數值           Delay Tap
 1  2  3             D10 D9 D8
 5  6  7             D6  D5 D4
 9 10 11             D2  D1 D0
```

每向上一列要回溯 W 筆資料，每向左一格要回溯一筆，W 是影像寬度。所以右下角到左上角相距 2W+2 筆；右下角到中心相距 W+1 筆。

```verilog
localparam MAX_DELAY    = 2 * IMG_WIDTH + 2;
localparam CENTER_DELAY = IMG_WIDTH + 1;
```

將 W=128 代入，就得到九個固定的 Delay Taps：

```text
w0=D258   w1=D257   w2=D256
w3=D130   w4=D129   w5=D128
w6=D2     w7=D1     w8=D0
```

原始程式 Section 13 就是將這些位置接出來，例如：

```verilog
assign raw_w0 = delay_line[2*IMG_WIDTH + 2];
assign raw_w4 = delay_line[IMG_WIDTH + 1];
assign raw_w8 = shift_data;
```

這些是固定接線，不需要動態搜尋資料。其餘沒有直接接出的暫存器仍需要保留，讓資料能繼續移動到其他 tap。

一條 Delay Line 的儲存量是 258×8=2,064 bits，不含控制電路和輸出暫存器。

### 3.3 為什麼第一組 Window 不必等 258 筆？

左上角的上方和左方原本就應該是零，所以第一組只需要 P0、P1、P128、P129（P0 是第一個 Pixel）。當 P129 準備進入電路，之前的 129 筆歷史資料已經存在，便能產生第一組 Window。

## 4. RTL 如何處理 Zero Padding？

### 4.1 為什麼不能直接輸出九個 Tap？

Delay Line 只知道 Pixel 的輸入順序，不知道影像何時換列。例如 4×4 影像的右上角 4，下一筆是 5，但 5 其實在下一列的左邊，不是 4 的右方鄰居。

因此需要根據 Window 中心的位置，判斷哪些 raw pixel 應該被替換成零。

### 4.2 如何知道中心的位置？（Section 11、12）

`row`、`col` 追蹤的是**正在準備產生的 Window 中心**，不是最新輸入的位置。

每產生一組新 Window，col 就加一。若 col 已到最後一欄，則歸零、row 加一。以下是簡化節錄，原程式另有 reset 與最後一組的判斷：

```verilog
if (col == IMG_WIDTH - 1) begin
    col <= 0;
    row <= row + 1'b1;
end
else begin
    col <= col + 1'b1;
end
```

獨立的 Row / Column Counter 也能支援非 2 次方的影像寬度，而不必使用除法器。

### 4.3 怎麼補零？（Section 14、15）

```verilog
assign is_top    = (row == 0);
assign is_bottom = (row == IMG_HEIGHT - 1);
assign is_left   = (col == 0);
assign is_right  = (col == IMG_WIDTH - 1);

assign padded_w0 = (is_top || is_left) ?
                   {DATA_WIDTH{1'b0}} : raw_w0;
assign padded_w4 = raw_w4;
```

`? :` 是選擇器：若條件成立就選零，否則保留原來的 Pixel。w4 是中心，因此永遠不需要補零。

| 位置 | 補零條件 |
|---|---|
| w0 | 上或左邊界 |
| w1 | 上邊界 |
| w2 | 上或右邊界 |
| w3 | 左邊界 |
| w4 | 不補零 |
| w5 | 右邊界 |
| w6 | 下或左邊界 |
| w7 | 下邊界 |
| w8 | 下或右邊界 |

這就是 Boundary Masking。我們不是真的將 128×128 影像擴充成 130×130，因此不必為每一列的額外 padding pixel 插入週期。

## 5. RTL 控制電路：何時移動、何時輸出？

### 5.1 FSM 的五個階段（Section 2、4、5）

```mermaid
flowchart TD
 I[IDLE 等待第一筆] -->|收到第一筆| F[FILL 累積歷史資料]
 F -->|歷史資料足夠| S[STREAM 持續產生 Window]
 S -->|最後一筆真實輸入| L[FLUSH 處理剩餘 Window]
 L -->|最後一組存入暫存器| D[DONE 等待 Reset]
```

這是 128×128 的正常流程。Reset 可從任何狀態回到 IDLE；原始程式也保留 FILL 直接轉 FLUSH 的分支。

| State | 目的 |
|---|---|
| IDLE | 等上游開始送資料，第一筆當拍就接收 |
| FILL | 歷史資料不足，先只接收 Pixel |
| STREAM | 一邊接收，一邊產生 Window |
| FLUSH | 真實輸入結束，繼續推動剩餘資料 |
| DONE | 不再生成新 Window，避免超出一張影像 |

`state` 是儲存目前狀態的暫存器；`next_state` 是組合邏輯判斷的下一個狀態。兩個 always block 分別處理狀態記憶與轉移條件。

### 5.2 為什麼需要三個 Counter？（Section 9～12）

| Counter | 數的是什麼？ | 加一的條件 |
|---|---|---|
| input_cnt | 已收到的真實 Pixel 數量 | accept_input |
| step_cnt | Delay Line 已移動幾次（包括 Dummy） | shift_en |
| window_cnt | 待產生 Window 的中心編號 | window_ready，最後一組不再增加 |

例如輸入結束時，input_cnt=16384，但還有 Window 沒有輸出，step_cnt 仍須增加。因此這三者的意義不同。

正式尺寸下，input_cnt、step_cnt 各需 15 bits（最大值分別為 16384、16513）；window_cnt 為 14 bits（0～16383）；row、col 各 7 bits。Section 1 的 clog2 函數是在設計展開時算所需位寬，不是每拍運算的硬體。

### 5.3 最重要的三個控制訊號（Section 6）

```verilog
assign accept_input = !rst && receiving && i_valid &&
                      (input_cnt < FRAME_SIZE);
assign shift_en = !rst && (accept_input || flushing);
assign window_ready = shift_en &&
                      (step_cnt >= CENTER_DELAY) && !done;
```

依序問三個問題：這拍是否接收真實 Pixel？這拍是否需要移動 Delay Line？這拍是否具備產生新 Window 的條件？

| 情況 | accept_input | shift_en | window_ready |
|---|---:|---:|---:|
| 等待輸入 | 0 | 0 | 0 |
| 有輸入，但歷史不足 | 1 | 1 | 0 |
| 正常 Streaming | 1 | 1 | 1 |
| 中途 Bubble | 0 | 0 | 0 |
| Flush（128×128） | 0 | 1 | 1 |
| Done | 0 | 0 | 0 |

receiving 包含 IDLE、FILL、STREAM，因為不能等到離開 IDLE 才接收第一筆資料。

### 5.4 為什麼需要 Flush？（Section 5、7）

當最後一筆 P16383 進入電路時，正在生成的中心是 P16254，還有 129 組 Window 沒有生成。

```verilog
assign shift_data = flushing ? {DATA_WIDTH{1'b0}} : pixel_in;
```

所以我們在 FLUSH 階段自行送入 129 筆 Dummy Zero，讓 Delay Line 繼續移動，直到最後一組 Window。這些 Dummy 不計入 input_cnt。

注意：Dummy Zero 是為了推動歷史資料；Boundary Masking 才是決定哪些位置需要補零的機制。

## 6. RTL 如何確保時序正確？

### 6.1 Window Output Register（Section 16、17）

以下以 w4 為例，其餘八個位置採用相同寫法。

```verilog
always @(posedge clk or posedge rst) begin
    if (rst)
        w4 <= 0;
    else if (window_ready)
        w4 <= padded_w4;
end

always @(posedge clk or posedge rst) begin
    if (rst)
        o_valid <= 1'b0;
    else
        o_valid <= window_ready;
end
```

九個輸出共有 72-bit Register，另外有 1-bit Valid Register。好處是 Window Generator 與下游 Filter 有明確的 Pipeline Boundary，也可能避免兩者的組合路徑串接過長。

Delay Line、Counter、Output Register 在同一上升緣使用更新前的資料，所以即使它們同時更新，也不會將 Window 取錯一格。

### 6.2 完整時序（128×128、沒有 Bubble）

E0 表示取樣第一個有效輸入的上升緣。

| 上升緣 | 事件 |
|---|---|
| E0 | 接收 P0 |
| E128 | 接收 P128，歷史資料已足夠 |
| E129 | 接收 P129，存入中心 P0 的 Window |
| E130 | 下游取樣第一組 Window |
| E16383 | 接收最後一筆真實輸入 |
| E16384 | 開始 Dummy Shift |
| E16512 | 最後一組存入 Output Register，進入 DONE |
| E16513 | 下游取樣最後一組，該緣後 o_valid 清零 |

因此第一組 Latency 是 130 cycles，穩態吞吐量為每拍一組。DONE 不可直接取消已存好的最後一筆輸出。

### 6.3 Valid Bubble 如何處理？

共同 v2 規格要求連續輸出，但 V1 額外支援 Bubble，作為初期整合的備案及後續最佳化比較基準。

當接收階段 i_valid=0，Delay Line 和相關 Counter 暫停，但上一拍已存好的 Window 仍可由下游取樣。

以 4×4 為例，W0 代表中心 P0 的 Window：

| 上升緣 | E5 | E6 | E7 | E8 | E9 |
|---|---|---|---|---|---|
| 輸入 | P5 | P6 | 無效 | P7 | P8 |
| window_ready（緣前） | 1 | 1 | 0 | 1 | 1 |
| 下游取樣 | 無 | W0 | W1 | 無 | W2 |

為什麼 o_valid 必須每拍更新？如果 Bubble 時還保留之前的 1，下游就會重複接收同一組資料。資料可以保持，Valid 卻不能錯誤地保持為 1。

## 7. Testbench：如何知道電路真的正確？

### 7.1 整體測試流程

```mermaid
flowchart TD
 A[建立測試影像] --> B[Reset DUT]
 B --> C[逐拍送入 Pixel]
 C --> D[DUT 產生 Window]
 A --> E[座標查詢正確 Window]
 D --> F[比較九個 Pixel]
 E --> F
 F --> G[檢查數量和時序]
 G --> H[PASS 或 FAIL]
```

DUT 是 Design Under Test，也就是我們要驗證的 Window Generator。TB 自己計算正確答案，不必依賴 DUT 的內部 Counter。

### 7.2 建立影像並輸入（generate_image、reset_dut、send_image）

TB 用 `image[0:FRAME_SIZE-1]` 保存整張影像。generate_image 依測項填入遞增值、亂數、全零等資料。reset_dut 在下降緣 assert reset，維持四拍後解除，再初始化 TB 的計數器。

send_image 在每個下降緣更新 pixel_in 和 i_valid，讓 DUT 在下一個上升緣穩定取樣，避免模擬中的 race condition。Bubble 測項會插入無效拍，再繼續送原本等待傳送的 Pixel，不會刪除它。

### 7.3 如何產生正確答案？（get_pixel、generate_expected_window）

```verilog
function [DATA_WIDTH-1:0] get_pixel;
    input integer r;
    input integer c;
    begin
        if ((r < 0) || (r >= IMG_HEIGHT) ||
            (c < 0) || (c >= IMG_WIDTH))
            get_pixel = {DATA_WIDTH{1'b0}};
        else
            get_pixel = image[r * IMG_WIDTH + c];
    end
endfunction
```

這個 function 直接根據座標取得影像資料，越界時回傳零。generate_expected_window 再依中心編號算出 row、col，並呼叫 get_pixel 九次。

```verilog
r = index / IMG_WIDTH;
c = index % IMG_WIDTH;
exp_w0 = get_pixel(r-1, c-1);
exp_w4 = get_pixel(r, c);
exp_w8 = get_pixel(r+1, c+1);
```

例如 4×4 中心 6 的 index=5，row=1、col=1，左上查 (0,0) 得到 1，右下查 (2,2) 得到 11。

**DUT 使用 Delay Line；TB 使用座標查表。** 刻意採用不同方式，才能降低兩者犯相同設計錯誤的機會。TB 的完整影像陣列及除法不會增加 DUT 合成面積。

### 7.4 如何判斷 PASS 或 FAIL？（posedge Monitor）

每個上升緣，Monitor 檢查 i_valid 和 o_valid。i_valid=1 就增加輸入計數；o_valid=1 就用 output_count 算出預期 Window，並比較九個 Pixel。

```verilog
if ({w0,w1,w2,w3,w4,w5,w6,w7,w8} !==
    {exp_w0,exp_w1,exp_w2,exp_w3,exp_w4,
     exp_w5,exp_w6,exp_w7,exp_w8}) begin
    error_count = error_count + 1;
end
```

這是將九個 8-bit Pixel 合成 72 bits 一次比對。使用 `!==`，可以把未知值 X/Z 也判定為不符。每比完一組有效輸出，就讓 output_count 加一，下一組檢查下一個中心位置。

此外也檢查第一筆 Latency、連續輸入時的輸出連續性、未知 Valid，以及是否出現多餘的輸出。

### 7.5 十個測項及其目的

| TC | 輸入影像 | 驗證目的 |
|---|---|---|
| 01 | 遞增值 | Tap 與順序 |
| 02 | Random | 降低規律資料掩蓋錯誤的可能 |
| 03 | 全 255 | 清楚辨識補零位置 |
| 04 | 全零 | 零值與上一張影像的影響 |
| 05 | 棋盤格 | 相鄰位置 |
| 06 | 垂直邊緣 | Column 方向變化 |
| 07 | 水平邊緣 | Row 方向變化 |
| 08 | 四角與中心單點 | 特定位置的對應 |
| 09 | 遞增值 + Bubble | 暫停後的資料順序 |
| 10 | Random + Bubble | 隨機資料與暫停同時出現 |

run_test 串起建立影像、Reset、送資料、等待輸出及檢查。輸入完畢後最多等 1000 拍，完成後再監控 20 拍是否出現額外輸出，最後印出每個測項的結果。

### 7.6 目前的驗證結果

使用者回報的工作站結果：

```text
Passed Tests : 10
Failed Tests : 0
Total Errors : 0
ALL PASS
```

若 TB 與先前提供的十測項版本一致，代表共比較 163,840 組 Window、1,474,560 個 Pixel 欄位。無 Bubble 時預期 First / Flush Latency 都是 130 拍；原 TB 的 Bubble 模式共插入 78 拍，其中第一組生成前有 6 拍，因此預期 First Latency=136 拍。這些時序數字是從程式推導，不是另行擷取的實測紀錄。

目前 TB 沒有專門測試 mid-frame reset，也沒有逐拍獨立比對所有 Bubble 的 Valid 時序。RTL Unit Test PASS 不等於已通過整體系統或 GLS。

## 8. 為什麼之後可以最佳化？

| V1 目前的做法 | 目前保留的原因 | 之後研究方向 |
|---|---|---|
| Data Reset | 初始化清楚、方便除錯 | V2：無效歷史資料不被使用時，移除資料 Reset |
| Shift Enable | 支援 Bubble | V3：確認上游連續後移除 Delay Line Enable |
| 多個 Counter | 各功能分開，容易觀察 | 合併重複的計數資訊 |
| Registered Output | 清楚的 Pipeline Boundary | 比較保留或移除的 Area、Timing |

兩個 Window Generator 共使用 4128 個 Delay Line 資料位元，所以移除大量 FF 的額外控制邏輯可能比減少幾個 Counter 更有效。但實際結果要看 TSMC13 合成報告，不能將位元數直接視為 Gate Count。

V2 仍須通過十個測項；V3 不支援 Bubble，可利用原 128×128 TB 的 NO_BUBBLE define 執行八個連續輸入測項，並確認整體系統連續性。

## 9. 對照程式碼的閱讀順序

| 先理解的概念 | 原始 RTL 區塊 |
|---|---|
| 保存、取得 Pixel | Section 8、13 |
| 中心座標及補零 | Section 11、12、14、15 |
| 開始、停止及控制 | Section 2、4～7、9、10 |
| 輸出與 Valid | Section 16、17 |
| 參數及訊號宣告 | Section 1、3 |

TB 建議閱讀順序：generate_image → send_image → get_pixel → generate_expected_window → Monitor → run_test → main initial。

看波形時，先選 clk、rst、i_valid、pixel_in、w4、o_valid；再加入 state、step_cnt、window_cnt、row、col、shift_en、window_ready。先觀察第一組、換列、Bubble、最後一組，不必同時展開所有暫存器。

### 最後確認自己懂了哪些事

- 為什麼需要 258 個 Delay Register，卻只要到 P129 就能形成第一組 Window？
- 為什麼 Zero Padding 要使用中心座標，而不是目前輸入的座標？
- 為什麼 Flush 時 input_cnt 不增加，但 step_cnt 增加？
- 為什麼 Bubble 時資料能保持，但 o_valid 必須更新？
- 為什麼 TB 刻意使用不同於 DUT 的座標查表方法？

能用自己的話解釋這五個問題，就掌握了本版的主要設計原理。

---

**版本與範圍：** 本文 RTL 以使用者此次貼上的完整 17 區塊程式為準；TB 以先前對話提供的獨立 128×128 十測項版本為準。已查閱 GitHub feat/c，當時 RTL/window_generator.v 與 Unit_Test/tb_window_generator.v 仍為 skeleton，不能視為工作站完整版本。未修改 RTL、TB，亦未重新執行模擬或合成。GLS 時應確認 netlist、SDF、TSMC13 cell model 和 TB/SDC 週期相符；原 TB 使用 CYCLE/2，若改成奇數整數週期須注意截位，可改為 CYCLE/2.0。

