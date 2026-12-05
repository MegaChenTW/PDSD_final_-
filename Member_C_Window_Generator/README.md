# Member C — Window Generator

個人開發資料夾；不是官方提交套件。共同介面見 Documentation/Edge_Detection_Design_Spec_v2.md。V1 額外支援 bubble，其他組員仍依 v2 連續串流協定。

## 目錄
- RTL/V1_baseline：完整 V1 RTL（依前一則程式整理，保留 FSM、三種計數資訊、座標 counter、reset 與 registered output）。
- RTL/V2～V5：最佳化候選，只有說明檔，尚未實作。
- Testbench：獨立 self-checking TB，不依賴其他組員。
- SYN：共用 unit DC Tcl / SDC 模板。
- Config：工作站路徑與 clock 設定。
- Scripts：RTL、DC、GLS 操作腳本。
- Runs：各版本的產物與報告，執行時建立。
- Documentation / AI_Log：設計與驗證紀錄。

## 工作站操作（從根目錄）
```bash
bash Scripts/run_rtl.sh V1_baseline small bubble
bash Scripts/run_rtl.sh V1_baseline full bubble
cp Config/setup.example.sh Config/setup.local.sh
# 編輯 setup.local.sh：填入實際 target/link library、cell Verilog 路徑及 clock
# 補齊 SYN/constraint.sdc 的 I/O 約束，再執行
bash Scripts/run_syn.sh V1_baseline
bash Scripts/run_gls.sh V1_baseline bubble
```
V3 後改用 `continuous` 作為 RTL 第三參數／GLS 第二參數。GLS 僅使用預設 128×128 netlist，不可用 SMALL。修改 latency 的版本須同步調整 TB 的首筆延遲期望。

## 注意
- 目前無 ncverilog、Design Compiler、TSMC library，未執行 HDL compile、simulation、SDF 或合成。
- 20 ns 是可修改的起始測試值，不是最佳時脈。DC/GLS 須使用相同週期。
- 單元 SDC 尚未填入正式 I/O delay/load/uncertainty；不能直接用其結果宣稱官方整體 cost。Power report 未提供活動率，僅作估計。
- GLS 請確認 timing checks、SDF annotation 與 cell model；TB 於 posedge 前值取樣。
- 版本間用相同 library、clock、pattern、constraint 比較；最終以官方 top-level RTL/GLS 及 Cost 為準。
- V1 支援 IMG_WIDTH/HEIGHT >=2；正式介面為 8-bit、128×128。
