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

```verilog
wire [15:0] sum = (16'd77 * r) + (16'd150 * g) + (16'd29 * b);
assign gray_out = sum[15:8];
```

- 最大和 `255 × (77+150+29) = 65280`，16-bit 足夠。
- `sum[15:8]` 就是 `>> 8`，直接截位、不四捨五入。
- 常數都指定 16-bit，避免 Verilog unsized constant 變成 32-bit 算術。
- 常數乘法由合成工具做 shift-add；沒有一般乘法器。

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
- Gx/Gy 範圍 −1020…1020，用 11-bit signed。
- `$signed({3'b000, w0})` 明確做 zero-extension 後再減，避免 8-bit unsigned
  的 `-w0` 補數問題。
- `2A` 用 `{a[9:0], 1'b0}`，不用 unsized 的 `2*a`。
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

| Testbench | 結果 | Checks |
|---|---|---|
| `tb_rgb_to_gray` | PASS，0 errors | 20,010 |
| `tb_sobel` | PASS，0 errors | 50,017 |

覆蓋的 directed cases：

- RGB：黑、白、純 R/G/B、`(1,1,1)` 截斷邊界、附錄範例、隨機 20,000 筆。
- Sobel：全零、全 255、垂直邊、水平邊、`Gx/Gy = ±128` 與 `±129`、
  最大 `±1020`、中心 pixel 不影響、隨機 50,000 筆。
- `i_valid = 0` 時 `o_valid` 必須為 0。

TB 的參考值是直接照數學式算，不和 DUT 共用同一段 RTL；B 的
`Reference_Model/golden_model.py` 完成後，整合階段再交叉比對。

## 4. 合成待辦（server）

本機沒有 `dc_shell`，合成以 `PDSD_server` 為準：

- server 是 CentOS + tcsh，需先 `source /usr/cad/lib/.tcshrc`。
- 使用官方 `.synopsys_dc.setup`、`tsmc13` library 與 SDC。
- 先單獨合成 A 的兩個模組，記錄 `area.log`、`timing.log`、slack。
- 再等 C 的 top 整合完成，做整體 synthesis 與 GLS。
- 詳細 server 流程見 `~/PDSD_server/README.md` 與
  `~/PDSD_server/HW3_root/AGENTS.md`（本機檔案，不進 repo）。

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

- [x] RGB→Gray RTL（combinational）
- [x] Sobel + threshold RTL（combinational）
- [x] 兩個 self-checking unit TB，本機 PASS
- [ ] server 單獨合成，記錄 area/slack
- [ ] 與 C 的 top 整合，確認 latency/valid 對齊
- [ ] pat1–pat4 + hidden patterns + GLS
- [ ] proposal / report 的 A 章節與 AI log
