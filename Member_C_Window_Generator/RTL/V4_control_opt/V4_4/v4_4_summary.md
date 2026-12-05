# V4.4 Simplified Window Ready and Coordinate Control Logic Optimization

2026-12-05，於學校工作站的獨立 V4_4 目錄執行。

## V4.3 實際路徑

逐項對照 V4.3 Top 10 和 Netlist。第一條 state_reg[0] → row_reg[6] 依序經 U91 (NAND3X1)、U98 (NAND2X1)、U109 (NAND3BX1)、U108 (NOR3BXL)、U107 (AND4X1)、U93 (OAI21XL)、U96 (NOR2X1)、U95 (CLKINVX1)、U116 (AO22X1)。U91 是 FLUSH 反相解碼，U98 合併 STREAM 與 FLUSH 事件，U109/U108/U107 把 step_cnt 位元及 reset 合成 window_ready。U93 併入 row/col 邊界比較，U96/U95 形成 row 更新及保持訊號，U116 在已儲存 row 與加一結果間選擇。其餘前十路徑共有六條到 row、三條到 col。

## RTL 變更與等價性

- 新增共用 streaming 解碼供 receiving、last_input 與 window_ready 使用，移除 window_ready 的 done 訊號。DONE 時既無 accept_input 也非 flushing，shift_en 必為 0。
- 當 F = FRAME_SIZE 大於 D = CENTER_DELAY 時，FILL 在接受第 D 筆的正緣，由 D−1 加到 D 並進入 STREAM。同一正緣之前仍未飽和。STREAM 是正常尺寸進入 FLUSH 的唯一前置狀態，step 已達 D 且保持飽和。因此所有 reset 後可達狀態中，STREAM 或 FLUSH 都滿足 step=D，IDLE/FILL 不會滿足，DONE 的 shift_en 為 0。reset 有效時兩版均不輸出 ready。故正常尺寸採 !rst && ((streaming && i_valid) || flushing)。
- F≤D 時可能在 step 未飽和就進入 FLUSH。獨立 generate 分支保留 step==D。當 F=D，最後一筆與飽和同拍，FSM 的 last_input 分支優先進入 FLUSH。當 F<D，FLUSH 繼續填入零直到 step 飽和。短幀分支的比較器在預設 128×128 不會 elaboration。
- 原座標進位條件是 window_ready && !(is_right && is_bottom)。row 只在最右欄進位，此時條件可化簡為 window_ready && is_right && !is_bottom。col 在非最右欄時直接加一，在最右欄且非底列時清零，在右下角保持。last_window 仍供 FLUSH 結束判斷。
- 保留 Fill Step Counter、shift_en、Dummy Data MUX、delay line、Zero Padding 與輸出 register。無新增 pipeline。保留連續輸入與每幀 reset 的規格。

## 合成實測

DC S-2021.06-SP2，setup 與 V4.3 逐位元相同。合成腳本僅換產物檔名前綴。使用原 slow/fast libraries、20 ns clock、0/10 ns waveform、一般 compile，報告使用 slow library。

| 指標 | V4.3 | V4.4 | 差異 |
| --- | ---: | ---: | ---: |
| Total Cell Area | 56441.945715 | 56447.037915 | +5.092200 (+0.0090%) |
| Combinational Area | 1001.465987 | 1006.558187 | +5.092200 (+0.51%) |
| Noncombinational Area | 55440.479729 | 55440.479729 | 0 |
| Total Cells | 2272 | 2275 | +3 |
| Combinational Cells | 107 | 110 | +3 |
| Sequential Cells | 2162 | 2162 | 0 |
| Buf/Inv | 9 | 13 | +4 |
| Reference Types | 30 | 28 | -2 |
| DFFRX1 | 26 | 26 | 0 |
| DFFQX1 | 2072 | 2072 | 0 |
| DFFTRX1 | 64 | 64 | 0 |
| Worst Arrival | 2.49 ns | 2.11 ns | -0.38 ns (-15.26%) |
| Worst Slack | 17.30 ns | 17.68 ns | +0.38 ns |
| DC Total Power estimate | 1.9669 mW | 1.9668 mW | -0.0001 mW |

V4.4 Top 10 的第 1–7 名均為 state_reg[0] → col_reg，依報告順序抵達 [0]、[6]、[5]、[4]、[1]、[2]、[3]，Arrival 2.11 ns、Slack 17.68 ns。第 8 名 state_reg[0] → state_reg[0] 為 2.07 ns / 17.72 ns。第 9 名 step_cnt_reg[0] → step_cnt_reg[7] 為 2.02 ns / 17.77 ns。第 10 名 state_reg[0] → row_reg[0] 為 1.98 ns / 17.81 ns。

V4.4 第一條路徑是 U121 的 FLUSH 解碼 → U122 → U120 合併 STREAM 與 i_valid → U98 合併 reset → U95 → U100 加入座標比較 → U101 與 U145 選擇 col 保持或加一。最慢路徑已不經 step 飽和比較，仍經 FSM 解碼及座標選擇。V4.3 與 V4.4 的各自最慢路徑分別經九與八級組合 cell，且後者的 endpoint 已轉到 col。映射後多了四顆 buffer/inverter，總組合 cell 增加三顆，與映射重新分配後的微幅面積增加相符。功耗差僅為估算報告末位。DC 仍回報 VER-318、OPT-998、TIM-134、PWR-414 與 PWR-415。

## 驗證方式與 SDF

使用 NC-Verilog 15.20-s039。正式 GLS 保留 +access+r +define+GLS +ncnowarn+CUVWSP，加入 +sdf_verbose。timing checks 保持啟用。取樣用的 FSDB 名稱已更新，測試未開啟選用的波形輸出。對照 GLS 使用相同 Netlist、SDF 與 TB，載入從原庫抽出的 27 種實際使用 cell 定義與原 UDP。

| SDF 項目 | 完整庫 | 僅實際使用模型 |
| --- | ---: | ---: |
| Path delays | 2673 / 5497 (48.63%) | 2673 / 2673 (100%) |
| Timing checks | 8828 / 10018 (88.12%) | 8828 / 8828 (100%) |
| Width | 4350 / 4713 (92.30%) | 4350 / 4350 (100%) |
| Setuphold | 4478 / 5241 (85.44%) | 4478 / 4478 (100%) |
| 獨立 hold | 0 / 64 | 無此類項目 |

成功回標數完全相同。完整庫的未使用模型多計入 2824 條 path delay、363 項 width、763 項 setuphold 和 64 項獨立 hold。診斷覆蓋率依 NC-Verilog 對實際使用模型的統計。

主產物為 RTL、兩份 TB、run_v4_4.sh、synth_v4_4.tcl、v4_4_window_generator_syn.{v,sdf,ddc}、五份 v4_4_*.rpt、v4_4_*.log、command.log。對照實驗及原模型擷取腳本保存在 sdf_audit/。

128×128 RTL、全庫 GLS 與 27 種 cell 的對照 GLS 均為 11/11 PASS、0 FAIL、0 errors。每個案例皆有 16384 個有效輸出，首筆及 Flush Latency 均為 130 cycles。掃描模擬與 SDF 記錄均無 timing violation 或 Cadence warning/error/fatal，CUVWSP 依原選項抑制。10 組參數化 RTL 測項全過，為 1×1、1×2、1×3、1×7、2×2、3×1、3×5、5×2、7×9、17×13。其資料寬度依原測項使用 4、8 或 12 bits。其他尺寸的 gate-level 時序未測。
