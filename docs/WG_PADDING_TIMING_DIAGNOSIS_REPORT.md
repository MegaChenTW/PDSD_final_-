# WG Padding Timing Warning 診斷與可靠性改善

## 1. Executive Summary

**本輪推薦雙 V5.1 @ 2.75 ns，實測 Cost 為 27.11070 × 10⁹。** 官方四圖、完整 hidden-like 及所測五種 reset-release phase 均通過且無 runtime 警告。相較雙 V4.5 @ 3.0 ns 的 Cost 低 9.79%，但最差 setup slack 只有 **+0.00266 ns**。2.5 ns 的官方四圖雖然通過，仍因額外測試有警告而排除。

**雙 V5.1（B1）在 3.0 ns 將原有 padding RN warnings 從 32 降為 0。** 官方四圖 RTL／SDF GLS 及 48 幀＋8 次 abort/reset 的 hidden-like RTL／SDF GLS 皆通過，兩顆 WG 的首筆與 flush 維持 130 拍。相較雙 V4.5（B0），面積從 **150,299.679765** 降為 **147,709.447278**，Cost 低 **1.72%**。代價是 setup slack 從 **+0.35384 ns** 降至 **+0.00807 ns**，最差路徑移到 WG1 的 boundary flag 經遮罩進 Median。

**WG padding 警告與外部 reset release 是不同的檢查。** B1 在官方負緣解除與既有 STREAM 中途重置案例均無警告；3.0 ns 的 75% 相位卻觸發 WG 控制暫存器的 async reset release 檢查。該相位未通過，任意解除相位沒有得到驗證。B0 正式候選保留，所有實驗均獨立存放。

## 2. 原始 Warning 的根本原因

### 2.1 Cell 與 RTL 對應

TSMC13 `DFFTRX1` 的 RN 是**低有效同步清零**。Cell model 的 `udp_edfft` 以正緣且清零為低的分支輸出 0，RN 單獨轉換時保持先前狀態。其 `specify` 使用 CK→Q arc，並以 RN 的上升及下降緣分別做條件 `$setuphold`。V4.5 RTL 的 `padded_w* = boundary ? 0 : raw_w*` 後接 window register，DC 將多個 tap 的 AND/mux 與暫存功能併成此同步清零腳。RN 是 row/column 解碼的輸出；外部 reset 透過 row/column 的 `DFFRX1` 改變解碼輸入。

### 2.2 兩個代表性波形

| 量測 | A．官方正常框切換，V4.5 @ 2.75 ns | B．Hidden-like STREAM abort，Compact V4.5 @ 3.0 ns |
| --- | --- | --- |
| 輸入來源 | 先前 `AB_tight_2p75` 的官方四圖 GLS | `AB_compact_3p0`，abort id 2 後 |
| 實例及 cell | `u_w1/w6_reg[7]`，DFFTRX1 | `u_w1/w1_reg[7]`，DFFTRX1 |
| D／Q／CK | `delay_line[2][7]`／`w6[7]`／clk | `delay_line[257][7]`／`w1[7]`／clk |
| RN 邊緣時間 | ↑ 45,846.453 ns | ↓ 53,464.234 ns |
| 造成 warning 的 CK 正緣 | 45,846.625 ns | 53,464.500 ns |
| RN 先到 CK | 172 ps | 266 ps |
| SDF MAXIMUM setup／hold | 217／−104 ps | 377／−129 ps |
| 實際 setup 缺額 | **45 ps** | **111 ps** |
| 座標／RN 來源 | `n2 = !is_bottom & !is_left`，上下兩路重收斂 | `n31 = (row != 0)` |
| Warning 當拍 | rst=1，WG1 valid=0，top valid=0；D=0，Q=0 | rst=1，WG1 valid=0，top valid=0；D=0，Q=1 |
| Notifier 後的 Q | 45,847.079 ns 變 X | 53,465.097 ns 變 X |

- **A 是短脈衝。** 正式 TB 在完成上一框後於 **45,845.250 ns** assert reset。波形顯示 row／column 從 127 清到 0。Bottom 解碼先解除，Left 解碼稍後生效，RN 由 0 暫時升為 1，在 **45,847.110 ns** 回 0，脈寬 **657 ps**。雖然 warning 來自官方流程，這個代表案例發生在兩張圖之間，並非有效的 window。
- **B 是單次下降。** STREAM 尚有 valid 時，TB 於 **53,463.000 ns** assert reset，WG1 valid 在 **53,463.712 ns** 降為 0。row 歸零後，OR tree 令 RN 從 1 降為 0。當次波形的警告窗口沒有看到像 A 一樣先升後降的脈衝。
- 兩次 monitor 的 Q 都因 notifier 變 X，但當時 WG1 和 top valid 均為 0。這說明為何該兩個事件未造成 golden mismatch，且不能將其他 reset 相位或其他映射一概視為安全。

## 3. STA 與 GLS 為何不同

| 既有 DDC 定向 STA | A．`w6_reg[7]/RN` | B．`w1_reg[7]/RN` |
| --- | --- | --- |
| 屬於 `all_registers -data_pins` | 是 | 是 |
| 最差同步 launch | `u_w1/col_reg[3]` | `u_w1/row_reg[3]` |
| `report_timing -to RN` setup slack | +0.55171 ns | +1.00441 ns |
| `report_timing -to RN` hold slack | +0.86262 ns | +0.70039 ns |
| `report_timing -from rst -to RN` | No paths | No paths |

RN endpoint **有**被一般同步 STA 納入。同步報告以 row／column 的 CK→Q 發射及後續邏輯為基礎。外部 rst 可非同步清除這些暫存器，改變解碼多個輸入的實際到達順序；正式 setup 路徑沒有把這個非同步事件當作跨暫存器的資料發射。SDF GLS 則逐事件觸發 RN 對 CK 的 `$setuphold`，因此能在 WNS 為正時觀察到 reset 所致的短脈衝或較晚的單邊轉換。這兩例沒有使用 timing exception，也沒有停用 notifier 或 timing checks。

## 4. V4.5 與 V5.1 架構差異

| 內容 | B0 · V4.5 | B1 · V5.1 |
| --- | --- | --- |
| 像素 delay line | 258 個 8-bit stage | 259 個 8-bit stage |
| 最後一級 | 72-bit 已遮罩 window registers | 四個 boundary flag registers，同一拍取對齊的 taps，輸出再遮罩 |
| Mask 輸出 | 暫存 | 組合 |
| WG1／WG2 首筆、flush | 130／130 拍 | 130／130 拍 |
| 3.0 ns WG 內 DFFTRX 顆數 | 64／64 | 0／1 |

V5.1 移除了原本的 `w6_reg[7]`、`w1_reg[7]` 等遮罩暫存。3.0 ns 的 WG2 仍有一顆 `output_bottom_reg` 映射為 DFFTRX1，屬於 boundary flag，RN 定向 STA 為 **+1.77904 ns**，官方與 hidden-like 均未觸發此腳的警告。在 2.75 ns 的重新映射中，兩顆 WG 各有一顆 `output_bottom_reg` 使用 DFFTRX。由於遮罩移至暫存之後，跨模組建立了新的 flag → output mask → 下游組合路徑，這是 B1 setup margin 較低的原因。

## 5. 修正方法與 Mapped Hardware

- **B1 · V5.1 直接替換**。兩顆 WG 改用先前保存的 V5.1，沒有改 port、控制協定或 A/B 算術。輸出 tap 與 flags 同拍，遮罩轉換在輸出之後完成。
- **B2 · V4.5 data-bank split**。保留 72-bit registered window。將遮罩與一般 DFF 分在不同、可從 RTL 展開的子模組。全晶片實際可連結的版本有 **144 個**普通 window data DFF，WG1/WG2 的 DFFTRX 都是 0 顆。第一版參數化 helper 在官方 DC flow 未成功 link，第二個 RTL 副本的 loop-header `genvar` 不相容於官方 Verilog 模式；兩次失敗資料完整保留，但不列入面積或時序比較。最終的 bit helper 使用 Verilog-2001 的外部 `genvar` 與 `generate`，助教 Tcl、SDC 和 library 維持原樣。
- **B2 的代價**。原 RN warnings 改成普通 D 腳的 setup warnings。官方首例在 **1.500 ns**，`u_w1/g_pad1[0].u_data/q_reg` 的 D 於 **1.351 ns** 下降，只留 **149 ps**，需要 **253 ps**，差 **104 ps**。啟動／reset 相關的資料變化仍可抵達 D。四圖像素通過不代表 timing-check clean。
- **B3**：B1 已在 3.0 ns 完成主要驗證，未另改 WG counter 或引入更多架構。

## 6. 正式驗證與 Reset Phase

### 6.1 官方四圖與 Hidden-like

五個可連結的量測版本皆有四圖 RTL 與 SDF MAXIMUM GLS 原始 log，各圖 **16,384** 筆。另在獨立 TB 副本加入只觀察的計數器，不動 scoring 判斷，兩個模擬層級都量得四圖 **0 valid gaps、0 X/Z**、每圖 **16,384** 筆。官方計分 log 的四圖週期固定為 **16,666／16,666／16,661／16,661**，合計 **66,654 cycles**。

同一份 hidden-like corpus 的五個版本都完成 **48 完整幀＋8 個 abort/reset**，每版 RTL／GLS 完整幀共 786,432 個樣本，checker **0 errors**。兩顆 WG 在每個完整幀的 輸入／輸出筆數、首尾 130 cycles 與 0 gaps 都一致。功能比較含 golden pixel、順序、合法框邊界及擾動 flush。在 B0，32 個 RN 警告集中於 id 2、13 的 STREAM abort 之後；B1 3.0 與 2.75 ns 均為 0。B2 的 687 個 hidden-like 警告均發生於 D 腳。B1 2.5 ns 為 162 個（**110 個 D、52 個 RN**），首例在 **1.250 ns**，`u_w2/output_top_reg` 的 D 先到 97 ps，所需 140 ps。

### 6.2 Reset Release Phase Sweep

每個相位各跑 Mean／Median 兩組，RTL 四個試件的 20 組相位都無錯。下表是 GLS，50% 相位等同原官方負緣解除。對應的時間、首違例與註記覆蓋見 CSV。

| 候選 | 10% | 25% | 50% | 75% | 90% |
| --- | --- | --- | --- | --- | --- |
| `B1_3p0` | 通過，0 警告 | 通過，0 警告 | 通過，0 警告 | 功能 FAIL，104 警告 | 通過，0 警告 |
| `B1_2p75` | 通過，0 警告 | 通過，0 警告 | 通過，0 警告 | 通過，0 警告 | 通過，0 警告 |
| `B1_2p5` | 功能 PASS，6 警告 | 功能 PASS，6 警告 | 功能 PASS，6 警告 | 功能 FAIL，36 警告 | 功能 PASS，6 警告 |
| `B2_data_3p0` | 功能 PASS，40 警告 | 功能 PASS，40 警告 | 功能 PASS，40 警告 | 功能 FAIL，152 警告 | 功能 PASS，40 警告 |

**外部 reset 解除路徑的實際波形**：B1 在 3.0 ns、75% 的首例是 `u_w1/step_cnt_reg[7]` 的 DFFRX1，屬於非同步 reset 的解除檢查。外部 rst 在 **15.750 ns** 解除，RN 在 **16.266 ns** 上升，距 CK **16.500 ns** 只有 **234 ps**，需要 **268 ps**，差 **34 ps**。Notifier 觸發後 Q 在 **16.923 ns** 變 X。90% 時，RN 在 **16.716 ns** 才上升，晚於 16.500 ns CK，且在下一個 CK 前穩定。這說明同一映射的兩個受測相位可能得到不同結果。2.75 ns 五點通過的結論只適用於這些相位、這份 pre-layout netlist／SDF 和既有測資。

## 7. Area、Timing、Cost

| Candidate | WG1／WG2 | Clock（ns） | Cell Area | Setup Slack（ns） | Fast Internal Hold（ns） | 官方 RTL | 官方 GLS 像素 | 官方警告 | Hidden-like 警告 | WG 首筆／flush（拍） | 實測 Cost（×10⁹） |
| --- | --- | ---: | ---: | ---: | ---: | --- | --- | ---: | ---: | --- | ---: |
| `B0_3p0` | V4.5 | 3.0 | 150,299.68 | +0.35384 | +0.14694 | 4/4 | 4/4 | 0 | 32 | 130／130 | 30.05422（不列入） |
| `B1_3p0` | V5.1 | 3.0 | 147,709.45 | +0.00807 | +0.14694 | 4/4 | 4/4 | 0 | 0 | 130／130 | 29.53628 |
| `B2_data_3p0` | V4.5 data-bank split | 3.0 | 150,839.45 | +0.33555 | +0.14694 | 4/4 | 4/4 | 49 | 687 | 130／130 | 30.16216（不列入） |
| `B1_2p75` | V5.1 | 2.75 | 147,904.65 | +0.00266 | +0.14694 | 4/4 | 4/4 | 0 | 0 | 130／130 | 27.11070 |
| `B1_2p5` | V5.1 | 2.5 | 148,150.77 | +0.00204 | +0.14694 | 4/4 | 4/4 | 0 | 162 | 130／130 | 24.68710（不列入） |

Cost = Total Cell Area × 66,654 cycles × Clock Period。3.0／2.75／2.5 ns 的四圖總時間依序 **199,962／183,298.5／166,635 ns**。「不列入」為保留對照實測乘積，該版有 runtime warning。原 B0 作比較基準。所有 DDC 的官方負 hold 逐條核對都是 `i_valid`、`rgb_in[23:0]` 到 top input registers，最差 **−0.08827 ns**。表中的 fast hold 是另讀同一份 DDC 的內部 DFF 診斷，未修正正式 I/O 約束；所以任何版本都沒有宣稱整套正式 STA 的 setup 與 hold 同時 MET。

| Candidate | WG1 → Mean Slack | WG1 → Median Slack | WG2 → Sobel Slack | Boundary Logic → Capturing Reg Slack | WG1／WG2 DFFTRX | Full-chip DFFTRX | 官方 SDF path／check 註記 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| `B0_3p0` | +1.54460 | +0.35384 | +1.61486 | +0.80171 | 64／64 | 186 | 81.60%/94.73% |
| `B1_3p0` | +1.11539 | +0.00807 | +1.01529 | +1.64476 | 0／1 | 59 | 81.85%/94.57% |
| `B2_data_3p0` | +1.65219 | +0.50028 | +1.75786 | +0.92218 | 0／0 | 58 | 81.81%/94.67% |
| `B1_2p75` | +0.73173 | +0.00266 | +0.76529 | +1.52904 | 1／1 | 60 | 81.99%/94.59% |
| `B1_2p5` | +0.43484 | +0.00204 | +0.51529 | +1.27904 | 1／1 | 60 | 82.13%/94.63% |

B1 的 remaining DFFTRX 包含 boundary flag，例如 3.0 ns 的 WG2 `output_bottom_reg` 是 DFFTRX1，RN rise/fall setup **0.222／0.351 ns**。2.75 與 2.5 ns 的 WG1 另有一顆 DFFTRX4，RN rise/fall setup **0.158／0.228 ns**。SDF arcs 仍在，模型和 timing checks 均保留。完整 library 的 SDF 註記百分比以實際 simulator 統計為準。

## 8. 推薦與限制

1. **性能與本輪驗證覆蓋優先：B1 @ 2.75 ns。** 官方、hidden-like、五點 phase sweep 都零警告，Cost **27.11070 × 10⁹**，比 B0 @ 3.0 ns 低 **9.79%**。最差路徑是 `u_w1/output_bottom_reg → u_median/col0_reg[12]`，setup 只剩 **2.66 ps**。對 clock skew、PVT、佈局後寄生或其他 reset 相位的容忍度，尚無本次的實測證明。
2. **3.0 ns 替代：B1 @ 3.0 ns。** 官方與 hidden-like 都零警告，有 **8.07 ps** setup 餘裕，Cost **29.53628 × 10⁹**。75% reset release 已實測功能失敗，因此只在沿用已驗證 reset 協定的條件下保留。保留原 B0 @ 3.0 ns 及 4.75 ns 正式候選供團隊比較。
3. **排除 2.5 ns 與 B2。** V5.1 @ 2.5 ns 的官方四圖通過，但 hidden-like 有 162 個 runtime warnings，75% phase 的 GLS 也失敗。B2 改成普通 DFF 仍有 49 個官方、687 個 hidden-like 的 D 腳警告。沒有以 SDC、cell mapping 限制或停用時序檢查掩蓋結果。

## 9. Appendix · 原始證據與重現

工作站獨立目錄為 `/home/PDSD115/PDSD115a08/Member_C_Window_Generator/wg_padding_audit_20261213`。各候選的 `full/<run>/SYN/output/` 留存原始 mapped Verilog、SDF、DDC，`SYN/report/` 含 area、setup、hold、25 條負 hold、Top 50、boundary 和跨模組報告。`SIM/` 保存官方 log、annotation log。`hidden_{rtl,gls}/` 和 `phase_sweep/` 保存各份原始測試。

- [候選比較 CSV](../Member_C_Window_Generator/Runs/WG_Padding_Timing_Diagnosis/candidate_results.csv)
- [Scoped timing paths CSV](../Member_C_Window_Generator/Runs/WG_Padding_Timing_Diagnosis/scoped_paths.csv)
- [Reset phase 結果與逐條 warning](../Member_C_Window_Generator/Runs/WG_Padding_Timing_Diagnosis/phase_results.csv) · [所有 warning events](../Member_C_Window_Generator/Runs/WG_Padding_Timing_Diagnosis/warning_events.csv)
- [A．官方框切換 VCD](../Member_C_Window_Generator/Runs/WG_Padding_Timing_Diagnosis/waveforms/A_official/bench/rn_warning.vcd) · [波形事件 CSV](../Member_C_Window_Generator/Runs/WG_Padding_Timing_Diagnosis/waveforms/A_official/waveform_events.csv)
- [B．STREAM reset VCD](../Member_C_Window_Generator/Runs/WG_Padding_Timing_Diagnosis/waveforms/B_stream_reset/bench/rn_warning.vcd) · [波形事件 CSV](../Member_C_Window_Generator/Runs/WG_Padding_Timing_Diagnosis/waveforms/B_stream_reset/waveform_events.csv)
- [外部 reset 75% VCD](../Member_C_Window_Generator/Runs/WG_Padding_Timing_Diagnosis/waveforms/reset_release_75/bench/external_reset.vcd) · [外部 reset 90% VCD](../Member_C_Window_Generator/Runs/WG_Padding_Timing_Diagnosis/waveforms/reset_release_90/bench/external_reset.vcd)
- [V5.1 3.0 ns 整合 RTL](../Member_C_Window_Generator/Runs/WG_Padding_Timing_Diagnosis/full/B1_3p0/RTL/edge_detection_engine.v) · [V5.1 2.75 ns 整合 RTL](../Member_C_Window_Generator/Runs/WG_Padding_Timing_Diagnosis/full/B1_2p75/RTL/edge_detection_engine.v)
- [完整本機證據壓縮檔](../Member_C_Window_Generator/Runs/WG_Padding_Timing_Diagnosis/WG_PADDING_EVIDENCE.tar.gz)

在工作站以 Bash 使用隔離 replay 目錄，以下命令重現主要比較。測試波形另用複本局部觀察，不更動原官方 TB 或 SDF。

```bash
root='/home/PDSD115/PDSD115a08/Member_C_Window_Generator/wg_padding_audit_20261213'
export B_BASE='/home/PDSD115/PDSD115a08/Member_C_Window_Generator/member_b_speed.wEQlm24b/full/AB_compact_3p0'
export SPEED_ROOT='/home/PDSD115/PDSD115a08/Member_C_Window_Generator/member_b_speed.wEQlm24b'
export HIDDEN_REF='/home/PDSD115/PDSD115a08/Member_C_Window_Generator/FINAL_DFF_VERIFICATION'
export RESET_REF='/home/PDSD115/PDSD115a08/Member_C_Window_Generator/RESET_RELEASE_DFF_4p75ns'
replay=$(mktemp -d "$root/replay.XXXXXXXX")
cp -r "$root/rtl" "$replay/"
cp "$root"/{run.py,run_hidden.py,phase_sweep.py,run_official_observer.py,wg2_monitor.vh,wg2_check.vh,verify_sta.tcl,cross_sta.tcl,boundary_sta.tcl,trace_warning.py,trace_external_reset.py,vcd_events.py,summarize.py} "$replay/"
cd "$replay"
python3 run.py \
  full:B0:3.0:rgb_csa,mean_hybrid,median_parallel,sobel_csa_compact:rsg \
  full:B1:3.0:rgb_csa,mean_hybrid,median_parallel,sobel_csa_compact,wg_v51:rsg \
  full:B2_data:3.0:rgb_csa,mean_hybrid,median_parallel,sobel_csa_compact,wg_data_pin:rsg \
  full:B1:2.75:rgb_csa,mean_hybrid,median_parallel,sobel_csa_compact,wg_v51:rsg \
  full:B1:2.5:rgb_csa,mean_hybrid,median_parallel,sobel_csa_compact,wg_v51:rsg
python3 run_hidden.py B0_3p0 B1_3p0 B2_data_3p0 B1_2p75 B1_2p5
python3 run_official_observer.py B0_3p0 B1_3p0 B2_data_3p0 B1_2p75 B1_2p5
python3 phase_sweep.py B1_3p0 B2_data_3p0 B1_2p75 B1_2p5
dc=/usr/cad/synopsys/synthesis/cur/amd64/syn/bin/dc_shell
for syn in full/*/SYN; do
  (cd "$syn"; "$dc" -f "$replay/cross_sta.tcl" > cross_sta.log 2>&1)
  (cd "$syn"; "$dc" -f "$replay/boundary_sta.tcl" > boundary_sta.log 2>&1)
done
python3 trace_warning.py
python3 vcd_events.py > waveform_summary.txt
python3 trace_external_reset.py
python3 summarize.py > summary.json
```

DC 使用原版 `DC_syn.tcl`、TSMC13 slow、官方 uncertainty、I/O delays 與 load。SDC 與原官方 TB 核對只有週期不同。隱藏型回歸沿用既有 stimulus、golden、驗收邏輯及 frame latency，加印 WG1／WG2 觀察資料。Phase sweep 只調週期及已知全系統預期 latency，取樣方式和 reset stimulus 保持原樣。原 4.75 ns 比較中 V5.1 減少 area、降低跨模組 setup margin 的趨勢在本次重現，來源見工作站原報告 `/home/PDSD115/PDSD115a08/Member_C_Window_Generator/ab_v45_v51_4p75.B3tAsJqB/FULLCHIP_AB_REPORT.md`，以及 [速度版正式候選](FULLCHIP_SPEED_OPTIMIZATION_REPORT.md) 和 [4.75 ns 全晶片 STA](FULLCHIP_SETUP_TIMING_ANALYSIS.md)。
