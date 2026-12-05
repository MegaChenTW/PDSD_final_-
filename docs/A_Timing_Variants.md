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

若要**確保 < 5 ns**，建議先用 `rgb_to_gray_pipe4` + `sobel_pipe4`；
`_pipe3` / `_pipe2` 是面積較小、但某幾級較長的折衷版本。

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

目前本機結果：

| Variant | Result | Checks |
|---|---|---:|
| `rgb_to_gray_pipe3` | PASS | 20,008 |
| `rgb_to_gray_pipe4` | PASS | 20,008 |
| `sobel_pipe2` | PASS | 50,009 |
| `sobel_pipe3` | PASS | 50,009 |
| `sobel_pipe4` | PASS | 50,009 |

TB 是一拍送一筆、back-to-back，因此也驗證了 throughput = 1 pixel/cycle。
另外五個新版本都跑過 1,000,000 筆 random，全部 PASS。
因為 server SSH 目前不通，這些新版本尚未做 5 ns 合成與 SDF GLS；
server 恢復後要補 area/arrival/slack 與 GLS 結果。

### 由既有 20 ns 合成路徑推算

20 ns 合成時量到的 combinational 路徑大約是：

```text
RGB : R+2G 1.97 ns -> 77 multiplier 4.40 ns -> final add 1.50 ns
Sobel: 差值 1.08 ns -> 第一階加總 1.31 ns -> 最終加總 2.91 ns -> threshold 1.83 ns
```

因此：

- RGB `_pipe3` 的單一 stage 最長是 77 multiplier（約 4.4 ns），5 ns 應該
  勉強可以；`_pipe4` 把 77 拆開後每級更短，安全邊界較大。
- Sobel `_pipe2` 的 S2 仍包含「第一階＋最終＋threshold」，約 6 ns，**不建議**
  用來追 5 ns。
- Sobel `_pipe3` 的 S3 約 4.7 ns，5 ns 很緊；`_pipe4` 把 final adder 和
  threshold 切開，每級約 2–3 ns，是比較安全的選擇。

以上是從既有合成路徑拆解的估算，實際 PPA 仍以 server 5 ns 合成為準。

## 整合注意事項

- 這些檔案的 module 名稱故意保持 `rgb_to_gray` / `sobel`，所以不能同時
  編譯兩個 variant；一次只能選一個檔案。
- 選定版本後，C 的 top 必須依該版本的 latency 調整 valid pipeline。
  `_pipe3` RGB 是 2 edges、`_pipe4` 是 3 edges；Sobel `_pipe2` 是 1 edge、
  `_pipe3` 是 2 edges、`_pipe4` 是 3 edges。
- 如果 C 的 window generator 是 3 ns 等級，建議先用 `rgb_to_gray_pipe4` +
  `sobel_pipe3` 量整體 slack，再決定要不要用面積較小的 `_pipe3` / `_pipe2`。
