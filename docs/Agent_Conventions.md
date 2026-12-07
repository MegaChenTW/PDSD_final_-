# Agent 協作規範 — 怎麼約束別人的 agent

> 適用對象：OpenCode、Codex、Claude Code、Cursor 或任何人類組員送出的 PR。
> 這份文件記錄 2026-12-07 PR #6／#7 的事故，以及目前用來擋住同類問題的機制。
> 硬規則本體在 root [`AGENTS.md`](../AGENTS.md)，本文件只解釋「為什麼」與「怎麼做」。

## 1. 事故紀錄：PR #7（`feat/c`）

背景：C 用 Codex 產生 PR #6，因為 conflicts 被關掉，同內容重開成 #7。
最後由 A 解衝突：`b0a2c18`（merge `main` 進 `feat/c`）→ `656f0b0`（squash 合併）。

| # | 現象 | 影響 | 應該怎麼做 |
|---|---|---|---|
| 1 | 分支 base 停在 `448271a`，`main` 已前進 4 個 commit（`4fd1af6` … `1e0129d`） | PR 變 `dirty`，不能合，只能關掉重開 | 開 PR 前 `git rebase main`，衝突自己解 |
| 2 | `RTL/edge_detection_engine.v` 從 skeleton 版本重寫，覆蓋 `main` 已完成整合的版本（`4fd1af6`），並刪掉 `4d9d951` 加的 `` `include "../RTL/*.v" `` 與 module 檔頭 | 照原樣合併，官方單檔 `ncverilog tb.v` flow 會找不到子模組 | 動共用檔前先讀 `main` 現況；include 區塊不可移除 |
| 3 | PR 標題 `Feat/c`、body `final version` | 看不出改了什麼、測了什麼、量測數據是什麼 | 標題 `type(scope): ...`，body 用 PR 模板 |
| 4 | commit 訊息沒有統一的 `type(scope)` | `git log` 無法辨識改了哪個模組 | 見 `docs/Git_Workflow.md` 的 commit 格式 |
| 5 | 標題寫「integrate V7.5 window generators」，但 `RTL/window_generator.v` 仍是 V4.5，只有 `SYN/run_official_v7_5.sh` 會用 v7.5 | 描述與內容不一致，reviewer 會誤判現在的預設版本 | 換版要動 `RTL/window_generator.v` 並在 PR 寫明選版理由 |
| 6 | 解衝突的成本落在別人身上 | 一次 merge 花掉 A 的時間，還要重跑驗證 | 自己 rebase，自己解 |

不是單一事件：PR #2 的 body 是「我是奶龍」、#3 是「我是大變」、#4 把整份
HTML 貼進 body、#6 被關掉重開。共同點是「PR 只求存在，不求可審」。

## 2. 根因

1. **規則放在 agent 看不到的地方。** 團隊規範原本只寫在 `AGENTS.md`，而
   `.gitignore` 第 35 行是 `/AGENTS.md`——Codex 在別的機器、別的 clone 上，
   根本讀不到這份檔案。它遵守的是自己的預設 prompt，不是我們的規範。
2. **規則是散文，不是斷言。** 「請保留 include 區塊」「請遵守檔名規範」寫在
   README 裡，沒有任何東西會變紅。agent 不會因為文字而改變行為，只會因為
   指令失敗而改變行為。
3. **沒有關卡。** `main` 沒有 branch protection，PR 標題亂寫也能按 Merge，
   所以 agent 的最佳策略是「先送再說」。
4. **權限給太大。** Write 權限讓 agent 可以直接 push 任何 branch，包含把它
   覆蓋成自己的版本。

## 3. 約束手段（由外到內）

| 層級 | 手段 | 現在的狀態 |
|---|---|---|
| 1 | 規則檔進版控：root `AGENTS.md` | 已做（本 PR 把 `/AGENTS.md` 從 `.gitignore` 移除） |
| 2 | 可執行檢查：`scripts/check_conventions.sh` + CI | 已做（`.github/workflows/ci.yml`） |
| 3 | PR 模板逼出資訊：改了什麼／測過什麼／數字 | 已做（`.github/pull_request_template.md`） |
| 4 | 共用檔要 owner 審查：`.github/CODEOWNERS` | 已做，但**需要 branch protection 才強制** |
| 5 | 關卡：`main` 要求 PR + 1 approval + CI 綠燈 + 禁止 force push | **未開啟**，步驟見 §5 |
| 6 | 權限最小化：外部 agent 走 fork，只有 Read | 未設定，看對方是否需要 push |
| 7 | 驗收條件寫成可執行斷言（PASS 字串、16384 個 `o_valid`） | 寫在 PR 模板與 `docs/Full_System_Validation_2026-12-07.md`，CI 只涵蓋 unit TB |

關鍵順序：**先讓規則可被讀到，再讓違反規則會失敗，最後才談 review。**
沒有第 1、2 層，第 5 層只是把衝突延後到 merge 按鈕。

## 4. 給 agent 的硬規則（可直接貼進任何 prompt）

```text
這個 repo 的規範在 AGENTS.md，先讀完再動手，衝突時以它為準。
1. 不准直接改 main，一律開 PR；開 PR 前先 git rebase main。
2. 只改自己負責的檔案；RTL/edge_detection_engine.v、README.md、docs/、
   .gitignore、.github/、scripts/ 是共用檔，動之前先在 PR 說明。
3. RTL/edge_detection_engine.v 的 `include "../RTL/*.v" 區塊不可刪除。
4. 不要 commit *.vcd / *.fsdb / SYN/report/ / SYN/output/ / __pycache__。
5. commit message 用 type(scope): 描述，PR 標題同樣格式。
6. 送出前跑 ./scripts/run_unit_tests.sh 與 ./scripts/check_conventions.sh。
7. 沒跑過的驗證寫「未測」，不要寫「應該可以」或編造數據。
8. 不確定選版（V4.5 / V7.5 / V7.6）時停下來問人，不要自己挑。
```

## 5. 開啟 main 的保護（owner 才能做）

目前 `main` 沒有保護（`protected: false`），所以 CI 紅燈也能合。要讓上面
第 4、5 層真的有效，用一次設定即可（新版 GitHub 是 Rulesets，舊版是
Branch protection rule）：

```sh
# 舊版 branch protection（REST）
gh api -X PUT repos/MegaChenTW/PDSD_final_-/branches/main/protection \
  -f 'required_status_checks[strict]=true' \
  -f 'required_status_checks[contexts][]=Convention gate' \
  -f 'required_status_checks[contexts][]=Unit testbenches (iverilog)' \
  -f 'enforce_admins=false' \
  -f 'required_pull_request_reviews[required_approving_review_count]=1' \
  -f 'required_pull_request_reviews[require_code_owner_reviews]=true' \
  -f 'restrictions=' \
  -f 'required_linear_history=false' \
  -f 'allow_force_pushes=false' \
  -f 'allow_deletions=false'
```

或到 **Settings → Rules → New ruleset**，對 `main` 勾：
Require a pull request（1 approval，開 Require review from Code Owners）、
Require status checks（CI 的兩個 job）、Block force pushes。

副作用要先想清楚：1 個 approval 代表半夜沒人 review 就合不了；`docs/` 也在
CODEOWNERS 裡，改文件也要人看。如果覺得太嚴，先只開「Require status checks」
與「Block force pushes」，review 維持自律。

## 6. 檢查機制怎麼跑

```sh
./scripts/check_conventions.sh              # 對 origin/main 比對，只查改到的檔案
./scripts/check_conventions.sh --all        # 全部 tracked 檔案（會出現歷史債 warning）
./scripts/check_conventions.sh --base origin/feat/b
./scripts/run_unit_tests.sh                 # 五個 unit TB，全部 PASS 才回 0
```

`check_conventions.sh` 的 error（會擋）：

- 檔案內殘留 `<<<<<<<` / `=======` / `>>>>>>>`
- `*.vcd`、`*.fsdb`、`*.sdf`、`*.log`、`SYN/report/`、`SYN/output/`、
  `Simulation/` 內的產物被 commit
- 單檔超過 20 MB
- `RTL/<name>.v` 的 module 名稱與檔名不符（版本檔允許 `<module>_v<N>.v`）
- 改了 top 卻刪掉某個被實例化模組的 `` `include ``

warning（不擋，但 PR 會顯示）：RTL 檔頭缺 `Version:`、`Approach:`、`Selected:`。
目前 `mean_filter.v`、`median_filter.v`、`window_generator*.v` 都還有這個債。

## 7. 已知限制

- CI 只驗 RTL 功能與檔案規範，**不取代** server 上的 DC area/timing 與 SDF GLS。
- 只檢查「這條 branch 改到的檔案」，所以舊檔案的歷史債不會一次爆，但也不會被修。
- 抓不到「描述與內容不符」與「數字造假」。第 5 點（標題說 V7.5、實際 V4.5）
  就是例子：CI 永遠不會知道。這種只能靠 review，review 時請對照
  `SYN/report/area.log` 與 `timing.log` 的原始數字。
- CI 是 GitHub 的 `ubuntu-latest` + apt 版 iverilog，跟 server 的
  `ncverilog` 版本不同；GLS 與官方 `tb.v` 仍然在 server 跑。

## 8. 變更紀錄

| 日期 | 內容 |
|---|---|
| 2026-12-07 | 解掉 PR #7 衝突並合併（`b0a2c18` → `656f0b0`）；`AGENTS.md` 進版控；新增 `scripts/check_conventions.sh`、`scripts/run_unit_tests.sh`、CI、PR 模板、CODEOWNERS |
