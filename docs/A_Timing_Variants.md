# A — 5 ns timing variants

Owner: Member A  
Target: module-level critical path **< 5 ns**, area increase allowed.  
Last update: 2026-12-05

## 目的

原本 combinational 版本的 server 合成結果是 RGB 8.37 ns、Sobel 7.63 ns，
對 5 ns 目標太慢。這裡提供多個獨立 pipeline 版本，讓 C 可以在 top 整合時
選擇適合的架構。所有版本都**沒有用 direct `77R+150G+29B`**，RGB 都保留
`77(R+2G)-4G+29B` 的 reduced 形式。

檔名用 `_{approach}` 區分，module 名稱仍維持 `rgb_to_gray` / `sobel`，
所以 C 只要替換 RTL 檔案即可，不用改 port 或 instantiation 名稱。

## 版本

| File | Approach | Stages | Latency (edges after input) | 設計重點 |
|---|---|---:|---:|---|
| `RTL/rgb_to_gray_pipe3.v` | `_pipe3` | 3 | 2 | S1 做 `R+2G`/`29B`/`4G`，S2 做 `77*rg`，S3 加總 |
| `RTL/rgb_to_gray_pipe4.v` | `_pipe4` | 4 | 3 | 把 `77*rg` 拆成兩組 partial sum，S3 再加總；面積較大、stage 更短 |
| `RTL/sobel_pipe2.v` | `_pipe2` | 2 | 1 | S1 只做 9-bit 差值，S2 做其餘加總與 threshold |
| `RTL/sobel_pipe3.v` | `_pipe3` | 3 | 2 | S1 差值、S2 第一階加總、S3 最終加總與 threshold |
| `RTL/sobel_pipe4.v` | `_pipe4` | 4 | 3 | 再把 final Gx/Gy 與 threshold 切開，每級最短 |

若要 **5 ns**，base combinational 版本重新合成後已經可以 meet，而且面積
比 pipeline 小；pipeline 版本主要是給 **3 ns** 或更 aggressive 的 clock，
讓 C 在 top 整合時有選項。

Latency 是用 unit TB 實際量到的「input 被取樣後，`o_valid` 在第幾個
rising edge 變高」；不是隨便估算。若 top 需要不同 latency，C 可以再
retiming，但要同步調整 valid 對齊。

## 為什麼這樣切

### RGB

原本 reduced combinational 的 critical path 大致是：

```text
input -> R+2G -> 77*(R+2G) -> +29B-4G -> output
```

`_pipe3` 把 `R+2G` 和 final sum 分開，讓 77 multiplier 單獨一級。
`_pipe4` 再把 `77*rg` 拆成：

```text
p_a = 64*rg + 8*rg
p_b = 4*rg + rg
sum = p_a + p_b + 29B - 4G
```

這樣就沒有單一 stage 需要完整的 77 constant multiplier，適合更 aggressive
的 clock；代價是多了約 32 個 16-bit 暫存器。

### Sobel

原本 combinational 的 path 是：

```text
差值 -> S±D / 2A / 2B -> final Gx/Gy -> |G| > 128
```

`_pipe2` 只把差值切出去，後面全部同一級；`_pipe3` 再把第一階加總切開；
`_pipe4` 最後把 threshold 也切出去。`_pipe4` 的每級大約是 2–3 ns 等級，
適合跟 C 的 3 ns window 對接。

## 本機驗證

兩個 TB 都是 latency-agnostic：用 FIFO 保存 expected value，看到
`o_valid` 就比對，所以同一份 TB 可以測 pipe2/pipe3/pipe4，也能測原本
combinational 版本。

```sh
# RGB
iverilog -g2012 -Wall -o /tmp/tb_rgb_pipe.vvp \
    Unit_Test/tb_rgb_to_gray_pipe.v RTL/rgb_to_gray_pipe4.v
vvp /tmp/tb_rgb_pipe.vvp

# Sobel
iverilog -g2012 -Wall -o /tmp/tb_sobel_pipe.vvp \
    Unit_Test/tb_sobel_pipe.v RTL/sobel_pipe3.v
vvp /tmp/tb_sobel_pipe.vvp
```

TB 是一拍送一筆、back-to-back，因此也驗證了 throughput = 1 pixel/cycle。
另外五個新版本都跑過 1,000,000 筆 random，全部 PASS。

## Server 合成結果

環境：PDSD_server、DC `S-2021.06-SP2`、tsmc13 `slow.db`。同一份 RTL 分別用
5 ns 與 3 ns constraint 重新合成；DC 會依 constraint 選不同速度的 cell，
所以 area 不能直接跟 20 ns 的數字比。

### 5 ns constraint

**RGB**

| Variant | Area | Arrival | Slack | Result |
|---|---:|---:|---:|---|
| base reduced (combinational) | 3065.50 | 4.86 | +0.04 | MET |
| `_pipe3` | 5243.27 | 5.17 | +0.04 | MET |
| `_pipe4` | 5976.55 | 5.16 | +0.01 | MET |

**Sobel**

| Variant | Area | Arrival | Slack | Result |
|---|---:|---:|---:|---|
| base (combinational) | 3893.84 | 4.90 | +0.00 | MET |
| `_pipe2` | 4818.92 | 5.20 | +0.02 | MET |
| `_pipe3` | 5825.48 | 4.88 | +0.24 | MET |
| `_pipe4` | 6574.03 | 4.52 | +0.65 | MET |

5 ns 下 **base combinational 最省面積**（RGB 3065 + Sobel 3894 = 6959），
pipeline 反而更大。20 ns 合成時 DC 以面積優先，所以看到 8.37 / 7.63 ns；
把 constraint 改成 5 ns 後，DC 會換成更快的 cell。

### 3 ns constraint

**RGB**

| Variant | Area | Arrival | Slack | Result |
|---|---:|---:|---:|---|
| base reduced (combinational) | 6436.54 | 2.97 | −0.07 | VIOLATED |
| `_pipe3` | 5800.02 | 3.20 | +0.01 | MET |
| `_pipe4` | 6826.94 | 3.22 | +0.00 | MET |

**Sobel**

| Variant | Area | Arrival | Slack | Result |
|---|---:|---:|---:|---|
| base (combinational) | 6348.28 | 2.90 | +0.00 | MET |
| `_pipe3` | 6667.39 | 3.23 | +0.00 | MET |
| `_pipe4` | 7079.86 | 3.15 | +0.01 | MET |

3 ns 下 RGB base 已經 fail；`_pipe3` 面積比 `_pipe4` 小，slack 也差不多，
是 RGB 在 3 ns 的首選。Sobel `_pipe4` slack 最大，但 `_pipe3` 也可以。
所有 3 ns 的 slack 都接近 0，這是 synthesis-only；top 整合/布局後建議用
3.3–3.5 ns 當討論起點。

### GLS

`_pipe4` 的 5 ns netlist + SDF 已用 `ncverilog` + `tsmc13.v` 跑過：

| Module | GLS | Annotation |
|---|---|---|
| `rgb_to_gray_pipe4` | PASS 20,008 | 0 Errors |
| `sobel_pipe4` | PASS 50,009 | 0 Errors |

GLS TB 用較慢的 clock（20 ns）取樣，讓 SDF 的 5 ns 路徑有足夠時間穩定；
這驗證功能與 SDF annotation，timing signoff 仍以 DC slack 為準。

## 整合注意事項

- 這些檔案的 module 名稱故意保持 `rgb_to_gray` / `sobel`，所以不能同時
  編譯兩個 variant；一次只能選一個檔案。
- 5 ns 目標：直接用 base combinational 版本最省面積；若 top 還有額外 mux
  或 C 想留 margin，再用 `_pipe4`。
- 3 ns 目標：RGB 用 `_pipe3`（面積較小、slack +0.01），Sobel 用 `_pipe4`
  （slack +0.01）；實際整合建議先抓 3.3–3.5 ns。
- 選定版本後，C 的 top 必須依該版本的 latency 調整 valid pipeline。
  `_pipe3` RGB 是 2 edges、`_pipe4` 是 3 edges；Sobel `_pipe2` 是 1 edge、
  `_pipe3` 是 2 edges、`_pipe4` 是 3 edges。
