# A — timing variants 與版本命名

Owner: Member A
Spec: [`Edge_Detection_Design_Spec.md`](Edge_Detection_Design_Spec.md) §4.3、§4.8
Last update: 2026-12-06

> **最終選定（2026-12-06）：** A 使用 v1 `rgb_to_gray.v` + `sobel.v`。
> v2/v3/v4 只保留為 3 ns 或更 aggressive clock 的備案，不是預設版本。

## 命名規則

- 選定版本（drop-in）維持 `<module>.v`，檔案開頭標 `Version: v1`。
- 其他版本使用 `<module>_v<number>.v`，例如 `rgb_to_gray_v2.v`。
- 檔名必須和 module name 一致；不要用 `pipe3`、`windows_generator` 這類額外字尾。
- 每個檔案開頭必須有：
  - `Version`
  - `Approach`（combinational、N-stage pipeline、shared terms 等）
  - `Selected`（yes/no 與原因）
  - latency 與已知 PPA

A 的選定版本是 **v1 base**：在 10 ns / 20 ns constraint 下都是最小面積；
pipeline 版本只在需要 3 ns 或更 aggressive clock 時才用。

## 版本總表

| File | Version | Approach | Latency | 10 ns area / arrival | 選定 |
|---|---|---|---:|---:|---|
| `RTL/rgb_to_gray.v` | v1 | combinational reduced `77(R+2G)-4G+29B` | 0 | 2415 / 8.37 ns | ✅ 最小面積 |
| `RTL/rgb_to_gray_v2.v` | v2 | 3-stage pipeline（S1 R+2G/29B/4G、S2 77*rg、S3 sum） | 2 | — | no |
| `RTL/rgb_to_gray_v3.v` | v3 | 4-stage pipeline（77*rg 拆 partial sums） | 3 | — | no |
| `RTL/sobel.v` | v1 | combinational shared S/D、9-bit differences、two comparators | 0 | 2746 / 7.63 ns | ✅ 最小面積 |
| `RTL/sobel_v2.v` | v2 | 2-stage pipeline（差值 / 其餘加總與 threshold） | 1 | — | no |
| `RTL/sobel_v3.v` | v3 | 3-stage pipeline（差值 / 第一階 / 最終與 threshold） | 2 | — | no |
| `RTL/sobel_v4.v` | v4 | 4-stage pipeline（再加一級 threshold） | 3 | — | no |

`10 ns area / arrival` 是 v1 的 10 ns 合成結果；pipeline 版本的 5 ns / 3 ns
數字見下面。

## 5 ns / 3 ns 合成結果

同一份 RTL 用不同 constraint 重跑，DC 會換不同速度的 cell，所以面積不能
直接跟 20 ns 的數字比。

### 5 ns

| File | Area | Arrival | Slack | Result |
|---|---:|---:|---:|---|
| `rgb_to_gray.v` (v1) | 3065.50 | 4.86 | +0.04 | MET |
| `rgb_to_gray_v2.v` | 5243.27 | 5.17 | +0.04 | MET |
| `rgb_to_gray_v3.v` | 5976.55 | 5.16 | +0.01 | MET |
| `sobel.v` (v1) | 3893.84 | 4.90 | +0.00 | MET |
| `sobel_v2.v` | 4818.92 | 5.20 | +0.02 | MET |
| `sobel_v3.v` | 5825.48 | 4.88 | +0.24 | MET |
| `sobel_v4.v` | 6574.03 | 4.52 | +0.65 | MET |

### 3 ns

| File | Area | Arrival | Slack | Result |
|---|---:|---:|---:|---|
| `rgb_to_gray.v` (v1) | 6436.54 | 2.97 | −0.07 | VIOLATED |
| `rgb_to_gray_v2.v` | 5800.02 | 3.20 | +0.01 | MET |
| `rgb_to_gray_v3.v` | 6826.94 | 3.22 | +0.00 | MET |
| `sobel.v` (v1) | 6348.28 | 2.90 | +0.00 | MET |
| `sobel_v2.v` | TBD | TBD | TBD | TBD |
| `sobel_v3.v` | 6667.39 | 3.23 | +0.00 | MET |
| `sobel_v4.v` | 7079.86 | 3.15 | +0.01 | MET |

3 ns 的 slack 幾乎都是 0，這是 synthesis-only；top 整合/布局後建議先用
3.3–3.5 ns 當討論起點。

## 驗證

兩個 latency-agnostic TB：

- `Unit_Test/tb_rgb_to_gray_pipe.v`
- `Unit_Test/tb_sobel_pipe.v`

同一份 TB 可以測 v1/v2/v3/v4，因為用 FIFO 吸收固定 pipeline latency。

| Variant | Result | Checks |
|---|---|---:|
| `rgb_to_gray.v` (v1) | PASS | 20,008 |
| `rgb_to_gray_v2.v` | PASS | 20,008 |
| `rgb_to_gray_v3.v` | PASS | 20,008 |
| `sobel.v` (v1) | PASS | 50,009 |
| `sobel_v2.v` | PASS | 50,009 |
| `sobel_v3.v` | PASS | 50,009 |
| `sobel_v4.v` | PASS | 50,009 |

每個版本另外跑過 1,000,000 筆 random back-to-back，全部 PASS。

GLS（5 ns netlist + SDF，`ncverilog` + `tsmc13.v`）：

| File | GLS | Annotation |
|---|---|---|
| `rgb_to_gray_v3.v` | PASS 20,008 | 0 Errors |
| `sobel_v4.v` | PASS 50,009 | 0 Errors |

## 整合注意事項

- v1 是選定版本：0 latency、面積最小，10 ns 與 20 ns 都用它。
- 5 ns 目標：v1 已經可以，但 slack 很小；若 top 還有 mux/route，再用 v3/v4。
- 3 ns 目標：RGB 用 `rgb_to_gray_v2.v`，Sobel 用 `sobel_v4.v`，並確認 top
  的 valid latency（RGB v2 = 2 edges、Sobel v4 = 3 edges）。
- module 名稱仍維持 `rgb_to_gray` / `sobel`，所以一次只能編譯一個版本；
  不要同時把 v1 和 v2/v3/v4 放進同一個 compile。
