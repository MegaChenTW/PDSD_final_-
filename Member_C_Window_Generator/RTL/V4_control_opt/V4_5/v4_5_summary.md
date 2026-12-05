# Window Generator V4.5 — Remove Dummy Data MUX

2026-12-05，在學校工作站獨立 V4_5 目錄執行。以前版本、報告及 command logs 均作唯讀來源。

## RTL 修改與功能等價

唯一功能相關 RTL 差異為 shift_data 從 FLUSH 時清零改為直接連接 pixel_in。Delay Line 每個正緣都移位，D0 是當拍 shift_data，Dd 是 d 拍前輸入。保留 Step Counter、FLUSH 控制、FSM、Row/Col Counter、全部邊界 mask、介面和輸出暫存器。

令 W 為影像寬、H 為高、F = W×H、D = W+1、k = row×W+col。以首筆接受正緣為 t=0，規格要求 F 筆連續輸入，因此 t=0 至 F−1 的樣本來自真實 pixel。由計數器與第一組有效 Window 所在正緣，中心 k 的 Window 在 t=k+D 鎖存。短幀在 FLUSH 內繼續推進 step 到 D，同一式子仍成立。原 TB 在下一正緣觀察已註冊結果，所以預設 W=128 的首筆和 Flush Latency 報告為 D+1=130 cycles。

九個實際 tap 的 delay 依 w0..w8 為 2W+2、2W+1、2W、W+2、W+1、W、2、1、0。對任一偏移 (dy,dx) ∈ {-1,0,1}²，該組 delay 可統一寫成 d=D−dy×W−dx。有效 Window 鎖存時，該 tap 的樣本索引為 t−d=(row+dy)×W+(col+dx)。

若偏移座標在影像內，索引必落在 [0,F−1]，來源是真實 pixel。若 tap 取到 FLUSH 資料，索引 ≥F，所以其座標一定越界，會被 is_top/is_bottom/is_left/is_right 遮罩。跨列時有些越界座標的線性索引仍落在影像內，邊界 mask 仍依二維座標清零。索引在 0 之前的 tap 同理被遮罩。因此延遲線內的 stale data、reset 前資料及 FLUSH 樣本都不會進入任一有效 Window 的非零遮罩位置。W=1 時同時為左右邊界，所有 dx≠0 被遮罩。H=1 時所有 dy≠0 被遮罩。1×1 只保留中心，非 2 次冪也沿用相同座標與索引式。o_valid 為 0 時的 w0..w8 值允許改變。

## 驗證結果

| 模擬 | 結果 |
| --- | --- |
| 128×128 正式 RTL | 11/11 PASS |
| 128×128 正式 GLS，全庫 | 11/11 PASS |
| 128×128 正式 GLS，實際使用 cell | 11/11 PASS |
| 參數化 RTL | 原 10/10 PASS |
| Dummy Data Independence，RTL | 三組全過 |
| Dummy Data Independence，完整庫 GLS | 三組全過 |

正式三次 128×128 模擬皆包含 TC10 Invalid Input Data Disturbance 和 TC11 Mid-frame Reset，兩項皆 PASS。每個案例均輸出 16384 個有效 Window，首筆與 Flush Latency 均 130 cycles。原 10 組為 1×1、1×2、1×3、1×7、2×2、3×1、3×5、5×2、7×9、17×13，含 4/8/12-bit 資料寬。

獨立 TB 在每組重置後餵入同一張影像，最後一筆有效 pixel 之後分別驅動全 0、全 255、固定 seed 隨機值。每組有 16384 個有效 Window，逐拍檢查 o_valid，後兩組的全部 72-bit Window 逐筆等於全 0 組，且沒有 X/Z。RTL 與 GLS 都是每組 0 errors。

NC-Verilog 15.20-s039。全庫與使用模型 GLS 啟用 +access+r +define+GLS +ncnowarn+CUVWSP +sdf_verbose，保留 timing checks。RTL/GLS 及 SDF 日誌無 timing violation 或 Cadence warning/error/fatal，CUVWSP 按原條件抑制。FSDB 名稱更新，未啟用選用波形輸出。

| SDF 項目 | 完整 tsmc13.v | 實際使用模型 |
| --- | ---: | ---: |
| Path delays | 2643/5467 (48.34%) | 2643/2643 (100%) |
| Timing checks | 8828/10018 (88.12%) | 8828/8828 (100%) |
| Width | 4350/4713 (92.30%) | 4350/4350 (100%) |
| Setuphold | 4478/5241 (85.44%) | 4478/4478 (100%) |
| 獨立 hold | 0/64 | 無此類項目 |

兩者的成功回標數一致，完整庫將未使用模型條目計入分母。獨立性 GLS 的全庫回標數相同。

## 合成及 Cell Mapping

使用 DC S-2021.06-SP2，原 setup 與 V4.4 位元一致，合成腳本只換產物前綴。保留 slow/fast libraries、20 ns clock、{0 10} waveform、一般 compile。報告採 slow。DC 仍回報 signed conversion、slow/fast PVT 差異、時脈高 fanout、活動率未回標。

| 指標 | V4.4 | V4.5 | 差異 |
| --- | ---: | ---: | ---: |
| Total Cell Area | 56447.037915 | 56365.562719 | -81.475196 (-0.144%) |
| Combinational Area | 1006.558187 | 925.082990 | -81.475197 (-8.09%) |
| Noncombinational Area | 55440.479729 | 55440.479729 | 0 |
| Sequential Cells | 2162 | 2162 | 0 |
| Combinational Cells | 110 | 95 | -15 |
| Total Cells | 2275 | 2260 | -15 |
| Reference Types | 28 | 28 | 0 |
| DFFRX1 | 26 | 26 | 0 |
| DFFQX1 | 2072 | 2072 | 0 |
| DFFTRX1 | 64 | 64 | 0 |
| Worst Arrival | 2.11 ns | 2.08 ns | -0.03 ns |
| Worst Slack | 17.68 ns | 17.71 ns | +0.03 ns |
| DC Total Power | 1.9668 mW | 1.9675 mW | +0.0007 mW |

逐顆比對發現 delay_line[1][7:0] 的 8 顆 DFFTRX1 全部替換為 DFFQX1。D 直連 pixel_in，CK 接 clk，RN 移除。同時 w8[7:0] 的 8 顆 DFFQX1 改為 DFFTRX1，D 直連 pixel_in，RN 接 n87 = 非最右欄且非最底列。原本其餘 56 顆 DFFTRX1 仍供 w0/w1/w2/w3/w5/w6/w7 使用。DFFTRX1 的 library 模型於 CK 上升沿 RN=0 寫零，RN=1 取樣 D。以實際 Netlist 的組合邏輯遍歷 16384 組座標，64 個 RN 的真值均符合各自 tap 邊界條件。逐顆接線、驅動與核對結果在 sdf_audit/dff_connections.log。

Top 10 的第 1–7 名由 col_reg[2] 到 col_reg[0,6,5,4,1,2,3]，均為 2.08 ns、slack 17.71 ns。首條依序經 U109、U108、U107、U84、U86、U87、U125，把最右欄檢測傳至 col 的保持／加一選擇。第 8 名 col_reg[2] → state_reg[0] 為 1.95 ns / 17.84 ns。第 9 名 step_cnt_reg[0] → step_cnt_reg[7] 為 1.90 ns / 17.89 ns。第 10 名 col_reg[3] → w0_reg[0] 為 1.75 ns / 17.90 ns。最慢路徑由 V4.4 的 FSM→col 轉為 col→col。

功耗為未回標活動率的 DC 估算，V4.5 的估算略升。其餘影像尺寸未執行 gate-level 驗證。另一份 v1_to_v4_5_comparison.md 收錄歷史報告與隔離重跑的 V1 baseline，並分列原報告結果、DC 估算功耗和明示公式推算的 Cost。官方 top-level Cost 公式和完整約束未核實。

## 交付

保存 window_generator.v、正式 TB、參數 TB、獨立性 TB、run_v4_5.sh、synth_v4_5.tcl、Netlist、SDF、DDC、五份 DC reports、合成與模擬日誌、command.log、sdf_audit/、baseline_v1/ 和 v1_to_v4_5_comparison.md。
