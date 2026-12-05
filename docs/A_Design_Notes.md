# A — RGB→Gray / Sobel 設計紀錄

Owner: Member A  
Spec: [`Edge_Detection_Design_Spec.md`](Edge_Detection_Design_Spec.md) §4.3、§4.8  
Last update: 2026-12-05

## 1. 範圍

A 負責：

- `RTL/rgb_to_gray.v`：24-bit RGB → 8-bit gray
- `RTL/sobel.v`：3×3 window → `edge_x` / `edge_y` + threshold
- 對應 unit testbench、latency/valid 說明、合成分析、整合除錯
- proposal / progress / final report 的 A 部分與 `AI_Log/`

B 負責 mean/median、golden model、系統驗證；C 負責 window/control/top、
synthesis/GLS。A 不修改 B/C 的檔案。

## 2. 實作決策

### 2.1 不加 pipeline

A 的兩個模組目前都是 **combinational、0-cycle latency**：

```verilog
assign o_valid = i_valid;
```

理由：

- 系統 clock period 由最長 register-to-register 路徑決定，A 的加法器鏈很短，
  預期不是 critical path。
- 計分是 `Area × (TOTAL cycles × CLK_PERIOD)`，在 A 不是 critical path 的情況
  下加 pipeline 只會增加面積與 cycles，對分數是純虧。
- 等整合後在 server 合成，若 `report_timing` 顯示 A 真的是 critical path，
  再考慮加一級暫存器；優先只暫存 2-bit 的比較結果，而不是 16-bit 的 Gx/Gy。

### 2.2 RGB→Gray

直接寫 `77R + 150G + 29B` 時，DC 會為 77 和 150 各建一個常數乘法器。利用

```text
77R + 150G = 77(R + 2G) - 4G
```

可以只留 77 和 29 兩個常數乘法器：

```verilog
wire [9:0]  rg  = {2'b00, r} + {1'b0, g, 1'b0};  // R + 2G <= 765
wire [15:0] p77 = 16'd77 * rg;
wire [15:0] p29 = 16'd29 * b;
wire [15:0] g4  = {4'd0, g, 2'b00};              // 4G <= 1020
wire [16:0] sum = {1'b0,p77} + {1'b0,p29} - {1'b0,g4};
assign gray_out = sum[15:8];
```

- 最大結果 `255 × (77+150+29) = 65280`，16-bit 足夠；中間 `p77+p29` 最大
  66300，所以用 17-bit 避免提前溢位。
- `sum[15:8]` 就是 `>> 8`，直接截位、不四捨五入。
- 常數都指定 16-bit，避免 Verilog unsized constant 變成 32-bit 算術。
- 這個版本在 20 ns 合成下是 2415 area / 8.37 ns；原本的 77/150 版本是
  2807 area / 7.33 ns。用約 1 ns 換 14% 面積，若整合後 A 變成 critical
  path，再退回原本的 77/150 版本。

### 2.3 Sobel

共享子表達式：

```text
S = w8 - w0
D = w2 - w6
A = w5 - w3
B = w7 - w1

Gx = S + D + 2A
Gy = S - D + 2B
```

- 4 個 subtractor + 4 個 adder，比獨立算 Gx/Gy 的 10 個 adder 少。
- 四個差值只需要 9-bit signed（−255…255）；先 sign-extend 到 10-bit 做
  `S±D` 與 `2A/2B`，最後再 extend 到 11-bit 加總。
- Gx/Gy 範圍 −1020…1020，用 11-bit signed。
- `$signed({1'b0, w0})` 明確做 zero-extension 後再減，避免 8-bit unsigned
  的 `-w0` 補數問題。
- `2A` 用 10-bit signed 的 `a10 <<< 1`，不用 unsized 的 `2*a`。
- Threshold 用兩個嚴格比較，不另做 absolute-value adder：

```verilog
wire gx_gt = (gx > 11'sd128);
wire gx_lt = (gx < -11'sd128);
```

`Gx = ±128` 時兩個比較都不成立，輸出 0，符合規格。

## 3. 驗證

本機使用 Icarus Verilog（`iverilog -g2012`）：

```sh
iverilog -g2012 -Wall -o /tmp/tb_rgb.vvp \
    Unit_Test/tb_rgb_to_gray.v RTL/rgb_to_gray.v
vvp /tmp/tb_rgb.vvp

iverilog -g2012 -Wall -o /tmp/tb_sobel.vvp \
    Unit_Test/tb_sobel.v RTL/sobel.v
vvp /tmp/tb_sobel.vvp
```

目前結果：

| Testbench | 預設檢查數 | Stress / 額外驗證 |
|---|---|---|
| `tb_rgb_to_gray` | 20,010 PASS | 1,000,000 random PASS；16,777,216 exhaustive PASS |
| `tb_sobel` | 50,017 PASS | 1,000,000 random PASS |

覆蓋的 directed cases：

- RGB：黑、白、純 R/G/B、`(1,1,1)` 截斷邊界、附錄範例、隨機 20,000 筆；
  另外用 24-bit 全範圍 exhaustive 比對。
- Sobel：全零、全 255、垂直邊、水平邊、`Gx/Gy = ±128` 與 `±129`、
  最大 `±1020`、中心 pixel 不影響、隨機 50,000 筆；另外 1,000,000 筆 random。
- `i_valid = 0` 時 `o_valid` 必須為 0。

TB 的參考值是直接照數學式算，不和 DUT 共用同一段 RTL；B 的
`Reference_Model/golden_model.py` 完成後，整合階段再交叉比對。

### 3.1 Gate-level / SDF 驗證（server）

最終 RTL 在 server 用 `dc_shell` 合成出 `*_syn.v` + `*.sdf`，再用
`ncverilog` + `tsmc13.v` 跑 SDF-annotated GLS：

| Module | GLS 結果 | SDF annotation |
|---|---|---|
| `rgb_to_gray` | PASS，20,010 checks | 0 Errors |
| `sobel` | PASS，50,017 checks | 0 Errors |

GLS testbench 是把 unit TB 的取樣時間拉長到 20 ns（SDF 最大路徑 8.37 ns），
並用 `$sdf_annotate` 標註。SDF 的 warnings 是未標註的 path / timing check，
不是功能錯誤。

## 4. 合成結果（server）

本機沒有 `dc_shell`，合成以 `PDSD_server` 為準：

- server 是 CentOS + tcsh，需先 `source /usr/cad/lib/.tcshrc`。
- 使用官方 `.synopsys_dc.setup`、`tsmc13` slow library 與 SDC。
- 環境：Design Compiler S-2021.06-SP2，`compile -map_effort high -area_effort high`。
- 20 ns clock、slow corner、total cell area（不含 interconnect）。

### 4.1 變體比較

| Variant | Area | Arrival | 備註 |
|---|---:|---:|---|
| RGB direct `77R+150G+29B` | 2807.50 | 7.33 ns | 基準，兩個常數乘法器 |
| RGB explicit shift-add | 3152.07 | 7.87 ns | 比 DC 的常數乘法差 |
| RGB signed `r + (150ΔG+29ΔB)>>8` | 2636.06 | 9.01 ns | 面積較小但更慢 |
| **RGB reduced `77(R+2G)-4G+29B`** | **2415.40** | **8.37 ns** | **採用** |
| Sobel shared 11-bit | 2807.50 | 7.61 ns | 原始共享版 |
| **Sobel 9-bit diff / 10-bit stage** | **2746.39** | **7.63 ns** | **採用** |
| Sobel naive (independent Gx/Gy) | 3493.25 | 7.58 ns | 證明共享有效 |
| Sobel abs-threshold | 3350.67 | 8.30 ns | 比兩個 comparator 大 |

A 兩個模組合計：

```text
baseline: 2807.50 + 2807.50 = 5615.00
final:    2415.40 + 2746.39 = 5161.79   (-8.07%)
```

在 10 ns clock 下重跑最終版本：RGB slack +1.53 ns、Sobel slack +2.27 ns，
兩者都還能 meet。A 的 worst path 是 RGB 的 8.37 ns。

### 4.2 決策

- 採用 RGB reduced + Sobel 9-bit difference，兩者都維持 0-cycle latency，
  沒有加 pipeline。
- 若 C 的 top 整合後發現 A 真的變成 system critical path，RGB 可以退回
  direct 77/150 版本（area +392，arrival −1.04 ns）；Sobel 可退回 11-bit
  差值版本（area +61，arrival −0.02 ns）。
- 詳細 server 流程見 `~/PDSD_server/README.md` 與
  `~/PDSD_server/HW3_root/AGENTS.md`（本機檔案，不進 repo）。

### 4.3 5 ns timing variants

C 的 window generator 可以做到 3 ns 等級，因此 A 另外準備了 pipeline 版本：

- `RTL/rgb_to_gray_pipe3.v` / `rgb_to_gray_pipe4.v`
- `RTL/sobel_pipe2.v` / `sobel_pipe3.v` / `sobel_pipe4.v`

檔名用 `_{approach}` 區分，module 名稱仍是 `rgb_to_gray` / `sobel`，
可直接替換。所有版本都沒有用 direct RGB；RGB 仍是 reduced 形式。

server 5 ns / 3 ns 重合成結果：

- **5 ns**：base combinational 就能 meet（RGB 4.86 ns / 3065 area，
  Sobel 4.90 ns / 3894 area），而且比 pipeline 小。pipeline 版本也都 MET。
- **3 ns**：RGB base fail（−0.07 ns）；`_pipe3` 與 `_pipe4` 都約 0 slack，
  `_pipe3` 面積較小。Sobel `_pipe4` slack 最大（+0.01），`_pipe3` 也可以。
- `_pipe4` 的 5 ns netlist + SDF 已經用 `ncverilog` + `tsmc13.v` GLS PASS，
  annotation 0 Errors。

完整 table、latency 與 GLS 見 [`A_Timing_Variants.md`](A_Timing_Variants.md)。

## 5. 給 B 的合成備註（mean filter）

A 沒有除法；但 B 的 mean filter 若直接寫 `sum / 9`，可能合成出大 divider。
若 `sum` 範圍是 0…2295，可以用精確的 reciprocal：

```verilog
wire [21:0] prod = sum * 22'd1821;  // 1821 = 2048-256+32-4+1
wire [7:0]  mean = prod[21:14];     // >> 14
```

已對 0…2295 全範圍驗證 `(sum * 1821) >> 14 == sum / 9`。
`1821` 用 CSD 只需 4 個 adder，通常比 divider 小很多。此為 B 的模組，
A 僅提供合成建議，實際修改由 B 決定。

## 6. 待辦

- [x] RGB→Gray RTL（combinational，reduced 版本）
- [x] Sobel + threshold RTL（combinational，9-bit difference）
- [x] 兩個 self-checking unit TB，本機 PASS
- [x] 本機 1M random + RGB 16.7M exhaustive
- [x] server 單獨合成，記錄 area/slack
- [x] server SDF-annotated GLS，兩個模組 PASS
- [x] 5 ns pipeline variants（pipe3/pipe4）RTL + TB，本機 PASS
- [x] 5 ns / 3 ns re-synthesis，`_pipe4` SDF GLS PASS
- [ ] 與 C 的 top 整合，確認 latency/valid 對齊
- [ ] pat1–pat4 + hidden patterns + 全系統 GLS
- [ ] proposal / report 的 A 章節與 AI log
