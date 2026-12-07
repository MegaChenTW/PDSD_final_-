# PDSD Final — Edge Detection Engine

128 × 128 RGB 影像的邊緣偵測硬體。資料流：

```mermaid
flowchart LR
    RGB[RGB 24-bit] --> G[RGB to Gray<br/>A]
    G --> W1[Window Gen 1<br/>C]
    W1 --> M[Mean Filter<br/>B]
    W1 --> N[Median Filter<br/>B]
    M --> X[Mode MUX<br/>C]
    N --> X
    X --> W2[Window Gen 2<br/>C]
    W2 --> S[Sobel + Threshold<br/>A]
    S --> E[edge_x / edge_y]
```

完整介面、位寬、時序協定與分工請看
**[docs/Edge_Detection_Design_Spec.md](docs/Edge_Detection_Design_Spec.md)**。

> 目前進度：A 的 `rgb_to_gray` / `sobel` 已完成 RTL、unit TB、server 合成與
> SDF GLS；B/C 仍為骨架。請在自己的 branch 上補完，不要直接改 `main`。
> 文件規則：`Documentation/` 只放課堂講義與助教原始文件，團隊設計討論放 `docs/`。

---

## 目錄結構

```text
PDSD_final_-/
├── RTL/
│   ├── edge_detection_engine.v   # C：Top module（整合）
│   ├── rgb_to_gray.v             # A
│   ├── window_generator.v        # C：實例化兩次
│   ├── mean_filter.v             # B
│   ├── median_filter.v           # B
│   └── sobel.v                   # A
├── Unit_Test/
│   ├── tb_rgb_to_gray.v          # A
│   ├── tb_window_generator.v     # C
│   ├── tb_mean_filter.v          # B
│   ├── tb_median_filter.v        # B
│   └── tb_sobel.v                # A
├── Reference_Model/
│   └── golden_model.py           # B
├── SYN/
│   ├── DC_syn.tcl                # C
│   ├── constraint.sdc            # C
│   ├── report/                   # DC 報告（產物，不進版控）
│   └── output/                   # netlist / SDF（產物，不進版控）
├── Simulation/
│   ├── RTL_SIM/                  # RTL 模擬產物
│   └── GLS/                      # Gate-level 模擬產物
├── pattern/                      # 官方測試資料（保持相對路徑）
├── scripts/                      # check_conventions.sh、run_unit_tests.sh
├── .github/                      # CI、PR 模板、CODEOWNERS
├── AGENTS.md                     # 團隊與所有 agent 共用的工作規則（進版控）
├── AI_Log/                       # 每人的人機協作紀錄
├── Documentation/                # 課堂講義、助教原始文件（唯讀參考）
├── docs/                         # 團隊討論、設計決策、介面時序、量測
└── README.md
```

## 文件放置規則

- **`Documentation/`**：只放課程與助教提供的講義、PDF、官方 RTL/TB/SYN 範本。
  這是唯讀參考，不要把團隊自己的設計文件寫進來。
- **`docs/`**：團隊討論、設計決策、模組介面、時序、量測與驗證紀錄都放這裡。
  例如 `docs/A_Design_Notes.md`、`docs/B_Verification.md`。
- **`README.md`**：給所有人看的入口與目錄說明；Git 流程獨立放在
  [`docs/Git_Workflow.md`](docs/Git_Workflow.md)。
- **`AI_Log/`**：Human–AI Collaboration Log，依 `AI_Log/<member>_<topic>.md` 命名。
- **`AGENTS.md`**：團隊與所有 agent 共用的工作規則，**進版控**。Codex、OpenCode、
  Claude Code 都會讀 root 的 `AGENTS.md`，所以規則寫在這裡才約束得到別人的 agent。
  只屬於你機器或工具鏈的筆記放 `AGENTS.local.md`（已列入 `.gitignore`）。

官方文件與團隊文件分開，避免之後更新課堂講義時覆蓋掉我們的設計紀錄。

## RTL 命名規則

- 選定版本：`<module>.v`（檔案開頭標 `Version: v1` 或該模組版本，如 C `v4.5`）
- 其他版本：`<module>_v<number>.v`，例如 `rgb_to_gray_v2.v`、`sobel_v4.v`
- 檔名必須和 module name 一致；不要用 `windows_generator`、`_pipe3` 這類字串。
- 每個檔案開頭都要寫 `Version`、`Approach`、`Selected`、`Latency`。
- 完整規範見 [`docs/RTL_Naming_Convention.md`](docs/RTL_Naming_Convention.md)。

## 分工

| Member | 模組 | 主要檔案 |
|---|---|---|
| A | RGB to Gray、Sobel + Threshold | `RTL/rgb_to_gray.v`、`RTL/sobel.v` 與 `*_v*.v`、對應 `Unit_Test/` |
| B | Mean、Median、Golden Model、System Verification | `RTL/mean_filter.v`、`RTL/median_filter.v`、`Reference_Model/golden_model.py` |
| C | Window Generator、Control、Top、Synthesis、GLS | `RTL/window_generator.v`、`RTL/edge_detection_engine.v`、`SYN/` |

**只修改自己負責的檔案。** `RTL/edge_detection_engine.v`、`README.md`、
`docs/`、`.gitignore` 這類共用檔案要先在群組講一聲再動，避免互相覆蓋。

---

## Git 協作方式

Branch 策略、commit 格式、PR 流程、衝突處理、不可 commit 的產物與常用指令，
都整理在 **[docs/Git_Workflow.md](docs/Git_Workflow.md)**。

三個重點：

- 每人一條 branch：`feat/a`、`feat/b`、`feat/c`。`main` 是整合分支，只接受 PR。
- 開工前先 `git switch main && git pull --rebase origin main`，回到自己的 branch
  後再 `git rebase main`。
- 只 commit 自己負責的檔案，不要用 `git add -A` 把別人的半成品或模擬產物帶進去。

---

## 官方檔案注意事項

- 官方 Top module 的 port 名稱、順序與 testbench 以助教原始模板為準；
  本 repo 的 `edge_detection_engine.v` 只是整合骨架。
- 官方 TCL / testbench 的 RTL 讀取路徑與相對路徑由 C（整合者）統一確認。
- `pattern/` 保留官方測試資料與相對路徑，不要在裡面重新命名檔案。
- Control Logic 與 Mode MUX 由 C 負責，不強制獨立成檔案。
