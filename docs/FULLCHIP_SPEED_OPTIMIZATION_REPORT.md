# Full-chip Speed Optimization · Member A + B

## 1. Executive Summary

**推薦官方評分候選為 `AB_compact_3p0`。** 兩顆 WG 固定為 V4.5，Registered Top 保持原樣。四個算術／選擇模組換成高速版後，3.0 ns 實測最差 setup slack **+0.35384 ns**，官方四圖 RTL／SDF MAXIMUM GLS 各 **4/4**，GLS **0 runtime timing warning**。實際 Cost **30.05422 × 10⁹**，比重新跑過的 4.75 ns 基準低 **29.50%**。

- 2.5 ns 的兩個版本實際合成 setup 分別為 **+0.02239／+0.06238 ns**，完整官方像素都正確，但各出現 **128 個 WG padding timing warnings**。2.75 ns 也有警告，皆排除 Cost 排名。
- 兩個 3.0 ns 方案的新 hidden-like RTL／GLS 都完成 48 幀與 8 次中途重置，golden 檢查零錯誤。GLS 各有 **32 個**集中於兩次 STREAM 中途 reset 後的 WG RN 檢查警告。若需支援執行中 reset 且要求無警告，保留原 4.75 ns 為備援。
- 所有試件的官方 SDC 外部輸入 hold 仍有 **25 條負 slack**。以下的 Cost 排名明確採「官方 setup MET、額外 fast 內部 hold MET、官方 RTL/GLS 無 runtime warning」，因此沒有宣稱整套官方約束的 setup 和 hold 同時 MET。

## 2. Baseline 與最佳候選

基準重新合成得到 **134,720.942379** cell area、**+0.00505 ns** setup slack、官方四圖 **66,616 cycles**、Cost **42.62921 × 10⁹**，與歷史正式候選相符。維持同一套官方 DC Tcl、TSMC13 slow library、I/O 約束、時脈不確定度和負載。只有 clock period 及隔離目錄中的模組替換不同。所有 Full-chip 的 WG、Registered Top 的模組文字逐字相同；官方 TB 也已確認只有 clock period 改動。

| 模組 | 基準 | 3.0 ns Compact | Capture stages 變化 |
| --- | --- | --- | ---: |
| RGB | A pipe3，`77(R+2G)+29B−4G` | `rgb_csa` | 3 → 7 |
| Mean | CSA 與 `(S+1)×7×65` | `mean_hybrid` | 4 → 8 |
| Median | Sort3 與跨欄歸約同拍 | `median_parallel` | 2 → 3 |
| Sobel | 差分、差分歸併、末級加法及門檻 | `sobel_csa_compact` | 3 → 6 |

Capture stages 從模組第一次擷取到最後輸出暫存，包含第一級。單元 TB 額外有一級 launch register。全晶片各圖實測 latency 看官方 cycles 與第 7 節的首筆偏移。

可直接取用 [Compact 3.0 ns 整合 RTL](../Member_AB_Speed_Optimization/full/AB_compact_3p0/RTL/edge_detection_engine.v)、[Speed 3.0 ns 整合 RTL](../Member_AB_Speed_Optimization/full/AB_speed_3p0/RTL/edge_detection_engine.v) 與 [個別模組 RTL](../Member_AB_Speed_Optimization/rtl)。

### Critical Path Ranking

每個模組／邊界取一條最差代表，依實測 setup slack 由小到大。Median 代表列已涵蓋同一條 WG1 → Median，故不在下面重列。原始 Top 50 另存。

**Baseline @ 4.75 ns**

| Rank | Scope | Startpoint → Endpoint | Setup Slack（ns） |
| ---: | --- | --- | ---: |
| 1 | Median（含 WG1 發射） | `u_w1/w7_reg[3]` → `u_median/min_high_q_reg[6]` | +0.00505 |
| 2 | Sobel | `u_sobel/b2_q_reg[2]` → `u_sobel/edge_y_reg[7]` | +0.04889 |
| 3 | Mean | `u_mean/biased_sum_q_reg[1]` → `u_mean/times7_q_reg[13]` | +0.05907 |
| 4 | RGB（含 top 發射） | `rgb_q_reg[1]` → `u_gray/p29_s1_reg[12]` | +0.06975 |
| 5 | WG2 → Sobel | `u_w2/w0_reg[1]` → `u_sobel/s9_q_reg[8]` | +1.06841 |
| 6 | WG1 → Mean | `u_w1/w7_reg[2]` → `u_mean/row_b_q_reg[4]` | +2.13260 |
| 7 | WG1 內部 | `u_w1/col_reg[2]` → `u_w1/col_reg[0]` | +2.35749 |
| 8 | WG2 內部 | `u_w2/col_reg[2]` → `u_w2/col_reg[0]` | +2.35749 |

**Compact @ 3.0 ns**

| Rank | Scope | Startpoint → Endpoint | Setup Slack（ns） |
| ---: | --- | --- | ---: |
| 1 | Median（含 WG1 發射） | `u_w1/w6_reg[3]` → `u_median/col0_reg[15]` | +0.35384 |
| 2 | Mean | `u_mean/lo_q_reg[5]` → `u_mean/partial_q_reg[7]` | +0.49367 |
| 3 | WG1 內部 | `u_w1/col_reg[2]` → `u_w1/col_reg[0]` | +0.60749 |
| 4 | WG2 內部 | `u_w2/col_reg[2]` → `u_w2/col_reg[0]` | +0.60749 |
| 5 | Sobel | `u_sobel/gx_c3_0_reg[15]` → `u_sobel/gx_blk1_reg[4]` | +0.87513 |
| 6 | RGB（含 top 發射） | `u_gray/rgb_blk0_reg[4]` → `u_gray/gray_out_reg[7]` | +1.02475 |
| 7 | WG1 → Mean | `u_w1/w1_reg[7]` → `u_mean/a1_reg[20]` | +1.54460 |
| 8 | WG2 → Sobel | `u_w2/w2_reg[7]` → `u_sobel/gx_c0_0_reg[19]` | +1.61486 |

邊界改善以 `實測週期 − setup slack` 換算各自既有映射的零 slack 週期。最後一欄是此指標的改善幅度，沒有在零 slack 點重新合成。

| Boundary | Baseline（ns） | Compact（ns） | 改善 |
| --- | ---: | ---: | ---: |
| WG1 → Mean | 2.61740 | 1.45540 | 44.40% |
| WG1 → Median | 4.74495 | 2.64616 | 44.23% |
| WG2 → Sobel | 3.68159 | 1.38514 | 62.38% |

## 3. 四模組架構與 Pipeline

| 版本 | Pipeline diagram | 設計取捨 |
| --- | --- | --- |
| RGB CSA · 7 | 正權重 shift terms → CSA ×5 → 4-bit block sums → carry 組合與高位擷取 | 16-bit 無號。用 12 個移位項表示三組權重，去除原本 ×29／×77 的長進位。 |
| RGB CSD · 7 | 正負 shift terms 與補償常數 → CSA ×5 → 4-bit blocks → carry／高位 | 用反相與固定 +4 補償做 16-bit modulo 加總。實測同 slack、面積較高。 |
| Mean hybrid · 8 | 逐拍 CSA／壓縮 ×3 → 最後 CSA + 4-bit blocks → 12-bit sum → 雙 LUT → 商數合併與餘數判斷 → 結果修正 | 小表換長乘法，比 radix-4 少兩級。最後 sum／carry 有獨立時序。 |
| Mean radix-4 · 10 | 共用前 5 級 sum → 逐級取 radix-4 quotient digit ×5 | 餘數 4-bit、每級輸出兩個 quotient bits；代價是更長 latency。 |
| Mean tree hybrid · 7 | 8→9-bit 配對相加 → 10-bit 四項和 → 11-bit 八項和 → 12-bit 全和 → 雙 LUT／合併／修正 | 每級只有一個 carry-propagation adder，少一級 sum pipeline。3.0 ns 單元只剩 +0.00482 ns。 |
| Mean hybrid block／balanced · 8／9 | hybrid 上將商數和拆成 4-bit blocks。Balanced 再把最後 CSA 與 blocks 分拍 | 修正實測商數相加及 sum block 關鍵路徑。Balanced 的最差路徑移到低位 LUT。 |
| Median parallel · 3 | 三欄平行 Sort3 → 三組跨欄歸約 → Final Median3 | 每欄使用三個比較旗標; 中間是一組 72-bit 欄排序結果，再壓到 24-bit。 |
| Median split · 5 | 欄內比較 → 欄內選擇 → 跨欄比較 → 跨欄選擇 → Final Median3 | 兩個比較級各保留原 72-bit 資料與 9 個旗標。縮短組合路徑，但暫存器面積較高。 |
| Sobel CSA · 7 | Gx/Gy 各自六項與補償 → CSA ×4 → 4-bit blocks → 11-bit carry resolve → 門檻 | 分開最終加法和判斷。負權重以 ones’ complement 加 +3 表示。 |
| Sobel CSA compact · 6 | CSA ×4 → 4-bit blocks → carry resolve 與 threshold | 最後合併一級省面積；目前最大延遲在前一級 block adder，兩版實測同 slack。 |

RGB 最後擷取 `[15:8]`，最大和 **65,280**，CSD 在 16-bit modulo 內與正係數等價。Sobel 使用 11-bit two’s-complement，實際範圍 **−1020 到 1020**。正側明確判斷 >128，負側以高位判斷 <−128，無 absolute-value 加法器，±128 都為 0。另以 2,048 種 11-bit 編碼逐一驗證門檻。

Mean 精確公式是 `floor(S/9)`。Hybrid 把 `S=64H+L` 分成兩張 quotient／remainder 表，將兩個 quotient 相加後，依兩個餘數和是否 ≥9 修正。Radix-4 每級從 `4r+digit` 算出下一個 2-bit quotient digit 和 4-bit remainder。兩者都經 **0…2295 共 2,296 種總和**驗證。Median 保留每欄 low／mid／high 後的三組歸約，再取三數中位。平行比較以輸入順序打破等值，組合只求第 5 小，不排序九個完整輸出。

所有候選的資料暫存按拍寫入，valid 以同深度的暫存器傳遞。Reset 清除 valid，無效期間的資料允許保留舊值。沒有引入多拍共用單元，因此連續 valid 可維持一筆／拍。

## 4. Unit 實測

用相同的註冊 launch wrapper 跑官方 Tcl。Area 包含 wrapper 與 filter。表內 hold 是獨立 fast internal STA，官方 wrapper hold 在 CSV 另列。Zero-slack 由該次實測週期和 slack 換算。單元無 full-chip Cost。

| Variant | Clock（ns） | Cell area | Setup（ns） | Fast hold（ns） | Zero-slack（ns） | Stages | RTL／GLS |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Mean baseline | 4.75 | 6,738.68 | +0.11907 | +0.24534 | 4.63093 | 4 | PASS／— |
| Mean hybrid | 3.0 | 10,690.23 | +0.49367 | +0.17879 | 2.50633 | 8 | PASS／PASS |
| Mean hybrid balanced | 2.5 | 11,173.98 | +0.05638 | +0.17879 | 2.44362 | 9 | PASS／PASS |
| Mean hybrid block | 2.5 | 10,649.49 | +0.02239 | +0.17879 | 2.47761 | 8 | PASS／PASS |
| Mean radix-4 | 2.5 | 10,978.78 | +0.02239 | +0.17879 | 2.47761 | 10 | PASS／PASS |
| Mean radix-4 | 3.0 | 10,975.39 | +0.52239 | +0.17879 | 2.47761 | 10 | PASS／PASS |
| Mean tree hybrid | 3.0 | 10,147.06 | +0.00482 | +0.18361 | 2.99518 | 7 | PASS／PASS |
| Median baseline | 4.75 | 7,499.11 | +0.00822 | +0.35362 | 4.74178 | 2 | PASS／— |
| Median parallel | 3.0 | 9,145.59 | +0.57464 | +0.38940 | 2.42536 | 3 | PASS／PASS |
| Median split | 2.5 | 13,618.24 | +0.18849 | +0.22887 | 2.31151 | 5 | PASS／PASS |
| Median split | 3.0 | 13,614.85 | +0.68849 | +0.22887 | 2.31151 | 5 | PASS／PASS |
| RGB baseline | 4.75 | 5,940.90 | +0.00806 | +0.17843 | 4.74194 | 3 | PASS／— |
| RGB CSA | 2.5 | 11,757.89 | +0.54158 | +0.14694 | 1.95842 | 7 | PASS／PASS |
| RGB CSA | 3.0 | 11,754.50 | +1.04158 | +0.14694 | 1.95842 | 7 | PASS／PASS |
| RGB CSD + CSA | 3.0 | 12,384.23 | +1.04158 | +0.17879 | 1.95842 | 7 | PASS／PASS |
| Sobel baseline | 4.75 | 7,719.78 | +0.04874 | +0.28786 | 4.70126 | 3 | PASS／— |
| Sobel CSA + threshold stage | 2.5 | 12,267.11 | +0.37513 | +0.17879 | 2.12487 | 7 | PASS／PASS |
| Sobel CSA + threshold stage | 3.0 | 12,263.72 | +0.87513 | +0.17879 | 2.12487 | 7 | PASS／PASS |
| Sobel CSA compact | 3.0 | 11,623.80 | +0.87513 | +0.17879 | 2.12487 | 6 | PASS／PASS |

## 5. Full-chip 實測與 Cost

| Run | Clock（ns） | Cell area | Setup（ns） | Hold 官方／Fast 內部（ns） | GLS cycles PAT1／2／3／4 | GLS time（ns） | RTL | SDF GLS | Cost（×10⁹） |
| --- | ---: | ---: | ---: | ---: | --- | ---: | --- | --- | ---: |
| `AB_base_4p75` | 4.75 | 134,720.94 | +0.00505 | -0.08827／+0.14694 | 16655/16655/16653/16653 | 316,426 | 4/4 | 4/4 PASS | 42.62921 |
| `A_speed_4p75` | 4.75 | 145,137.89 | +0.00122 | -0.08827／+0.14694 | 16663/16663/16661/16661 | 316,578 | 4/4 | 4/4 PASS | 45.94746 |
| `B_speed_4p75` | 4.75 | 144,811.99 | +0.01422 | -0.08827／+0.14694 | 16659/16659/16656/16656 | 316,493 | 4/4 | 4/4 PASS | 45.83191 |
| `AB_speed_4p0` | 4.0 | 155,254.39 | +1.49367 | -0.08827／+0.14694 | 16667/16667/16664/16664 | 266,648 | 4/4 | 4/4 像素正確，256 警告 | — |
| `AB_compact_3p5` | 3.5 | 150,299.68 | +0.85384 | -0.08827／+0.14694 | 16666/16666/16661/16661 | 233,289 | 4/4 | 4/4 PASS | 35.06326 |
| `AB_compact_3p0` | 3.0 | 150,299.68 | +0.35384 | -0.08827／+0.14694 | 16666/16666/16661/16661 | 199,962 | 4/4 | 4/4 PASS | 30.05422 |
| `AB_speed_3p0` | 3.0 | 155,254.39 | +0.49367 | -0.08827／+0.14694 | 16667/16667/16664/16664 | 199,986 | 4/4 | 4/4 PASS | 31.04870 |
| `AB_tree_3p0` | 3.0 | 149,817.62 | +0.00590 | -0.08827／+0.14694 | 16665/16665/16661/16661 | 199,956 | 4/4 | 4/4 像素正確，9 警告 | — |
| `AB_tight_2p75` | 2.75 | 155,210.26 | +0.27239 | -0.08827／+0.14694 | 16667/16667/16664/16664 | 183,321 | 4/4 | 4/4 像素正確，48 警告 | — |
| `AB_tight_2p5` | 2.5 | 155,196.68 | +0.02239 | -0.08827／+0.14694 | 16667/16667/16664/16664 | 166,655 | 4/4 | 4/4 像素正確，128 警告 | — |
| `AB_balanced_2p5` | 2.5 | 155,081.26 | +0.06238 | -0.08827／+0.14694 | 16667/16667/16663/16663 | 166,650 | 4/4 | 4/4 像素正確，128 警告 | — |

所有 Cost 使用 `Total Cell Area × (四圖 cycles 合計 × clock period)`，不以 simulator 最後的 `$finish` 時刻計算。出現 timing warning 的行只保留量測 time、area 和 raw 乘積（CSV），不納入推薦。STA 逐條核對 25 條負 hold 均為外部輸入。Fast 內部 hold 是讀取同一份 DDC 改用 fast min 的獨立診斷，無改動官方合成／GLS 設定。

| 模組 | 基準 Hierarchical Area | Compact Hierarchical Area | 變化 |
| --- | ---: | ---: | ---: |
| u_gray | 5,151.61 | 10,990.67 | 113.34% |
| u_mean | 4,732.35 | 8,707.66 | 84.00% |
| u_median | 5,463.93 | 7,314.10 | 33.86% |
| u_sobel | 5,684.59 | 9,614.07 | 69.13% |
| u_w1 | 56,391.02 | 56,365.56 | -0.05% |
| u_w2 | 56,365.56 | 56,365.56 | 0.00% |

Compact cell area 增 **11.56%**，四圖合計多 **38 cycles**。以這組實測 area 與 cycles 固定換算的 break-even period 為 **4.25523 ns**。兩個 4.75 ns 的單邊替換都因 area 上升且受另一半限制，Cost 分別增加約 **7.78%／7.51%**。聯合最佳化的收益來自可用的 3.0 ns，時脈縮短超過了 area 及 latency 代價。

Compact 的 Mode 0 每圖多 11 拍，Mode 1 每圖多 8 拍。WG2 的首尾 130 拍維持一致，新增拍數來自四個運算模組。

Balanced adder tree 在全晶片少約 482 cell area，Mean mode 每圖再省一拍，但第一級的 WG1 → 9-bit pair-sum 只剩 **+0.00590 ns**。官方 GLS 的 9 個 RN 警告全部在 WG1，首個是 **50,008.500 ns** 的 `w2_reg[2]`。RN 到正緣相隔 0.226 ns，SDF 需要 0.266 ns。此版排除，保留原始量測。

## 6. 2.5 ns 平衡與剩餘瓶頸

- `AB_tight_2p5` 最差是 Mean 最後 CSA 加 4-bit block adder，setup **+0.02239 ns**。將兩者分拍後，`AB_balanced_2p5` 最差為 Mean 低位 table，setup **+0.06238 ns**。
- 兩版在最快的官方 GLS 均有 128 次 WG window padding `RN` 的 `$setuphold` warning。首例在 **1.250 ns** 的正緣，WG1 的 `w5_reg[6]` 在 **1.112 ns** 發生 RN 轉換，間隔 **0.138 ns**，SDF 需要 **0.225 ns**。RN 是映射後 DFFTRX padding 同步清零腳。2.75 ns 的首例發生在 **45,846.625 ns**，4.0 ns 對照也觀察到類似警告。此現象不能用算術 setup WNS 單獨預測。
- 2.5 ns 時兩顆 WG 的 Column Counter Feedback 各 **+0.10749 ns**。它們已接近最差的 Mean 但還有正 STA slack。WG RTL 固定，沒有為了消除 warning 更改 WG 或重置時序。SDF annotation 比例逐版列在 CSV，並保留所有 timing checks。
- 3.0 ns Compact 的現有優先瓶頸仍是 WG1 → Median 的單拍欄內 sort。Speed 版把這段再切開後，全晶片需先處理 Mean 商數合併。RGB／Sobel 在聯合版本的瓶頸已由 4.7 ns 級縮短至約 2 ns 級。

## 7. Verification Evidence

- **Unit**：seed 20261213。每版送入 Mean 26,321、Median 28,633、RGB 24,729、Sobel 24,037 個向量。檢查連續 valid、合法 bubbles（單元介面）、重置丟棄在途結果、X/Z、固定 latency。包含等值／排序／反排序、全零／全 255、脈衝、Sobel ±127／128／129、Median 512 種二值視窗，以及 2,296 個 Mean sum 的 RTL 實測。獨立模型與既有 Full-chip Golden Model 的公式相同，舊單元 TB 留存供查證。
- **Official full-chip**：基準與兩套 3.0 ns 候選都對每圖比對 **16,384** 個像素。Compact 的 SDF 路徑／checks 註記 **81.60%／94.73%**，Speed 為 **81.96%／94.92%**。統計依完整 cell model 的分母回報。
- **Hidden-like Compact／Speed**：RTL、GLS 的 48 幀各精確輸出 786,432 像素並涵蓋 8 次中途重置。Compact 首筆偏移 Mean／Median **282／277 拍**，Speed **283／280 拍**，採 checker 原有的零基索引。每一完整框的 WG2 有 **16,384 in／16,384 out，首尾延遲 130 cycles、0 gaps**。整組 RTL 無錯誤。GLS 的 golden、pixel count、valid、X/Z checker 均無錯誤，但各有 **32 個 timing warnings**，都出現在中途 STREAM reset 案例 id 2 和 13 後。
- **Hidden-like 2.75 ns**：RTL／GLS 的 48 幀和 8 次中途重置均無功能 checker 錯誤。GLS 有 **848 個 WG padding RN warnings**，同時出現在完整框之間與中途 reset。此版也有官方 GLS warning，已排除。
- **Hidden-like Compact 3.5 ns**：48 幀與 8 次中途重置均無功能 checker 錯誤。GLS 仍在 id 2 和 13 後合計出現 **64 個 WG RN warnings**。這個實測顯示，增加 setup 餘裕未消除中途 reset 的問題。
- **Hidden-like Tree 3.0 ns**：48 幀與 8 次中途重置均無功能 checker 錯誤。GLS 有 **179 個 timing warnings**，其中包含正常完整框切換和中途 reset，未改變排除結論。
- 原始官方 TB 的取樣、SDF MAXIMUM 和驗收判斷完整保留。自建回歸只依新 pipeline 調整預期 latency，另加 WG2 monitor。Proof、SDF 和 STA 為不同來源的證據。

## 8. Architecture Selection

1. **官方評分與 Cost 優先**：`AB_compact_3p0` 位於面積／速度前緣，官方合成 setup 與官方 GLS 皆符合本次篩選，Cost 最低。保留 3.5 ns 的同架構實測，可供需較高 setup 餘裕時比較。
2. **3.0 ns setup 餘裕優先**：`AB_speed_3p0` 保留較深的 Median 與 Sobel 切級，增加約 4,955 cell area，換來 **+0.13983 ns** 的最差 setup 餘裕。仍有相同的額外 STREAM-reset 警告，兩者可靠性不能只看 WNS。
3. **一般可靠性備援**：保留既有 4.75 ns 基準，尤其在要求中途 reset 無 timing warnings 或需延用既有完整驗證時。正式 RTL 尚未被替換。2.5／2.75 ns 尚未有官方 GLS 零警告的實測候選。

## 附錄：工作站檔案與重現

工作站成果根目錄為 `/home/PDSD115/PDSD115a08/Member_C_Window_Generator/member_b_speed.wEQlm24b`。每個 `unit/<run>/` 或 `full/<run>/` 含 `RTL/`、`SYN/report/`、`SYN/output/` 和 `SIM/`。各版的合成 log 為 `SYN/synthesis.log`，全晶片路徑排名為 `SYN/report/fullchip_top50.rpt`，DB 模型輸出為 `SYN/output/edge_detection_engine_syn.{v,ddc,sdf}`。檢查 `SIM/{rtl,gls}.log`、`SIM/sdf_annotate.log`、`hidden_{rtl,gls}/run.log`。基準 RTL、原 TB、Golden Model 及官方流程參考在 `Reference/`。

本機下載提供 [實驗目錄](../Member_AB_Speed_Optimization)、[Full-chip CSV](../Member_AB_Speed_Optimization/full_results.csv)、[Unit CSV](../Member_AB_Speed_Optimization/unit_results.csv)、[AI Collaboration Log](../Member_AB_Speed_Optimization/AI_COLLABORATION_LOG.md) 與 [Runtime warning 稽核](../Member_AB_Speed_Optimization/runtime_audit.json)。工作站才有每套原始 simulator database、完整 netlist、SDF 和 DDC。

以下在工作站使用 Bash，另建目錄避免覆蓋實測。兩個生成器可重建基本試件。重跑命令直接使用留存的已驗證 variants，包括後續兩個 Mean refinements。

```bash
root='/home/PDSD115/PDSD115a08/Member_C_Window_Generator/member_b_speed.wEQlm24b'
export B_BASE='/home/PDSD115/PDSD115a08/Member_C_Window_Generator/ab_v45_v51_4p75.B3tAsJqB/V45'
export HIDDEN_REF='/home/PDSD115/PDSD115a08/Member_C_Window_Generator/FINAL_DFF_VERIFICATION'
work=$(mktemp -d "$root/replay.XXXXXXXX")
cp -r "$root"/rtl "$work/"
cp "$root"/{run.py,run_hidden.py,vectors.py,validate_arithmetic.py,verify_sta.tcl,cross_sta.tcl,unit_tb.in.v,wg2_monitor.vh,wg2_check.vh,summarize.py,verify_inputs.py,audit_runtime.py} "$work/"
cd "$work"
python3 vectors.py
python3 validate_arithmetic.py
python3 run.py \
  unit:mean_hybrid:3.0:mean_hybrid:rsg \
  unit:median_parallel:3.0:median_parallel:rsg \
  unit:rgb_csa:3.0:rgb_csa:rsg \
  unit:sobel_csa_compact:3.0:sobel_csa_compact:rsg \
  full:AB_base:4.75:-:rsg \
  full:A_speed:4.75:rgb_csa,sobel_csa:rsg \
  full:B_speed:4.75:mean_hybrid,median_split:rsg \
  full:AB_compact:3.0:rgb_csa,mean_hybrid,median_parallel,sobel_csa_compact:rsg \
  full:AB_speed:3.0:rgb_csa,mean_hybrid,median_split,sobel_csa:rsg \
  full:AB_tree:3.0:rgb_csa,mean_tree_hybrid,median_parallel,sobel_csa_compact:rsg \
  full:AB_balanced:2.5:rgb_csa,mean_hybrid_balanced,median_split,sobel_csa_compact:rsg
for syn in full/*/SYN; do
  (cd "$syn" && /usr/cad/synopsys/synthesis/cur/amd64/syn/bin/dc_shell -f "$work/cross_sta.tcl" > cross_sta.log 2>&1)
done
python3 run_hidden.py AB_compact_3p0 AB_speed_3p0
python3 verify_inputs.py > verified_inputs.log
python3 audit_runtime.py > runtime_audit.json
python3 summarize.py > summary.json
```

`run.py` 的參數格式是 `unit|full:試件名稱:週期:逗號分隔版本或 -:rs[g]`。分別代表 RTL、synthesis/STA 和 SDF GLS。其餘各列的實際組合見 CSV 及每次的 `config.txt`，重跑時請使用新名稱或目錄。完整路徑方法與原 4.75 ns 分布可另查 [既有 Full-chip STA](FULLCHIP_SETUP_TIMING_ANALYSIS.md)。
