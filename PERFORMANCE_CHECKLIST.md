# Performance Checklist

Last updated: 2026-12-05
Maintainer: all members — update **your own rows** only.

## 目的

讓 A/B/C 在整合前就看到彼此的 RTL 狀態、unit TB 結果、面積與 timing，
避免等到 top 整合才發現某一塊面積爆掉或 critical path 太長。

這是**模組層級**的共享快照，不是官方繳交格式。官方 area 仍以
`SYN/report/area.log`、GLS 仍以完整 testbench 為準。

> 5 ns 約束下的全模組掃描與 full-chip 階層分解另外整理在
> [`docs/Performance_Checklist_5ns.md`](docs/Performance_Checklist_5ns.md)；
> 那份只談優化方向，繳交數字仍以本檔的 20 ns 結果為準。

## 填寫規則

- 只修改自己負責的 row；別人的數字不要覆蓋。
- 每次更新請填 `Date / Commit`，並在最後的 Update log 加一行。
- 還沒量到的欄位寫 `TBD`，不要留空白或憑估算填數字。
- 合成數字必須來自 **PDSD_server** 的 Design Compiler，不能填本機
  yosys/estimate。註明 clock period 與 library corner。
- TB 欄位請寫「檢查數」與結果，例如 `PASS 20,010`，不要只寫 `PASS`。
- Area 單位是 DC `report_area` 的 total cell area（不含 interconnect）。
- Slack 以該 row 註明的 clock period 為準；沒特別註明就是 20 ns。

## Snapshot

| Owner | Module | RTL | Unit TB | Area | Arrival | Slack @20 ns | Slack @10 ns | GLS | Date / Commit |
|---|---|---|---:|---:|---:|---:|---:|---|---|
| A | `rgb_to_gray` | ✅ done | PASS 20,010 + 1M random + 16.7M exhaustive | 2415.40 | 8.37 ns | +11.53 ns | +1.53 ns | PASS SDF, 0 ann. errors | 2026-12-05 / `feat/a c38e9f9` |
| A | `sobel` | ✅ done | PASS 50,017 + 1M random | 2746.39 | 7.63 ns | +12.27 ns | +2.27 ns | PASS SDF, 0 ann. errors | 2026-12-05 / `feat/a c38e9f9` |
| A | **A subtotal** | — | — | **5161.79** | **8.37 ns** | — | — | — | baseline 5615.00，−8.07% |
| B | `mean_filter` | TBD | TBD | TBD | TBD | TBD | TBD | TBD | TBD |
| B | `median_filter` | TBD | TBD | TBD | TBD | TBD | TBD | TBD | TBD |
| B | `golden_model.py` | N/A | TBD | N/A | N/A | N/A | N/A | N/A | TBD |
| C | `window_generator` | ✅ V4.5 | PASS 11/11 (128×128) + 10/10 (parameterized) + 3/3 (dummy independence) | 56365.56 | 2.08 ns | +17.71 ns | TBD | PASS SDF 11/11 each (full library and used-cell models) + 3/3 (dummy independence) | 2026-12-05 / `feat/c cf2abb3` |
| C | `edge_detection_engine` (top) | ✅ integrated | PASS 4/4 patterns | 128070.53 | 8.14 ns | +11.76 ns | +1.76 ns | PASS 4/4 @20 ns | 2026-12-07 / `4d9d951` |
| C | full-chip synthesis | ✅ | — | 128070.53 | 8.14 ns | +11.76 ns | +1.76 ns | — | 2026-12-07 / `4d9d951` |
| System | `pat1`–`pat4` RTL sim | ✅ | PASS 4/4 | — | — | — | — | — | 66584 cycles |
| System | full-chip GLS | ✅ | PASS 4/4 | — | — | — | — | PASS @20 ns | 2026-12-07 |

### A 的註記

- base 版本是 **combinational、0-cycle latency**，`o_valid = i_valid`；
  5 ns / 3 ns 的 pipeline variants 見下面「A — 5 ns / 3 ns re-synthesis」。
- A 的面積是兩個模組的 module-level 合計，**不含** C 的 line buffer 與
  B 的 filter；不要拿 5161.79 當全系統面積。
- RGB 目前用 `77(R+2G) - 4G + 29B` 的 reduced 形式；如果整合後 A 變成
  system critical path，可退回 direct `77R+150G+29B`（area +392，
  arrival −1.04 ns）。
- 合成環境：DC `S-2021.06-SP2`、tsmc13 `slow`、20 ns；10 ns 是對最終版本
  重跑確認 slack，不是正式繳交設定。

### A — 5 ns / 3 ns re-synthesis

20 ns 合成時 base 版本是 8.37 / 7.63 ns；把 constraint 直接改成 5 ns 或 3 ns
後，DC 會改用更快的 cell，數字如下（DC `S-2021.06-SP2`, `slow.db`）：

**RGB (`rgb_to_gray`)**

| Variant | Area @5 ns | Arrival @5 | Slack @5 | Area @3 ns | Arrival @3 | Slack @3 | Unit TB | GLS |
|---|---:|---:|---:|---:|---:|---:|---|---|
| v1 base reduced (combinational) | 3065.50 | 4.86 | +0.04 | 6436.54 | 2.97 | **−0.07** | PASS 20,010 + 16.7M exhaustive | 20 ns SDF PASS |
| v2 (`rgb_to_gray_v2.v`) | 5243.27 | 5.17 | +0.04 | 5800.02 | 3.20 | +0.01 | PASS 20,008 + 1M | TBD |
| v3 (`rgb_to_gray_v3.v`) | 5976.55 | 5.16 | +0.01 | 6826.94 | 3.22 | +0.00 | PASS 20,008 + 1M | 5 ns SDF PASS 20,008 |

**Sobel (`sobel`)**

| Variant | Area @5 ns | Arrival @5 | Slack @5 | Area @3 ns | Arrival @3 | Slack @3 | Unit TB | GLS |
|---|---:|---:|---:|---:|---:|---:|---|---|
| v1 base (combinational) | 3893.84 | 4.90 | +0.00 | 6348.28 | 2.90 | +0.00 | PASS 50,017 | 20 ns SDF PASS |
| v2 (`sobel_v2.v`) | 4818.92 | 5.20 | +0.02 | TBD | TBD | TBD | PASS 50,009 + 1M | TBD |
| v3 (`sobel_v3.v`) | 5825.48 | 4.88 | +0.24 | 6667.39 | 3.23 | +0.00 | PASS 50,009 + 1M | TBD |
| v4 (`sobel_v4.v`) | 6574.03 | 4.52 | +0.65 | 7079.86 | 3.15 | +0.01 | PASS 50,009 + 1M | 5 ns SDF PASS 50,009 |

重點：

- **5 ns 用 base combinational 最省面積**（RGB 3065 + Sobel 3894 = 6959），而且
  兩者都 MET；pipeline 版本反而更大。這是因為 20 ns 合成時 DC 以面積優先，
  5 ns constraint 會自動換成更快的 cell。
- **3 ns 才需要 pipeline**：RGB v1 已經 −0.07 ns，v2 可用但 slack 只有
  +0.01；v3 slack 0.00。Sobel v4 是 3 ns 下比較安全的版本。
- 3 ns 的 slack 幾乎是 0，這是 synthesis-only；實際 top 整合/布局後要留更多
  margin，建議先用 3.3–3.5 ns 當討論起點。
- `rgb_to_gray_v3` / `sobel_v4` 的 GLS 是用 5 ns 合成出的 netlist/SDF，
  TB 用較慢的 clock 取樣；兩個模組都 PASS，SDF annotation 0 Errors。
- DC 的 required time 含 clock latency/uncertainty，所以 arrival 可能略大於
  period；判斷是否 meet 請看 slack。

### C 的註記

- V4.5 module-level synthesis: PDSD_server DC `S-2021.06-SP2`, `slow.db`, 20 ns. Results are recorded in the C handoff. The 10 ns result remains TBD.
- Each 128×128 frame produced 16,384 windows. First and flush latency were both 130 cycles at downstream sampling. Top integration requires two independent instances.
- Used-cell SDF annotation covered 2,643/2,643 paths and 8,828/8,828 timing checks. Full-library annotation covered 2,643/5,467 paths and 8,828/10,018 timing checks. No timing violations were reported in these unit GLS runs.

## 量測方式

### Area / timing

在 server 的模組合成目錄：

```sh
# area
grep "Total cell area" report/area.log

# critical path / slack
grep -E "data arrival time|slack \\(" report/timing.log
```

### Unit TB

```sh
iverilog -g2012 -Wall -o /tmp/tb.vvp Unit_Test/tb_<module>.v RTL/<module>.v
vvp /tmp/tb.vvp
```

### GLS

用合成出的 `*_syn.v`、`*.sdf` 與 `tsmc13.v`：

```sh
ncverilog tb_<module>_gls.v <module>_syn.v tsmc13.v +access+r
```

GLS testbench 的取樣時間要大於 SDF 最大路徑；A 目前用 20 ns 取樣。
SDF annotation 應顯示 `0 Errors`。

## 已知整合注意事項

- A 的 `rgb_to_gray` / `sobel` 目前 worst path 是 RGB 的 8.37 ns；若全系統
  clock 想低於 ~8.5 ns，先確認 A 不是 limiting path，否則改用 direct RGB。
- B 的 `mean_filter` 若直接寫 `sum / 9`，可能合成出大 divider；A 已驗證
  `(sum * 1821) >> 14` 對 `0..2295` 精確，可作為替代。
- C 的 official `DC_syn.tcl` 只讀 top 檔；整合時要確認子模組的納入方式，
  避免重複編譯或漏檔。
- 模組 latency / valid 有變動時，請同步更新 `docs/Edge_Detection_Design_Spec.md`
  並通知 top 整合者。

## Update log

| Date | Owner | Change |
|---|---|---|
| 2026-12-05 | A | 新增 checklist；填入 `rgb_to_gray` / `sobel` 的 server PPA、TB、GLS |
| 2026-12-05 | C | 補上 `window_generator` V4.5 的 20 ns server PPA、unit TB、SDF GLS 與 latency |
| 2026-12-05 | A | 補上 A base 與 5 個 pipeline variant 的 5 ns / 3 ns re-synthesis、TB 與 v4 SDF GLS |
| 2026-12-06 | A | 確認最終選定 v1（`rgb_to_gray.v` / `sobel.v`），pipeline 版本僅為備案 |
| 2026-12-07 | integration | 整合 top 完成；pat1–4 RTL/GLS PASS，20 ns area 128070.53 / arrival 8.14 ns |
