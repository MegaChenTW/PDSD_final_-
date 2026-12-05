# Window Generator V4.3 Control Path Optimization

2026-12-05，於學校工作站獨立的 V4_3 目錄執行。V4.2 作為唯讀來源。

## RTL 與時序證明

令 W = IMG_WIDTH、H = IMG_HEIGHT、F = W × H、D = CENTER_DELAY = W + 1。以每個正緣更新前的值計算，N 是此前已接受的真實 pixel 數，因此在接受輸入的正緣，該筆 pixel 的零起算 index 為 N。

V4.2 的獨立 `input_cnt` 有四個用途。accept_input 比較它與 F，S_FILL 和 S_STREAM 比較它與 F−1，各自決定是否進入 FLUSH，計數 always block 在 reset 清零並在 accept_input 時加一。對 F>D，前 D 個正緣的 pre-edge step 依序為 0 至 D−1，window_ready 尚未成立，座標停在 (0,0)。接受 index D−1 的正緣將 step 飽和到 D，同拍進入 STREAM。下一正緣前 N=D，座標線性 index K=0，因此 N=K+D。

在 STREAM，連續輸入讓 accept_input、shift_en 與 window_ready 在每個有效正緣成立。輸入數與座標線性 index 同拍各加一，所以 N=K+D 逐拍保持。最後一筆真實 pixel 在 N=F−1 時被接受，因此 K=F−1−D。W≥2 時 K=(H−2)W+(W−2)，對預設 128×128，K=16254=(126×128)+126，N=16383。該正緣使用的仍是真實 pixel，正緣後 FSM 才進入 FLUSH，隨後的 shift_data 由 Dummy Data MUX 補零。

W=1 時用同一線性 K 的商與餘數常數，避免 W−2 為負。對 F≤D，最後一筆輸入到達時還未產生第一個 Window，座標不足以區別進度。此時沿用已存在的 step_cnt，於 F−1 偵測最後一筆。F=1 從 IDLE 直接進入 FLUSH，使單像素影像的第 1 筆輸入完成後即能補零。

V4.3 移除 INPUT_CNT_WIDTH、input_cnt、獨立計數區塊與 accept_input 的計數上界。accept_input 由 reset、receiving 和 i_valid 決定。各接收狀態以 accept_input && last_input 完成最後一拍接收，FLUSH 和 DONE 均不接收真實 pixel。終點的除法和餘數由參數決定，為 elaboration 常數。Saturating Step Counter 與其比較器、Dummy Data MUX、座標更新、Zero Padding、介面和資料暫存器保留。使用正整數參數且算式須在 Verilog integer 可表示範圍內。每幀要求連續輸入，DONE 後以 reset 啟動下一幀。參數化結果為 RTL 驗證，GLS 採預設 128×128。

## 驗證與合成

NC-Verilog 15.20-s039。128×128 RTL 與 GLS 均 11 PASS、0 FAIL、0 errors。每個測項皆有 16384 個有效輸出，首筆及 Flush Latency 均為原 TB 口徑的 130 cycles。額外 10 組 RTL 皆通過，依 WIDTH×HEIGHT 為 1×1、1×2、1×3、1×7、2×2、3×1、3×5、5×2、7×9、17×13，最後兩組資料寬度 4 與 12 bits，其餘為 8 bits。額外 TB 檢查各 tap、padding、每拍 valid、接受數、輸出數，且在最後輸入後繼續驅動兩拍 i_valid，以確定 FLUSH 不會接受額外資料。

主 GLS 保持 `+access+r +define+GLS +ncnowarn+CUVWSP`，另加 `+sdf_verbose`。保持 timing checks。正式 RTL/GLS 日誌未出現 timing violation 或 Cadence warning/error/fatal，CUVWSP 按指定抑制。FSDB 名稱已更新，正式測試未啟用選用的波形輸出。

Design Compiler S-2021.06-SP2。V4.2 合成腳本只有產物檔名改版，setup 位元一致，20 ns、waveform {0 10}、slow.db／fast.db 及 compile 流程一致。測得報告使用 slow library。DC 警告有 VER-318 signed-to-unsigned、OPT-998 slow/fast PVT 差異、TIM-134 高 fanout 時脈、PWR-414/PWR-415 活動率未回標。功耗為 DC 估計。

| 指標 | V4.2 | V4.3 | 變化 |
| --- | ---: | ---: | ---: |
| Total Cell Area | 57341.567702 | 56441.945715 | -899.621987 (-1.57%) |
| Combinational Area | 1417.328990 | 1001.465987 | -415.863003 (-29.34%) |
| Noncombinational Area | 55924.238712 | 55440.479729 | -483.758983 (-0.87%) |
| Total cells | 2319 | 2272 | -47 |
| Combinational cells | 138 | 107 | -31 |
| Sequential cells | 2177 | 2162 | -15 |
| Total references | 28 | 30 | +2 |
| DFFRX1 | 41 | 26 | -15 |
| DFFQX1 | 2072 | 2072 | 0 |
| DFFTRX1 | 64 | 64 | 0 |
| Critical Path Arrival | 3.03 ns | 2.49 ns | -0.54 ns (-17.82%) |
| Worst Slack | 16.77 ns | 17.30 ns | +0.53 ns |
| Total Power | 1.9840 mW | 1.9669 mW | -0.0171 mW (-0.86%) |

Top 10 的 1–7 名為 state_reg[0] → row_reg[6]、[5]、[4]、[0]、[1]、[2]、[3]，各為 2.49 ns、slack 17.30 ns。8–10 名為 state_reg[0] → col_reg[0]、[1]、[2]，各為 2.39 ns、slack 17.40 ns。V4.2 的 input_cnt_reg[0] → input_cnt_reg[14] 路徑隨計數器移除。原本 2.82 ns 的 state→row 路徑在 V4.3 成為第一組且縮短 0.33 ns。

## DFFTRX1 與 SDF Audit

`tsmc13.v` 的 DFFTRX1 使用 udp_edfft。CK 上升沿時 RN 低會寫 0，RN 高會取樣 D，Q 輸出儲存值且 QN 反相。對照庫的 UDP 真值表，這是同步低有效清零。逐顆檢查 V4.2 與 V4.3 Netlist，每版 64 顆 DFFTRX1 都是 56 顆 w0/w1/w2/w3/w5/w6/w7 輸出 FF 與 8 顆 delay_line[1] FF。CK 全接 clk，QN 全未接，RN 接資料路徑的清零條件。V4.3 例：w1 的 RN 接 n37（row 非頂列），delay_line[1] 的 D 直接接 pixel_in，RN 接 n89（非 FLUSH）。因此合成把部分 Zero Padding 與 Dummy Data MUX 的清零條件映射到 FF。RTL 中的兩個功能都保留。逐顆接線及驅動閘列在 `sdf_audit/dfftrx1_connections.txt`。

| 回標項目 | 完整 tsmc13.v | 只載入本 Netlist 使用的 29 種同一模型 |
| --- | ---: | ---: |
| Path delays | 2672 / 5489 (48.68%) | 2672 / 2672 (100%) |
| Timing checks | 8828 / 10018 (88.12%) | 8828 / 8828 (100%) |
| width | 4350 / 4713 (92.30%) | 4350 / 4350 (100%) |
| setuphold | 4478 / 5241 (85.44%) | 4478 / 4478 (100%) |
| 獨立 hold | 0 / 64 | 無獨立 hold 項 |

對照模擬使用相同 Netlist、SDF、TB 測項及 timing-check 選項，只從原始庫取出實際使用的 cell 定義和 UDP，模型內容不變。回標成功數相同。差了 2817 條 path delay、363 項 width、763 項 setuphold、64 項獨立 hold，全為完整載入庫時納入統計的額外未使用模型項。單顆 DFFQX1 加完整庫的對照也重現 64 項獨立 hold 的分母。DFFTRX1 自身的 specify 以 setuphold 檢查 D 與 RN，並以 width 檢查 CK。SDF 的分開 SETUP/HOLD 對應模型的 setuphold。100% 指 NC-Verilog 對本設計實際使用模型回報的回標覆蓋率。設計驗證的主結果保留完整 tsmc13.v。

## 產物

RTL、兩份 TB、`run_v4_3.sh`、`synth_v4_3.tcl`、`v4_3_window_generator_syn.{v,sdf,ddc}`、五份 `v4_3_*.rpt`、主模擬和合成 `v4_3_*.log` 及 `sdf_audit/`。

僅載入用到的 cell 模型的補充 GLS 同樣通過 11/11，0 FAIL、0 errors，日誌中無 timing violation。原始全庫 GLS 與補充 GLS 的紀錄均已保存。
