<!--
標題格式：<type>(<scope>): <一句話>
  type  : feat | fix | test | docs | refactor | syn
  scope : rgb2gray | sobel | window | mean | median | golden | top | syn | docs
例：feat(window): add V7.6 phase-interleaved line buffer

填完再按 Create pull request。CI 會跑 scripts/check_conventions.sh 與 unit TB。
-->

## 改了什麼

<!-- 一到三句。看不懂的 PR 會被退回。 -->

## 為什麼

<!-- 對應的規格章節、issue 或量測瓶頸。 -->

## 測過什麼

| 項目 | 指令／環境 | 結果 | 日期 |
|---|---|---|---|
| RTL sim | | | |
| DC（area / slack） | | | |
| GLS（SDF） | | | |

<!-- 沒有跑的項目寫「未測」，不要留白或寫「應該可以」。 -->

## 影響

- latency（cycles）：<!-- 例如 0 → 2，或「不變」 -->
- valid 對齊：<!-- 有沒有改 o_valid 的時序 -->
- area / 週期：<!-- DC 數字，沒有就寫未測 -->
- 是否改到共用檔（`RTL/edge_detection_engine.v`、`README.md`、`docs/`、`.gitignore`）：是／否

## 送出前確認

- [ ] 我的 branch 已 `git rebase main`（或 merge `main`），沒有落後
- [ ] 只改自己負責的檔案；動到共用檔已在群組報備
- [ ] 跑過 `./scripts/run_unit_tests.sh`，全 PASS
- [ ] 跑過 `./scripts/check_conventions.sh`，0 error
- [ ] 沒有 commit 模擬／合成產物（`*.vcd`、`SYN/report/`、`SYN/output/`…）
- [ ] commit message 符合 `type(scope): ...`，一個 commit 一件事
- [ ] 檔名／module 名稱符合 `docs/RTL_Naming_Convention.md`
- [ ] 若改 port、位寬或 valid 協定，已更新 `docs/Edge_Detection_Design_Spec.md` 並通知 A/B/C

<!-- 若是 AI/agent 產生的 PR，請註明工具與模型，方便回溯。 -->
