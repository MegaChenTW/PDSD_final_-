# Dual V4.5 Full-chip Setup Timing 分析

## 1. Executive Summary

**正式候選 Dual V4.5 + A pipe3 + Registered Top @ 4.75 ns 的最差 setup slack 為 +0.00505 ns。** 瓶頸出現在 **WG1 → Median Column Sorting**，從 WG1 的 window tap 經欄內排序，再做跨欄比較和選擇。整條路徑有 20 級組合邏輯。

| 模組 | 最先要看的瓶頸 | 既有 4.75 ns setup slack |
| --- | --- | ---: |
| Median | WG1 → 欄內排序與 High 的跨欄取最小 | **+0.00505 ns** |
| Sobel | Gx／Gy 最終加法與 threshold | +0.04889 ns |
| Mean | ×7 的 shift/subtract 進位鏈 | +0.05907 ns |
| RGB | Top → RGB 的 Blue ×29，以及 RGB 內部的末級加減 | +0.06975／+0.08943 ns |
| WG1／WG2 | Column Counter Feedback | 各 +2.35749 ns |
| Top-level Control | Filter Valid 經 Mode MUX 進 WG2 座標控制 | +2.48402 ns |

- **3.0 ns 與 2.5 ns**：Median、Sobel、RGB、Mean 同時有路徑需要縮短。2.5 ns 時還要處理 **WG1 → Mean**，兩顆 WG 自身在固定映射下各僅剩 **+0.10749 ns**。
- **2.0 ns 與 1.5 ns**：WG 計數、FSM、padding 和跨模組 valid 也會限制週期。1.5 ns 時，外部 mode 和 top 輸出路徑也超出預算。
- 上述 4.75 ns 數據來自既有 DDC 的 STA。較短週期皆為固定映射估算。這次只重整文件。

## 2. Full-chip 功能路徑群瓶頸排名

下表依 **4.75 ns Setup Slack 由小到大**排列。每列是已擷取路徑中，同一功能群的最差代表。Arrival、Slack 和 Logic Depth 取自既有 STA。Zero-slack Clock Period 以同一映射推算。

| Rank | Module／Boundary | Operation | Arrival Time（ns） | Setup Slack（ns） | Zero-slack Clock Period（ns） | Logic Depth |
| ---: | --- | --- | ---: | ---: | ---: | ---: |
| 1 | Median · WG1 → Median | Median Column Sorting → Min of Column Highs | 4.88477 | +0.00505 | 4.74495 | 20 |
| 2 | Median · WG1 → Median | Median Column Sorting → Max of Column Lows | 4.83096 | +0.01655 | 4.73345 | 21 |
| 3 | Sobel | Final Addition and Threshold · Gy | 4.81430 | +0.04889 | 4.70111 | 11 |
| 4 | Sobel | Final Addition and Threshold · Gx | 4.81430 | +0.04889 | 4.70111 | 11 |
| 5 | Mean | Multiply by 7 · Shift/Subtract | 4.86192 | +0.05907 | 4.69093 | 14 |
| 6 | RGB · Top → RGB | Blue ×29 | 4.83423 | +0.06975 | 4.68025 | 12 |
| 7 | RGB | Final Addition/Subtraction and Truncation | 4.80409 | +0.08943 | 4.66057 | 25 |
| 8 | Median · WG1 → Median | Median Column Sorting → Median of Column Middles | 4.77477 | +0.09102 | 4.65898 | 20 |
| 9 | Mean | Carry-save Row Merge and Bias | 4.75055 | +0.13492 | 4.61508 | 11 |
| 10 | Sobel | Opposite-pixel Difference Sum | 4.51938 | +0.40177 | 4.34823 | 9 |
| 11 | RGB | (R + 2G) ×77 | 4.49041 | +0.44258 | 4.30742 | 14 |
| 12 | Sobel | Opposite-pixel Difference Subtraction | 4.46331 | +0.45786 | 4.29214 | 10 |
| 13 | Mean | Multiply by 65 and Truncate | 4.10125 | +0.78623 | 3.96377 | 18 |
| 14 | Sobel · WG2 → Sobel | First-stage Pixel Subtraction | 3.85676 | +1.06841 | 3.68159 | 9 |
| 15 | RGB · Top → RGB | R + 2G | 3.45372 | +1.45352 | 3.29648 | 8 |
| 16 | Mean · WG1 → Mean | Window Compression | 2.75513 | +2.13260 | 2.61740 | 8 |
| 17 | WG1 | Column Counter Feedback | 2.58224 | +2.35749 | 2.39251 | 7 |
| 18 | WG2 | Column Counter Feedback | 2.58224 | +2.35749 | 2.39251 | 7 |
| 19 | Median | Final Median-of-three | 2.40368 | +2.47685 | 2.27315 | 11 |
| 20 | Top · Filter → WG2 | Mode Valid MUX → WG2 Counter | 2.45571 | +2.48402 | 2.26598 | 8 |
| 21 | WG1 | Boundary Decode → FSM | 2.44966 | +2.49007 | 2.25993 | 9 |
| 22 | WG2 | Boundary Decode → FSM | 2.44966 | +2.49007 | 2.25993 | 9 |
| 23 | WG1 | Zero-padding Mask → Window Register | 2.28630 | +2.50691 | 2.24309 | 3 |
| 24 | WG1 | Step Counter Feedback | 2.40399 | +2.53592 | 2.21408 | 8 |
| 25 | WG2 | Step Counter Feedback | 2.40399 | +2.53592 | 2.21408 | 8 |
| 26 | WG2 | Zero-padding Mask → Window Register | 2.25381 | +2.55171 | 2.19829 | 3 |
| 27 | WG1 | Row Counter Feedback | 2.33935 | +2.60038 | 2.14962 | 7 |
| 28 | WG2 | Row Counter Feedback | 2.33935 | +2.60038 | 2.14962 | 7 |
| 29 | RGB → WG1 | Gray Valid → WG1 FSM | 2.26376 | +2.67596 | 2.07404 | 8 |
| 30 | Top → WG2 | External Mode → WG2 FSM | 2.15259 | +2.78714 | 1.96286 | 10 |
| 31 | Top → WG1 | Reset Data Cone → WG1 FSM | 2.08120 | +2.85853 | 1.89147 | 8 |
| 32 | Top | Registered Edge → Output Port | 1.63583 | +3.01417 | 1.73583 | 1 |
| 33 | Top · Filter → WG2 | Mode Pixel Data MUX | 1.03739 | +3.85432 | 0.89568 | 1 |
| 34 | WG1 → Median | Window Valid Handoff | 0.99882 | +3.94208 | 0.80792 | 0 |
| 35 | Median | Stage Valid Handoff | 0.98676 | +3.95617 | 0.79383 | 0 |
| 36 | WG1 | Delay Line · Adjacent DFFs | 0.76366 | +4.12738 | 0.62262 | 0 |
| 37 | WG2 | Delay Line · Adjacent DFFs | 0.74252 | +4.15279 | 0.59721 | 0 |
| 38 | Top | External RGB → Input Register | 0.50106 | +4.40951 | 0.34049 | 0 |

### 與原始 STA Top 50 的差別

原始 Top 50 允許同一 endpoint 出現多條 timing arcs，50 條全落在 Median S1 的 `min_high_q` 網路。每個 endpoint 只取最差一條時，Median S1 仍有 24 條，High→Min、Low→Max、Middle→Median 各 8 條。其餘為 Sobel 17 條（最終 X／Y 各 8、差分歸併 1）、RGB 5 條（×29 有 2、最終加減 3）、Mean 4 條（×7 和 carry-save 歸併各 2）。兩份原始榜和 38 群的完整來源均可在附錄回查。

## 3. 模組內部路徑與改善方向

各表以內部 setup slack 排名。進出模組的路徑集中在第 4 節。

### 3.1 RGB

| Operation | Setup Slack（ns） | Logic Depth | 全晶片功能排名 |
| --- | ---: | ---: | ---: |
| Final Addition/Subtraction and Truncation | +0.08943 | 25 | 7 |
| (R + 2G) ×77 | +0.44258 | 14 | 11 |

- **RTL 對應**：RGB Stage 3 計算 `p77 + p29 − 4G`，再擷取 `[15:8]`。這條路徑穿過 DesignWare 內 25 級 leaf logic。Stage 2 的 `77 × (R + 2G)` 也需經常數乘法的部分積和 carry 網路。
- **切割位置**：Stage 3 可試在部分和與末段 carry 之間切級，或用 carry-save 重排加減。×77 可分開部分積壓縮與最後進位。平行支路及 valid 要對齊，保留高位擷取與原本精確截斷。Stage 1 的 ×29 與 R+2G 由 top 暫存起跑，見第 4 節。

### 3.2 Window Generator · WG1／WG2

| WG1 Operation | Setup Slack（ns） | Zero-slack Clock Period（ns） |
| --- | ---: | ---: |
| Column Counter Feedback | +2.35749 | 2.39251 |
| Boundary Decode → FSM | +2.49007 | 2.25993 |
| Zero-padding Mask → Window Register | +2.50691 | 2.24309 |
| Step Counter Feedback | +2.53592 | 2.21408 |
| Row Counter Feedback | +2.60038 | 2.14962 |
| Delay Line · Adjacent DFFs | +4.12738 | 0.62262 |

| WG2 Operation | Setup Slack（ns） | Zero-slack Clock Period（ns） |
| --- | ---: | ---: |
| Column Counter Feedback | +2.35749 | 2.39251 |
| Boundary Decode → FSM | +2.49007 | 2.25993 |
| Step Counter Feedback | +2.53592 | 2.21408 |
| Zero-padding Mask → Window Register | +2.55171 | 2.19829 |
| Row Counter Feedback | +2.60038 | 2.14962 |
| Delay Line · Adjacent DFFs | +4.15279 | 0.59721 |

- **RTL 對應**：Column Counter Feedback 包含 column 計數、邊界偵測及 `window_ready` 條件。這是每拍座標更新或清零的循環相依。相鄰 delay-line DFF 的連接在現有映射中仍有較多餘裕。
- **改善位置**：可提前維護邊界旗標，或重構遞增／清零回授。Padding 可評估預解碼。一般的資料 pipeline 會改變回授更新時點，應保留 FILL、STREAM、FLUSH 的每拍座標、window 與 valid 對齊。
- **週期限制**：以同一份映射看，兩顆 WG 的內部下限均為 **2.39251 ns**，2.5 ns 尚有 **+0.10749 ns**，2.0 ns 時 column、row、step、FSM、padding 都超出預算。這個下限只計 WG 內部 setup。跨模組及重新映射的結果另有各自的限制。

### 3.3 Mean

| Operation | Setup Slack（ns） | Logic Depth | 全晶片功能排名 |
| --- | ---: | ---: | ---: |
| Multiply by 7 · Shift/Subtract | +0.05907 | 14 | 5 |
| Carry-save Row Merge and Bias | +0.13492 | 11 | 9 |
| Multiply by 65 and Truncate | +0.78623 | 18 | 13 |

- **RTL 對應**：Stage 3 的 ×7 以 `8x−x` 實作。最差路徑串過 9 個全加器 carry outputs，再經 OR／XNOR。Stage 2 的 carry-save 歸併與 bias 加 1，以及 Stage 4 的 ×65（`64x+x`）各有獨立瓶頸。
- **切割位置**：可拆 carry/borrow、分段部分和或調整加減表示。應保留精確整數除以 9、最後截斷及 valid。Stage 1 的 window 壓縮是 WG1 → Mean 路徑，見第 4 節。

### 3.4 Median

| Operation | Setup Slack（ns） | Logic Depth | 全晶片功能排名 |
| --- | ---: | ---: | ---: |
| Final Median-of-three | +2.47685 | 11 | 19 |
| Stage Valid Handoff | +3.95617 | 0 | 35 |

- **RTL 對應**：內部最慢是 Stage 2 的 `median3(max_low_q, med_mid_q, min_high_q)`，由比較網路選出最終像素。第一級的欄內 `sort3` 與跨欄歸約從 WG1 暫存發射，屬於跨模組路徑，同時也是全晶片最差。
- **切割位置**：Stage 2 可視預算將比較結果與資料先暫存，再做選擇。優先處理第 4 節的 Median Column Sorting，三組中間值及 valid 一起對齊，保持等值比較結果。

### 3.5 Sobel

| Operation | Setup Slack（ns） | Logic Depth | 全晶片功能排名 |
| --- | ---: | ---: | ---: |
| Final Addition and Threshold · Gy | +0.04889 | 11 | 3 |
| Final Addition and Threshold · Gx | +0.04889 | 11 | 4 |
| Opposite-pixel Difference Sum | +0.40177 | 9 | 10 |
| Opposite-pixel Difference Subtraction | +0.45786 | 10 | 12 |

- **RTL 對應**：Stage 3 將前級差分結果加成 Gx／Gy，再做嚴格 ±128 threshold。Gx 和 Gy 同樣緊。Stage 2 合成正反對角差分，仍有 carry 路徑。Stage 1 像素減法由 WG2 暫存發射。
- **切割位置**：可在最終 Gx／Gy 加法與 threshold 間切級。再縮時時需分別檢查 Stage 2 歸併和 Stage 1 減法，維持有號擴展、兩軸 valid 對齊與 threshold 邊界。

### 3.6 Top-level Control 與 I/O

| Operation | Setup Slack（ns） | Zero-slack Clock Period（ns） |
| --- | ---: | ---: |
| Registered Edge → Output Port | +3.01417 | 1.73583 |
| Registered o_valid → Output Port | +3.14321 | 1.60679 |
| External RGB → Input Register | +4.40951 | 0.34049 |

- **RTL 對應**：Registered Top 暫存 `rgb_in`、`i_valid` 與 Sobel 的輸出資料及 valid。Top 的 mode MUX 同時選擇 filter data 和 valid。MUX 送往 WG2 的 valid 與座標控制形成最差的 top control 路徑，詳見下節。
- **改善位置**：若 mode MUX 邊界需要加級，應一起暫存 data、valid 並保留框內 mode 的取樣關係。輸出 port 的限制另受既有 I/O 時序和負載影響，不能只用模組內部的切級方式評估。

## 4. 跨模組路徑

| Operation／Boundary | Setup Slack（ns） | Zero-slack Clock Period（ns） | RTL 對應及可能的切割位置 |
| --- | ---: | ---: | --- |
| WG1 → Median Column Sorting · High→Min | +0.00505 | 4.74495 | 三欄 `sort3` 之後接 `min2` 歸約。可在欄內排序與跨欄歸約間放一級。 |
| WG1 → Median Column Sorting · Low→Max | +0.01655 | 4.73345 | 同一組 `sort3` 後接 `max2`。應與 High 和 Middle 支路一併切級。 |
| Top RGB Register → Blue ×29 | +0.06975 | 4.68025 | RGB Stage 1，從 top 的 B 色彩位元進常數乘法。可切部分積壓縮與最後 carry。 |
| WG1 → Median Column Sorting · Middle→Median | +0.09102 | 4.65898 | 欄中位數再經跨欄 `median3`。資料及 valid 和 High／Low 同步延遲。 |
| WG2 → Sobel First-stage Pixel Subtraction | +1.06841 | 3.68159 | 四組像素差的第一級。可拆減法 carry／borrow 或用分組 carry，四支路保持同拍。 |
| Top RGB Register → R + 2G | +1.45352 | 3.29648 | RGB Stage 1 的另一支路。若改加法或分段，要和 B、4G 支路對齊。 |
| WG1 → Mean Window Compression | +2.13260 | 2.61740 | 9 個 tap 壓縮為兩列 partial sums。可在壓縮級間切，保留兩列與 valid 對齊。 |
| Mean Valid → WG2 Counter | +2.48402 | 2.26598 | Mode MUX 後接 WG2 座標控制。可在 WG2 邊界同步註冊 data/valid。 |
| Median Valid → WG2 Counter | +2.51258 | 2.23742 | 同一 Mode MUX 的另一支路。要保留 Mean／Median 原有的 valid 對應關係。 |
| RGB Gray Valid → WG1 FSM | +2.67596 | 2.07404 | Valid 經 WG1 控制解碼。若切邊界，應同步移動 pixel data 和 valid。 |
| External Mode → WG2 FSM | +2.78714 | 1.96286 | Top 模式選擇經 WG2 控制到 FSM。縮時需同時看 I/O 時序和框內 mode。 |
| External Reset Data Cone → WG1 FSM | +2.85853 | 1.89147 | STA 報出的同步資料路徑部分。Reset 解除另需檢查 recovery／removal。 |
| Mean Pixel Data MUX → WG2 Delay Line | +3.85432 | 0.89568 | 組合深度 1，data MUX 本身仍有餘裕。 |
| Median Pixel Data MUX → WG2 Delay Line | +3.90431 | 0.84569 | 組合深度 1。同一邊界的實際瓶頸在 valid 進控制邏輯。 |

最差的 Median 路徑跨 **20 級**，Gate-level 上經 AOI／OAI 比較網路、選擇器和最後的 NAND。只拆 High→Min 仍會留下 Low→Max 與 Middle→Median 的相近限制。各條完整的暫存器、pin 與 gate 路徑保留在附錄報告及 CSV。

## 5. 目標週期分析

本節對照的是**固定映射推估**。基準的 4.75 ns 數據在第 2 節。保留同一 library、負載、連線估計及約束值，已擷取的 setup 路徑均由 0 ns launch 至 4.75 ns capture。零 slack 週期為 `4.75 − 原 slack`，目標 slack 為 `原 slack + 目標週期 − 4.75`。負數是還需補回的 setup 預算。這四個週期沒有重新執行 STA 或合成。

| 路徑群最慢代表 | 零 slack 週期（ns） | @ 3.0 | @ 2.5 | @ 2.0 | @ 1.5 |
| --- | ---: | ---: | ---: | ---: | ---: |
| WG1 → Median 第 1 級 | 4.74495 | −1.745 | −2.245 | −2.745 | −3.245 |
| Sobel 最終加法與 threshold | 4.70111 | −1.701 | −2.201 | −2.701 | −3.201 |
| Mean ×7 | 4.69093 | −1.691 | −2.191 | −2.691 | −3.191 |
| Top RGB 暫存 → RGB ×29 | 4.68025 | −1.680 | −2.180 | −2.680 | −3.180 |
| RGB 最後加減 | 4.66057 | −1.661 | −2.161 | −2.661 | −3.161 |
| Mean carry-save 歸併及 +1 | 4.61508 | −1.615 | −2.115 | −2.615 | −3.115 |
| Sobel 差分加減 | 4.34823 | −1.348 | −1.848 | −2.348 | −2.848 |
| RGB ×77 | 4.30742 | −1.307 | −1.807 | −2.307 | −2.807 |
| Mean ×65 | 3.96377 | −0.964 | −1.464 | −1.964 | −2.464 |
| WG2 → Sobel 減法 | 3.68159 | −0.682 | −1.182 | −1.682 | −2.182 |
| Top RGB 暫存 → R + 2G | 3.29648 | −0.296 | −0.796 | −1.296 | −1.796 |
| WG1 → Mean 壓縮 | 2.61740 | +0.383 | −0.117 | −0.617 | −1.117 |
| WG1／WG2 內部 column feedback | 2.39251 | +0.607 | +0.107 | −0.393 | −0.893 |
| Median 最後 median3 | 2.27315 | +0.727 | +0.227 | −0.273 | −0.773 |
| Filter valid → WG2（Top MUX） | 2.26598 | +0.734 | +0.234 | −0.266 | −0.766 |
| RGB valid → WG1 控制 | 2.07404 | +0.926 | +0.426 | −0.074 | −0.574 |
| Top mode → WG2 | 1.96286 | +1.037 | +0.537 | +0.037 | −0.463 |
| Top edge 資料 → 輸出 port | 1.73583 | +1.264 | +0.764 | +0.264 | −0.236 |
| Top o_valid 暫存 → 輸出 port | 1.60679 | +1.393 | +0.893 | +0.393 | −0.107 |

1. **3.0 ns**：必須處理 Median S1、RGB 的 ×29／R+2G／×77／末段加減、Mean 的歸併／×7／×65、Sobel 的 S1 減法／S2 差分合成／S3 加法和門檻。Median S1 缺 **1.745 ns**，Sobel S3、Mean ×7、RGB ×29 各缺約 **1.68～1.70 ns**。
2. **2.5 ns**：除上述路徑，WG1 → Mean 的第一級壓縮也缺 **0.117 ns**。兩顆 WG 內部目前皆為正估算 slack，但只剩 0.107 ns，若重切其它模組改變負載，仍需重查 WG。
3. **2.0 ns**：WG 控制及 padding、Median S2、RGB valid → WG1、兩個 filter 的 valid 經 top MUX → WG2 都進入限制。算術分段要和控制前瞻、資料／valid 對齊一起評估。此時 mode → WG2 的外部 setup 估算只有 **+0.037 ns**。
4. **1.5 ns**：現有算術與 WG 控制之外，top mode → WG2、edge_x／edge_y 到輸出，以及 o_valid 輸出也超出預算。需同時評估 top MUX／FSM 邊界、輸出負載與正式 I/O 時序，並檢查每條新增 pipeline 的 latency 與 frame 邊界。現有 DDC 沒有足夠證據證明此週期可達。

如果後續只研究一個目標，3.0 ns 可先用 Median S1、Sobel S3、Mean 算術及 RGB S1/S3 的路徑做分段規劃，再針對四個模組一起估算。2.5 ns 以下要把 WG1 → Mean 或 WG 控制納入，不宜把 WG 模組獨立外推到全晶片。

## 附錄 A．證據、排名方式與量測定義

### A.1 原始報告與 CSV

| 內容 | 檔案 | 取樣方式 |
| --- | --- | --- |
| 全晶片 Top 50 原始路徑 | [CSV](../Member_C_Window_Generator/Runs/V45_4p75_Fullchip_Setup_STA/fullchip_top50_multi_endpoint.csv) · [DC report](../Member_C_Window_Generator/Runs/V45_4p75_Fullchip_Setup_STA/raw/fullchip_top50_multi_endpoint.rpt) | `-max_paths 50 -nworst 50`，容許同一 endpoint 有多條路徑 |
| 全晶片 Top 50，分散 endpoint | [CSV](../Member_C_Window_Generator/Runs/V45_4p75_Fullchip_Setup_STA/fullchip_top50.csv) · [DC report](../Member_C_Window_Generator/Runs/V45_4p75_Fullchip_Setup_STA/raw/fullchip_top50.rpt) | `-nworst 1`，每個 endpoint 保留最差路徑 |
| 指定 11 類，各 Top 10 | [CSV](../Member_C_Window_Generator/Runs/V45_4p75_Fullchip_Setup_STA/module_top10.csv) | 共 110 筆，模組內限制 launch／capture 在同模組，跨 WG 資料路徑限制經過該 WG 的 72 個 tap pins |
| 38 個功能群代表路徑 | [CSV](../Member_C_Window_Generator/Runs/V45_4p75_Fullchip_Setup_STA/critical_families.csv) | 已擷取路徑中每群最差一條，另列全晶片分散榜出現次數 |
| 運算級、控制及額外邊界 | [CSV](../Member_C_Window_Generator/Runs/V45_4p75_Fullchip_Setup_STA/supplemental_paths.csv) | 328 筆，含 RGB ×77、Mean ×7／×65、Sobel X／Y、WG counter／padding／shift、兩種 filter 的 data／valid 與額外 I/O |
| 全部原始輸出 | [報告壓縮檔](../Member_C_Window_Generator/Runs/V45_4p75_Fullchip_Setup_STA/setup_sta_artifacts.tar.gz) · [原始 DC reports](../Member_C_Window_Generator/Runs/V45_4p75_Fullchip_Setup_STA/raw) | 54 份報告、CSV、分析腳本及雜湊 |

證據連結以本機專案的 `Member_C_Window_Generator/Runs/V45_4p75_Fullchip_Setup_STA/` 為準。工作站成果也可從附錄 B 的路徑取得。

每列有 Rank、Startpoint、Endpoint、實際 launch／capture pin、Arrival、Required、Slack、兩端 clock latency、Clock-to-Q、組合延遲、Logic Depth、按順序經過的映射元件、最大單級延遲、功能歸因及可否切 pipeline。組合延遲量自 launch Q 或外部輸入 port，至捕捉點。外部輸入另列 port delay，Clock-to-Q 留空。Logic Depth 計算原始報告中的 leaf combinational cell arcs，排除 DesignWare 模組 port、FF 與 I/O。

Median 內部有 9 個不同的有效 capture endpoints（8 個輸出位元及 valid）。Top 10 容許同一 endpoint 的不同 timing arcs。Top-level Control 合併外部控制、輸入／輸出 valid 暫存，以及經 top mode MUX 的 filter valid，依 slack 排名及去重。Mean／Median → WG2 總榜同時涵蓋兩支路的 data 和 valid，另外各存 data-only 與 valid-only 榜。每列的 `raw_report`、`raw_rank` 可定位原始 DC 順序。

### A.2 11 類最差路徑的 Register 對照

| 類別 | Startpoint → Endpoint | Setup slack（ns） | Depth |
| --- | --- | ---: | ---: |
| WG1 → Median | `u_w1/w7_reg[3]` → `u_median/min_high_q_reg[6]` | +0.00505 | 20 |
| Sobel 內部 | `u_sobel/b2_q_reg[2]` → `u_sobel/edge_y_reg[7]` | +0.04889 | 11 |
| Mean 內部 | `u_mean/biased_sum_q_reg[1]` → `u_mean/times7_q_reg[13]` | +0.05907 | 14 |
| RGB 內部 | `u_gray/p77_s2_reg[1]` → `u_gray/gray_out_reg[6]` | +0.08943 | 25 |
| WG2 → Sobel | `u_w2/w0_reg[1]` → `u_sobel/s9_q_reg[8]` | +1.06841 | 9 |
| WG1 → Mean | `u_w1/w7_reg[2]` → `u_mean/row_b_q_reg[4]` | +2.13260 | 8 |
| WG1 內部 | `u_w1/col_reg[2]` → `u_w1/col_reg[0]` | +2.35749 | 7 |
| WG2 內部 | `u_w2/col_reg[2]` → `u_w2/col_reg[0]` | +2.35749 | 7 |
| Median 內部 | `u_median/med_mid_q_reg[3]` → `u_median/pixel_out_reg[0]` | +2.47685 | 11 |
| Mean／Median → WG2 | `u_mean/o_valid_reg` → `u_w2/col_reg[0]` | +2.48402 | 8 |
| Top-level Control | `u_mean/o_valid_reg` → `u_w2/col_reg[0]` | +2.48402 | 8 |

| 路徑 | Arrival（ns） | Required（ns） | Clock-to-Q（ns） | 組合延遲（ns） | Depth |
| --- | ---: | ---: | ---: | ---: | ---: |
| WG1 `w7_reg[3]` → Median `min_high_q_reg[6]/S0` | 4.88477 | 4.88982 | 0.42032 | 3.96445 | 20 |
| WG1、WG2 各自的 `col_reg[2] → col_reg[0]` | 2.58224 | 4.93973 | 0.44590 | 1.63634 | 7 |

WG1 與 WG2 的 Column Counter Feedback 依序經過 `AND3X2 → NAND4X1 → NOR2X1 → CLKINVX1 → OAI21XL → NOR2X1 → AO22X1`。完整 pin 與 cell 級紀錄見 [WG1 內部報告](../Member_C_Window_Generator/Runs/V45_4p75_Fullchip_Setup_STA/raw/wg1_internal.rpt)、[WG2 內部報告](../Member_C_Window_Generator/Runs/V45_4p75_Fullchip_Setup_STA/raw/wg2_internal.rpt) 和 [WG1 → Median 報告](../Member_C_Window_Generator/Runs/V45_4p75_Fullchip_Setup_STA/raw/wg1_to_median.rpt)。

## 附錄 B．分析環境與工作站重現

來源是通過官方 GLS 的 A/B 對照 Dual V4.5 + A pipe3 + Registered Top 4.75 ns DDC。DC 版本為 S-2021.06-SP2，沿用 DDC 的 slow library、top wire-load model、ideal clk 與原有 I/O timing。時脈為 4.75 ns，波形 `{0 2.375}`。代表路徑的 launch／capture clock latency 各 0.50000 ns，原 SDC uncertainty 0.10000 ns。原分析前後的 RTL、DDC、助教 SDC 及 Tcl 的 SHA-256 一致，見 [輸入雜湊](../Member_C_Window_Generator/Runs/V45_4p75_Fullchip_Setup_STA/input_sha256.txt)。

本次證據涵蓋 pre-layout max/setup timing。DC 對一個高扇出網路採用 fanout 1000 的估算。Hold、CDC、reset recovery／removal 以及佈局後的結果需要各自的分析。[STA 收集指令](../Member_C_Window_Generator/Runs/V45_4p75_Fullchip_Setup_STA/collect_setup.tcl) 和 [CSV 解析程式](../Member_C_Window_Generator/Runs/V45_4p75_Fullchip_Setup_STA/summarize_paths.py) 皆保留。

原始 STA 目錄為 `/home/PDSD115/PDSD115a08/Member_C_Window_Generator/setup_paths_v45_4p75.QTTykUlx`。收集腳本只讀取指定 DDC 並報表，解析器從原始報表及既有 netlist 辨識 leaf cells。以下使用 Bash，新的 replay 目錄不會覆蓋本次報告。

```bash
report_dir='/home/PDSD115/PDSD115a08/Member_C_Window_Generator/setup_paths_v45_4p75.QTTykUlx'
export SETUP_SOURCE='/home/PDSD115/PDSD115a08/Member_C_Window_Generator/ab_v45_v51_4p75.B3tAsJqB/V45'
replay=$(mktemp -d "$report_dir/replay.XXXXXXXX")
cd "$replay"
mkdir raw
cp "$SETUP_SOURCE/SYN/.synopsys_dc.setup" .
cp "$report_dir"/{collect_setup.tcl,summarize_paths.py} .
/usr/cad/synopsys/synthesis/cur/amd64/syn/bin/dc_shell -f collect_setup.tcl > dc_sta.log 2>&1
python3 summarize_paths.py > summary.json
```
