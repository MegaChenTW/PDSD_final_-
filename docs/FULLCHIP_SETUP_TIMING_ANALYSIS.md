# Dual V4.5 Full-chip Setup Timing 分析

**4.75 ns 最差 setup slack 重現為 +0.00505 ns。** 最差路徑從 WG1 的 `w7_reg[3]` 經 Median 的欄內排序與跨欄選擇，到 `min_high_q_reg[6]/S0`。兩顆 WG 自身最慢的則是 column counter 回授，既有映射的零 slack 週期是 **2.39251 ns**。因此，若目標是 3.0 或 2.5 ns，應先看算術、比較器和模組邊界。到 2.0 ns，WG 自身的控制回授也需要改善。

## 1. 分析來源與範圍

讀取通過官方 GLS 的 A/B 對照中 Dual V4.5 + A pipe3 + Registered Top 的 4.75 ns DDC。使用 DC S-2021.06-SP2、DDC 既有的 slow library、top wire-load model、ideal clk 與原有 I/O timing。工具回報 clock period 4.75 ns、波形 `{0 2.375}`，代表路徑的 launch/capture clock latency 各 0.50000 ns，原 SDC uncertainty 0.10000 ns。沒有重跑合成，也沒有變更 RTL、DDC、助教 SDC 或合成 Tcl。執行前後四個檔案的 SHA-256 一致，見 [輸入雜湊](input_sha256.txt)。

本次涵蓋 max/setup timing。54 份原始報告包括 clock、design、check_timing、全晶片、模組與診斷路徑。DC 對一個高扇出網路使用 fanout 1000 的估算，且這是 pre-layout、ideal clock 的結果。此資料用於判斷限制週期的路徑，不能推導 hold、CDC、reset recovery/removal 或佈局後結果。

## 2. 路徑報表與排名方式

| 內容 | 檔案 | 排名方式 |
| --- | --- | --- |
| 全晶片 Top 50 原始路徑 | [CSV](fullchip_top50_multi_endpoint.csv) · [DC report](raw/fullchip_top50_multi_endpoint.rpt) | `-max_paths 50 -nworst 50`，容許同一 endpoint 有多條路徑 |
| 全晶片 Top 50，分散 endpoint | [CSV](fullchip_top50.csv) · [DC report](raw/fullchip_top50.rpt) | `-nworst 1`，每個 endpoint 保留最差路徑 |
| 指定 11 類，各 Top 10 | [CSV](module_top10.csv) | 共 110 筆，模組內限制 launch/capture 在同模組，跨 WG 資料路徑限制經過該 WG 的 72 個 tap pins |
| 以功能歸類的代表路徑 | [CSV](critical_families.csv) | 從所有已擷取路徑選每類最差一條，另列全晶片分散版出現次數 |
| 運算級、控制及額外邊界 | [CSV](supplemental_paths.csv) | 補查 RGB ×77、Mean ×7／×65、Sobel X／Y、WG counter／padding／shift、兩種 filter 的 data 及 valid |

每列有 Rank、Startpoint、Endpoint、實際 launch/capture pin、Arrival、Required、Slack、兩端 clock latency、Clock-to-Q、組合延遲、Logic Depth、按順序經過的映射元件、最大單級延遲、功能歸因及可否切 pipeline。組合延遲含 launch Q 或外部輸入 port 之後、到捕捉點的資料路徑增量。外部輸入的 port delay 另列，Clock-to-Q 留空。Logic Depth 只數原始報告列出的 leaf combinational cell arcs。同一條路徑上的 DesignWare 模組 port、FF 及 I/O 不算一級。

Median 內部只有 9 個不同的有效 capture endpoints，包含 8 個輸出位元與 valid。Top 10 主表容許同 endpoint 的不同 timing arc，以補足路徑。Top-level Control 合併外部控制、輸入／輸出 valid 暫存及經 top mode MUX 的 filter valid，依 slack 排名與去重。Mean／Median → WG2 的總榜包含兩個分支的 data 與 valid，兩個 data-only 及 valid-only 榜另存，避免被 WG2 控制端的路徑掩蓋。各列的 `raw_report`、`raw_rank` 可回查原始順序。

### 各類第一名

| 類別 | Startpoint → Endpoint | Setup slack（ns） | Depth |
| --- | --- | ---: | ---: |
| RGB 內部 | `u_gray/p77_s2_reg[1]` → `u_gray/gray_out_reg[6]` | +0.08943 | 25 |
| WG1 內部 | `u_w1/col_reg[2]` → `u_w1/col_reg[0]` | +2.35749 | 7 |
| WG1 → Mean | `u_w1/w7_reg[2]` → `u_mean/row_b_q_reg[4]` | +2.13260 | 8 |
| WG1 → Median | `u_w1/w7_reg[3]` → `u_median/min_high_q_reg[6]` | +0.00505 | 20 |
| Mean 內部 | `u_mean/biased_sum_q_reg[1]` → `u_mean/times7_q_reg[13]` | +0.05907 | 14 |
| Median 內部 | `u_median/med_mid_q_reg[3]` → `u_median/pixel_out_reg[0]` | +2.47685 | 11 |
| Mean／Median → WG2 | `u_mean/o_valid_reg` → `u_w2/col_reg[0]` | +2.48402 | 8 |
| WG2 內部 | `u_w2/col_reg[2]` → `u_w2/col_reg[0]` | +2.35749 | 7 |
| WG2 → Sobel | `u_w2/w0_reg[1]` → `u_sobel/s9_q_reg[8]` | +1.06841 | 9 |
| Sobel 內部 | `u_sobel/b2_q_reg[2]` → `u_sobel/edge_y_reg[7]` | +0.04889 | 11 |
| Top-level Control | `u_mean/o_valid_reg` → `u_w2/col_reg[0]` | +2.48402 | 8 |

### 全晶片瓶頸分布

- 允許同一 endpoint 的 Top 50 全在 Median S1 的 `min_high_q` 網路。限制每個 endpoint 最多一條後，Median S1 仍占 24 條，分別落在 high→min、low→max、mid→median 三個歸約，各 8 條。
- 分散版另有 Sobel 17 條（最終 X/Y 各 8、差分歸併 1）、Mean 4 條（×7 與 carry-save 歸併各 2）、RGB 5 條（×29 兩條、最終加減三條）。因此即使 Median 加一級，其他路徑也會接手限制週期。
- 全晶片最差路徑 arrival **4.88477 ns**，required **4.88982 ns**，Clock-to-Q **0.42032 ns**，其後組合 **3.96445 ns**，深度 20。映射中有 AOI／OAI 比較網路、選擇器及最後的 NAND。RTL 對應到三欄 `sort3` 後各自的名次歸約。若要切級，可在欄內排序和跨欄歸約之間註冊，讓三組中間值及 valid 延遲一致。僅切最差的 min_high 支路會留下 max_low、med_mid 兩個相近限制。
- RGB 最差內部路徑是 `p77_s2 → gray_out`，實際跨過 DesignWare 內共 25 級 leaf logic，執行 `p77 + p29 − 4G` 後才擷取高位。Top RGB → `p29_s1` 的 ×29 路徑甚至更緊。×77 本身仍慢（原映射零 slack 約 4.307 ns）。縮時要一起看三段，切級時應保留精確截斷。
- Mean 的 ×7 在 RTL 中實作為 `8x−x`，最差路徑串過 9 個全加器 carry outputs，再到 OR／XNOR。可以試拆進位或調整加減表示。Carry-save 歸併加 1、×65（`64x+x`）也有獨立瓶頸。分段後必須保留精確除以 9 與 valid。
- Sobel 的最差內部路徑是最終加法後接嚴格 threshold，X、Y 同樣緊。可在最終 Gx/Gy 和 threshold 之間切級；S2 的差分合成及 WG2 → S1 的像素減法仍需要各自處理，保留有號位寬及兩軸對齊。
- Filter → WG2 的最差是 **valid** 經 top mode MUX 進入 WG2 的計數控制（2.26598 ns），兩支路的 pixel data MUX 最差各只有 0.89568、0.84569 ns 的週期需求。對 WG2 邊界加級若有需要，要連同 data、valid 和框內 mode 的取樣關係一起處理。詳見 [補充路徑](supplemental_paths.csv)。

## 3. WG V4.5 內部最慢路徑

WG1、WG2 都是 `col_reg[2] → col_reg[0]`，arrival **2.58224 ns**，required **4.93973 ns**，Clock-to-Q **0.44590 ns**，其後組合 **1.63634 ns**。兩條的 7 級元件類型依序是 `AND3X2 → NAND4X1 → NOR2X1 → CLKINVX1 → OAI21XL → NOR2X1 → AO22X1`。和 RTL 的 column 計數、邊界偵測及 window_ready 條件對照，這是座標更新／清零的循環相依，不能像獨立算術一樣在中間插一個普通資料暫存器。可評估提前維護邊界旗標，或改寫遞增／清零回授，並保持 FILL、STREAM、FLUSH 的每拍座標對齊。

| 內部子路徑 | WG1 零 slack 週期估算（ns） | WG2（ns） |
| --- | ---: | ---: |
| Column counter | 2.39251 | 2.39251 |
| FSM | 2.25993 | 2.25993 |
| Padding → window reg | 2.24309 | 2.19829 |
| Step counter | 2.21408 | 2.21408 |
| Row counter | 2.14962 | 2.14962 |
| Delay line 相鄰 DFF | 0.62262 | 0.59721 |

WG 的內部 shift register 並未限制現有週期。若固定使用這份映射，單顆 WG 的內部 setup 下限由 **2.39251 ns** 主導。在 2.5 ns 時只剩 **+0.10749 ns** 的內部估算餘裕。這個數值不包括後級資料或 valid 的跨模組路徑，也不能當成 V4.5 RTL 重新映射後的固有限制。到 2.0 ns，column、row、step、FSM 及 padding 路徑都超出預算。

## 4. 目標週期與改進順序

下表是固定映射估算，保留同一 library、負載、連線估計及約束值。已確認所有擷取到的 setup 路徑均為這份 DDC 裡的 0 ns launch 至 4.75 ns capture。以 `零 slack 週期 = 4.75 − 原 slack`、`目標 slack = 原 slack + 目標週期 − 4.75` 做線性換算。負數是至少要補回的 setup 預算。沒有在這四個週期重新分析或合成。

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
| WG1 → Mean 壓縮 | 2.61740 | +0.383 | −0.117 | −0.617 | −1.117 |
| WG1／WG2 內部 column feedback | 2.39251 | +0.607 | +0.107 | −0.393 | −0.893 |
| Median 最後 median3 | 2.27315 | +0.727 | +0.227 | −0.273 | −0.773 |
| Filter valid → WG2（Top MUX） | 2.26598 | +0.734 | +0.234 | −0.266 | −0.766 |
| RGB valid → WG1 控制 | 2.07404 | +0.926 | +0.426 | −0.074 | −0.574 |
| Top mode → WG2 | 1.96286 | +1.037 | +0.537 | +0.037 | −0.463 |
| Top edge 資料 → 輸出 port | 1.73583 | +1.264 | +0.764 | +0.264 | −0.236 |
| Top o_valid 暫存 → 輸出 port | 1.60679 | +1.393 | +0.893 | +0.393 | −0.107 |

1. **3.0 ns**：必須處理 Median S1、RGB 的 ×29／×77／末段加減、Mean 的歸併／×7／×65、Sobel 的 S1 減法／S2 差分合成／S3 加法和門檻。Median S1 缺 **1.745 ns**，Sobel S3、Mean ×7、RGB ×29 各缺約 **1.68～1.70 ns**；只重切一個模組無法封住全晶片。
2. **2.5 ns**：除上述路徑，WG1 → Mean 的第一級壓縮也缺 **0.117 ns**。兩顆 WG 內部目前皆為正估算 slack，但只剩 0.107 ns，若重切其它模組改變負載，仍需重查 WG。
3. **2.0 ns**：WG 控制及 padding、Median S2、RGB valid → WG1、兩個 filter 的 valid 經 top MUX → WG2 都進入限制。算術分段要和控制前瞻、資料／valid 對齊一起評估。此時 mode → WG2 的外部 setup 估算只有 **+0.037 ns**。
4. **1.5 ns**：現有算術與 WG 控制之外，top mode → WG2、edge_x／edge_y 到輸出，以及 o_valid 輸出也超出預算。需同時評估 top MUX／FSM 邊界、輸出負載與正式 I/O 時序，並檢查每條新增 pipeline 的 latency 與 frame 邊界。現有 DDC 沒有足夠證據證明此週期可達。

如果後續只研究一個目標，3.0 ns 可先用 Median S1、Sobel S3、Mean 算術及 RGB S1/S3 的路徑做分段規劃，再針對四個模組一起估算。2.5 ns 以下要把 WG1 → Mean 或 WG 控制納入，不宜把 WG 模組獨立外推到全晶片。

## 5. 工作站重跑與交付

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
