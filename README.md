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
- **`README.md`**：給所有人看的入口、目錄說明與 Git 流程。
- **`AI_Log/`**：Human–AI Collaboration Log，依 `AI_Log/<member>_<topic>.md` 命名。
- **`AGENTS.md`**：本機 AI/agent 指令檔，依個人工具鏈調整，已列入 `.gitignore`，
  不進版控；不要把它當成團隊共用文件。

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

# Git 協作方式

## 0. 一次性環境設定

每個人都用自己的 GitHub 帳號與 SSH key，不要共用帳密。

```bash
git config --global user.name  "你的名字"
git config --global user.email "你的 GitHub Email"

# 產生 SSH key（已有可跳過）
ssh-keygen -t ed25519 -C "你的 GitHub Email"
cat ~/.ssh/id_ed25519.pub
```

把 `id_ed25519.pub` 的內容貼到 GitHub：
**Settings → SSH and GPG keys → New SSH key**。

測試連線：

```bash
ssh -T git@github.com
# Hi <你的帳號>! You've successfully authenticated...
```

## 1. Clone

```bash
git clone git@github.com:MegaChenTW/PDSD_final_-.git
cd PDSD_final_-
```

> Repo 名稱是 `PDSD_final_-`（結尾是底線加減號），不是 `PDSD_final-`。
> 如果 clone 出現 `Repository not found`，先確認名稱與 SSH key 權限。

## 2. 給組員 push 權限（Owner 操作）

Repo 是 public，任何人可以讀取與 fork，但**要 push 就必須有 Write 權限**。
由 owner 把組員加進 collaborator：

1. 開 `https://github.com/MegaChenTW/PDSD_final_-/settings/access`
2. 點 **Add people**，輸入組員的 GitHub 帳號或 Email
3. 權限選 **Write**（可 push branch、開 PR，不能改 repo 設定）
4. 送出邀請後，組員到 GitHub 通知或 Email 按 **Accept invitation**

| Role | 能做什麼 | 建議 |
|---|---|---|
| Read | 看 code、開 issue | 不用給 |
| **Write** | push branch、開 PR | **組員給這個** |
| Maintain / Admin | 改 repo 設定、管理權限 | 只給 owner |

接受邀請後，組員就能 `git push -u origin feat/a`，第一次 push 新 branch
會自動在 GitHub 上建立，**不需要 owner 再額外開 branch 或給權限**。

### 建議同時保護 main

到 **Settings → Branches → Add branch protection rule**（新版是 Rulesets）：

- Branch name pattern：`main`
- 勾 **Require a pull request before merging**（至少 1 個 approval）
- 勾 **Block force pushes**
- 不要開放 bypass

保護只作用在 `main`，組員推自己的 feature branch 完全不受影響。

### 替代方案：Fork（不想給 Write 時）

如果對方只是外部協助，或不想讓對方直接寫 repo：

1. 對方按 **Fork**，得到自己的 `https://github.com/<對方>/PDSD_final_-`
2. clone 自己的 fork，push 到自己的 fork
3. 開 PR：`<對方>:branch` → `MegaChenTW:main`
4. owner 在 GitHub 按 Merge 即可

## 3. Branch 策略（每人一條）

> **建議只開三條 branch：`feat/a`、`feat/b`、`feat/c`。** 每人所有模組都在
> 自己那條 branch 上完成，不要一個人開一堆 branch，也不要直接在 `main` 開發。
> Write 權限已包含「建立並 push 新 branch」，不用再申請。

| Branch | 負責人 | 涵蓋範圍 |
|---|---|---|
| `feat/a` | A | RGB to Gray、Sobel + Threshold |
| `feat/b` | B | Mean Filter、Median Filter、Golden Model、系統驗證 |
| `feat/c` | C | Window Generator、Control、Top、Synthesis、GLS |

- `main` 是整合分支，**永遠保持可編譯**，只接受 PR 合併。
- 三條 branch 可長期存在、重複開 PR；每次合併後把 `main` 拉回自己的 branch：
  `git switch feat/a && git rebase main`。
- 只推自己的 branch，不要推到 `feat/b`、`feat/c`。
- 同一位組員的修改都放在自己那條 branch，commit 可以拆細，不需要為每個檔案開 branch。

### 可以改名或改權限嗎？

- **Repo 權限 / collaborator 角色**：只有 owner（Admin）能改。Write 組員不能
  自行提升權限，也不能改別人的角色；需要調整就請 owner 處理。
- **Branch 名稱**：有 Write 就能改自己的 branch，例如
  `git branch -m feat/a-new`，再 push 新名稱並刪舊的。但已開的 PR 會指向舊
  branch，改名後要重開 PR；`main` 改名則需要 Admin。
- **Repo 名稱**：只有 owner 能在 Settings → General 改。改名後 remote URL 會變，
  大家要 `git remote set-url origin <新網址>`。
- **README 分工表的名字**：直接開 PR 改文件即可，不用特殊權限。

如果不小心在 `main` 上 commit 了，先搬到自己的 branch 再復原：

```bash
git switch -c rescue/my-work      # 先把誤 commit 的內容存到暫存 branch
git switch feat/a
git cherry-pick rescue/my-work    # 把剛剛的 commit 揀回 feat/a
git switch main
git branch -f main origin/main    # 本機 main 復原
```

`feat/a` 還沒建立時，直接 `git switch -c feat/a` 就好。

## 4. 每天開工前：先同步

```bash
git switch main
git pull --rebase origin main

# 切到自己的 branch（A 用 feat/a、B 用 feat/b、C 用 feat/c）
git switch feat/a

# 把 main 的最新內容疊上來
git rebase main
```

第一次建立 branch（只有第一次要做）：

```bash
git switch main
git pull --rebase origin main
git switch -c feat/a
git push -u origin feat/a
```

## 5. 開發、commit、push

```bash
git status                 # 確認改了什麼
git add RTL/rgb_to_gray.v Unit_Test/tb_rgb_to_gray.v
git commit -m "feat(rgb2gray): implement 77/150/29 pipeline"
git push
```

只 add 自己負責的檔案，不要用 `git add -A` 把別人的半成品或模擬產物一起 commit。

Commit message 建議格式：

```text
feat(rgb2gray): add 2-stage gray conversion
fix(window): reset column counter on flush
test(sobel): add +/-128 threshold corner cases
docs(readme): update branch naming
```

## 6. 開 PR 合併回 main

1. push 後到 GitHub 開 **Pull Request：`feat/a` → `main`**。
2. 標題寫清楚改了哪個模組，描述寫「測過什麼、結果如何、latency 多少」。
3. 至少請一位組員 review；有衝突先在自己的 branch 解掉。
4. 合併後**不用刪 branch**，回到步驟 4 把 `main` 拉回來，下一批修改再開新 PR。

如果 main 有開 branch protection，直接 push main 會被拒絕；
就算沒開，也請一律走 PR，避免互相蓋掉進度。

## 7. 遇到衝突

```bash
git fetch origin
git rebase origin/main
# 打開衝突檔案，保留正確內容並刪掉 <<<<<<< ======= >>>>>>>
git add <解完的檔案>
git rebase --continue
git push --force-with-lease
```

- `--force-with-lease` **只能用在自己的 feature branch**；每條 branch 只有一個人用，
  rebase 後 force push 不會影響別人。改名前先確認 branch 沒有其他人的 commit。
- 絕對不要 `git push --force` 到 `main`。
- 不要對別人正在用的 branch 做 rebase / force push。
- 卡住時先 `git rebase --abort` 回到安全狀態，再找組員一起看。

## 8. 檔案歸屬與同步禮儀

- 動別人的模組前先在群組說，理想上由 owner 自己改。
- 修改共用介面（port、位寬、valid 協定）要同步更新
  `docs/Edge_Detection_Design_Spec.md`，並通知 A/B/C 三方。
- 每人把自己模組的實際 latency、valid 波形、驗證結果補到 `docs/`。
- AI 協作紀錄放 `AI_Log/`，建議命名 `AI_Log/<member>_<topic>.md`。

## 9. 不要 commit 的東西

`.gitignore` 已排除模擬與合成產物，請不要強制加入：

- `*.vcd`、`*.fsdb`、`*.wlf`、`simv`、`csrc/`
- `SYN/report/`、`SYN/output/` 的報告與 netlist
- `__pycache__/`、`.venv/`
- 大檔案（單檔接近 100 MB 會被 GitHub 拒絕）。`pattern/` 的官方圖檔若太大，
  先確認課程方式，必要時改用 Git LFS 或放雲端並在 README 記連結。

## 10. 常用指令速查

```bash
git status                     # 現在改了什麼
git branch -a                  # 本機/遠端 branch
git log --oneline --graph -10  # 最近歷史
git pull --rebase origin main  # 拉 main 並疊在自己的 commit 下
git rebase main                # 在 feature branch 上跟上 main
git restore <file>             # 丟掉某個未 commit 的修改
git stash / git stash pop      # 暫時收起修改
```

---

## 官方檔案注意事項

- 官方 Top module 的 port 名稱、順序與 testbench 以助教原始模板為準；
  本 repo 的 `edge_detection_engine.v` 只是整合骨架。
- 官方 TCL / testbench 的 RTL 讀取路徑與相對路徑由 C（整合者）統一確認。
- `pattern/` 保留官方測試資料與相對路徑，不要在裡面重新命名檔案。
- Control Logic 與 Mode MUX 由 C 負責，不強制獨立成檔案。
