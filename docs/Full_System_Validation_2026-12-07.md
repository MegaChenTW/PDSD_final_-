# 全系統驗證報告 — pat1–pat4

日期：2026-12-07  
分支：`main`  
整合版本：`448271a` + 本次 top/DC 整合

## 摘要

| 項目 | 結果 |
|---|---|
| RTL simulation（pat1–pat4） | **PASS 4/4** |
| Gate-level SDF simulation（20 ns） | **PASS 4/4** |
| 20 ns synthesis | area **128,070.53**，arrival **8.14 ns**，slack **+11.76 ns** |
| 10 ns synthesis | 同一個 netlist 面積 128,070.53，arrival 8.14 ns，slack **+1.76 ns** |
| 10 ns RTL simulation | **PASS 4/4** |
| 10 ns official GLS | 不適用（官方 TB 取樣時序問題，見下） |

## 整合內容

`RTL/edge_detection_engine.v` 已從 skeleton 補成實際 top：

```text
rgb_to_gray v1
  -> window_generator u_w1（V4.5）
  -> mean_filter / median_filter
  -> mode MUX（data + valid 一起選）
  -> window_generator u_w2
  -> sobel v1
```

- A：`rgb_to_gray.v` v1、`sobel.v` v1
- B：`mean_filter.v`、`median_filter.v`（B 的 pipeline 版本）
- C：`window_generator.v` V4.5，實例化兩次
- `SYN/DC_syn.tcl` 改為讀取全部選定 RTL，不再只讀 top 檔
- `SYN/constraint.sdc` 與 `SYN/.synopsys_dc.setup` 使用官方內容

## RTL simulation

官方 `Documentation/edge_detection_engine/SIM/tb.v` + `pattern/`：

```text
PASS pat 1 mode 0  16384 pixels  cycles 16647
PASS pat 2 mode 0  16384 pixels  cycles 16647
PASS pat 3 mode 1  16384 pixels  cycles 16645
PASS pat 4 mode 1  16384 pixels  cycles 16645
TOTAL cycles 66584
CLK_PERIOD 20.0 ns
```

10 ns clock 的 RTL simulation 也一樣 4/4 PASS，`TOTAL cycles = 66584`。

## Synthesis（20 ns，官方 flow）

- DC `S-2021.06-SP2`
- tsmc13 `slow.db` + `dw_foundation.sldb`
- 官方 `.synopsys_dc.setup` 與 SDC
- `compile -map_effort high -area_effort high`

```text
Total cell area: 128070.529421
Number of cells: 5824
Arrival:         8.14 ns
Slack:           +11.76 ns  (MET)
```

Critical path：

```text
u_w2/w6_reg[1] -> edge_x[0]
8.14 ns
```

也就是第二個 window generator 的輸出到 Sobel 的 edge output；不是 B 的
filter 或 A 的 RGB 路徑。

## 10 ns 檢查

同一份 RTL 用 10 ns SDC 重跑 synthesis：

```text
Area:    128070.529421
Arrival: 8.14 ns
Slack:   +1.76 ns  (MET)
```

DC 選到相同的 cell mapping，所以面積不變、slack 仍為正。10 ns RTL simulation
也 4/4 PASS。

### 為什麼沒有 10 ns official GLS PASS

官方 GLS testbench 在 negedge 取樣，clock 10 ns 時 negedge 距離 posedge
只有 5 ns；但 SDF 的 worst path 是 8.14 ns，輸出還沒穩定就被取樣，因此會看到
mismatch / X。這是**測試平台取樣時間**問題，不是 synthesis 已經判定 timing fail。

官方 GLS 的合法設定是 20 ns；在 20 ns 下 negedge 距離 posedge 有 10 ns，
大於 8.14 ns，所以 GLS 4/4 PASS：

```text
SIM_MODE GLS
SDF ../SYN/output/edge_detection_engine_syn.sdf
PASS pat 1 mode 0  16384 pixels
PASS pat 2 mode 0  16384 pixels
PASS pat 3 mode 1  16384 pixels
PASS pat 4 mode 1  16384 pixels
TOTAL cycles 66584
CLK_PERIOD 20.0 ns
```

如果團隊要把正式 clock 改成 10 ns，必須另外處理 GLS TB 的取樣方式；不能直接
只改 `CLK_PERIOD` 就宣告 10 ns GLS pass。

## 重現指令

在 `SIM/` 目錄：

```sh
# RTL
ncverilog tb.v ../RTL/rgb_to_gray.v ../RTL/window_generator.v \
  ../RTL/mean_filter.v ../RTL/median_filter.v ../RTL/sobel.v +access+r

# GLS（20 ns）
ncverilog tb.v +access+r +define+GLS
```

在 `SYN/` 目錄：

```sh
dc_shell -f DC_syn.tcl
```

需要先 `source /usr/cad/lib/.tcshrc`；GLS/FSDB 另需
`source /usr/cad/synopsys/CIC/verdi-ncverilog.cshrc`。

## 結論

- 官方 20 ns flow 已經完整跑通：RTL 4/4、synthesis MET、GLS 4/4。
- 10 ns synthesis 也 MET（slack +1.76 ns），RTL 4/4；但官方 GLS TB 的
  negedge 取樣不適合 10 ns，不能直接拿來做 10 ns GLS signoff。
- 目前建議以 **20 ns** 作為正式驗證設定；若要挑戰 10 ns，先修改／確認
  GLS testbench 的取樣時序，再重跑 SDF GLS。
