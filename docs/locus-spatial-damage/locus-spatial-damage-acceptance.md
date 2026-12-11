# locus-spatial-damage 验收记录

## 未闭合缺陷

无（Cycle 2 独立验收已通过 `M-02`，`REQ-04`、`REQ-05` 及 `REQ-06` 下游消费与 `.mbti` 零漂移均已核验通过，无阻塞实现缺陷与验证缺口）。

## 根因与范围

无（本里程碑无缺陷卡片）。

## 下一步要达成的结果

- **目标里程碑与步**：`M-03 / Step 1`（合并最新 `origin/main`、通过 PR + GitHub Actions 双平台 CI 全绿合入 `main`，完成 `REQ-06` 合入部分并退休最终风险 `R-04`）。
- **要成立的不变量与判定标准**：
  1. **分支隔离与无 rebase 合并最新 `origin/main`（`REQ-01`、`REQ-06`、`L-02`）**：
     - 在隔离 worktree 分支 `locus-spatial-damage` 上执行 `git fetch origin && git merge origin/main`（严禁 rebase）；若 `origin/main` 已合入并行分支（如 `Q-02` `src/primitive/`），不得出现代码冲突或误删主干变更。
     - 按 `L-02` 以三点差异 `git diff origin/main...HEAD --name-only`（在合并前及 PR 视角下）核验本分支引入的改动严格限定于 `src/spatial/` 与 `docs/locus-spatial-damage/`；`src/spatial/moon.pkg` 仍仅依赖 `fluxionlab/locus/math`，零 `extern`，`.deps/delta` 零改动。
  2. **合入前本地三后端全绿**：
     - 在合并最新 `origin/main` 后的分支上运行 `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && bash scripts/ci.sh`，在 `native` / `js` / `wasm-gc` 三后端 100% 通过且零警告、`.mbti` 零漂移。
  3. **PR 创建、GitHub Actions 双平台 CI 全绿与合入 `main`（`REQ-06`）**：
     - 推送最新提交至 `origin locus-spatial-damage`（`git push -u origin locus-spatial-damage`）。
     - 通过 `gh pr create --fill` 创建针对 `main` 的 PR，执行 `gh pr checks --watch` 等待全部 GitHub Actions CI Checks（`ubuntu-latest` 与 `macos-latest`）全绿。
     - 通过 `gh pr merge --merge` 合入 `main`（严禁传 `--delete-branch`，避免 worktree 内切回 `main` 报错），并确认 PR 状态为 `MERGED`、提交已成为 `origin/main` 祖先。
  4. **证据落盘与状态交接**：
     - 将合入前后门禁输出、PR URL/编号、`gh pr view`（含 `state: MERGED` 与 `mergeCommit`）、`gh pr checks` 全绿记录及 `git fetch origin && git merge-base --is-ancestor` 核查输出写入 `docs/locus-spatial-damage/evidence/cycle-3/`。
     - 确认本地 worktree 仍处于 `locus-spatial-damage` 分支且工作树提交干净（含记录提交并推送 `origin locus-spatial-damage`）；全部条件满足时将 `M-03` 标为 `待审` 并填写末尾「工作者提案」与 `retro.md`（验收者随后将在 `origin/main` 干净克隆上运行 `bash scripts/ci.sh` 终验）。
- **下一圈可二元判定的预期（Cycle 3）**：
  1. **推进预期**：`M-03 / Step 1` 完成 `git merge origin/main`、推送 `origin locus-spatial-damage`、创建并等待 PR CI 全绿后以 `gh pr merge --merge` 合入 `main`，在 `evidence/cycle-3/` 落盘 PR 与 CI 证据并将 `M-03` 标为 `待审`。
  2. **门禁预期**：GitHub PR 状态为 `MERGED` 且全部 CI Checks 全绿；`git fetch origin` 后合并的分支代码提交为 `origin/main` 祖先；验收者于 `origin/main` 的临时干净克隆运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 100% 通过且零警告、`.mbti` 零漂移、`.deps/delta` 零改动，本地 worktree 未切回 `main`。
- **预计投入**：工作者 `~3–5 min`（含等待双平台 GitHub Actions CI），验收者 `~2–3 min`。

## 门禁

- **当前应红（尚未完成）**：`locus-spatial-damage` 分支尚未创建 PR 并合入 `origin/main`（`REQ-06` 合入与 `origin/main` 干净克隆终验、`R-04` 合并零冲突退休）。
- **完成应绿**：
  - GitHub PR 状态为 `MERGED`，全部 GitHub Actions CI Checks 通过；
  - `git fetch origin && git merge-base --is-ancestor <pr_head_commit> origin/main` 返回退出码 `0`；
  - 于 `origin/main` 的临时干净克隆上运行 `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 100% 零警告通过；
  - 本分支改动范围（三点差异 `git diff <merge_base_with_main>...<pr_head> --name-only`）仅限 `src/spatial/` 与 `docs/locus-spatial-damage/`，`.deps/delta` 零改动。
- **不得退化**：已完成里程碑 `M-01`（`SpatialIndex` `11/11` 测试）、`M-02`（`DamageTracker` + 下游消费 `10/10` 测试）与 `origin/main` 既有全部子包（含 `src/math/` `29/29` 及任何新合入主干的并行子包）在三后端保持 100% 通过。

## 工作者提案

- **本步做了什么（`M-03 / Step 1`）**：
  - 在隔离 worktree 分支 `locus-spatial-damage` 上执行 `git fetch origin && git merge origin/main`（无 rebase，`origin/main` 合并前位于 `9cada3fc9baf846fc004717b7ef29ae96b9f7e76`，已为当前分支祖先，零冲突）；通过三点差异 `git diff 9cada3f...4f9760c --name-only` 核验本分支全部改动严格限定于 `src/spatial/` 与 `docs/locus-spatial-damage/`，`src/spatial/moon.pkg` 仅依赖 `fluxionlab/locus/math`，零 `extern`，`.deps/delta` 零改动。
  - 在本地执行 `bash scripts/ci.sh`，`native` / `js` / `wasm-gc` 三后端 `50/50` 全绿零警告、`.mbti` 零漂移（证据见 `docs/locus-spatial-damage/evidence/cycle-3/pre-merge-ci-and-boundary.txt`）。
  - 执行 `git push -u origin locus-spatial-damage` 并通过 `gh pr create --fill` 创建 PR [#1](https://github.com/fluxionlab/locus/pull/1)（`locus-spatial-damage` -> `main`，PR head `4f9760cef04c04c419809b9a61a02f37149da414`）。
  - 执行 `gh pr checks 1 --watch` 等待 GitHub Actions 双平台 CI Checks 全部变绿：`CI/check (ubuntu-latest)` `22s` 通过、`CI/check (macos-latest)` `36s` 通过（`0 cancelled, 0 failing, 2 successful`）。
  - 执行 `gh pr merge 1 --merge`（未传 `--delete-branch`，本地 worktree 保持在 `locus-spatial-damage` 分支），确认 PR #1 状态为 `MERGED`（`mergeCommit: 6af5c9231a77125ca2be969553afc6fe65faf0b2`，`mergedAt: 2026-12-11T15:23:40Z`），且 `git fetch origin && git merge-base --is-ancestor 4f9760cef04c04c419809b9a61a02f37149da414 origin/main` 返回退出码 `0`（证据见 `docs/locus-spatial-damage/evidence/cycle-3/pr-and-merge-evidence.txt`）。
  - **交给验收前自查**：从 `git@github.com:fluxionlab/locus.git` 的 `main` 分支（`6af5c9231a77125ca2be969553afc6fe65faf0b2`）建立独立临时干净克隆，运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`，在 `native` / `js` / `wasm-gc` 三后端全部 `50/50` 通过零警告，`.deps/delta` 状态零改动（证据见 `docs/locus-spatial-damage/evidence/cycle-3/self-check-origin-main-ci.txt`）。
  - 将 `M-03` 标为 `待审`，全部 Cycle 3 证据、提案与 `retro.md` 记录提交并推送至 `origin locus-spatial-damage`。
- **实际投入**：活动墙钟 `~4 min`（含等待双平台 GitHub Actions CI `41s` 与合并/自查；预计 `3–5 min`）；用量：无。
- **对照预期的完成情况**：
  1. 推进预期：`M-03 / Step 1` 已完成 `git merge origin/main`、推送 `origin locus-spatial-damage`、创建 PR #1、等待双平台 CI Checks 全绿并以 `gh pr merge --merge` 合入 `main`，已将 PR/CI/合入与自查证据落盘至 `docs/locus-spatial-damage/evidence/cycle-3/` 并将 `M-03` 标为 `待审`。
  2. 门禁预期：GitHub PR #1 状态为 `MERGED`、双平台 CI Checks（`ubuntu-latest` / `macos-latest`）全绿、`4f9760cef04c04c419809b9a61a02f37149da414` 为 `origin/main`（`6af5c9231a77125ca2be969553afc6fe65faf0b2`）祖先、独立 `origin/main` 干净克隆自查 `bash scripts/ci.sh` 三后端 `50/50` 零警告全绿、`.mbti` 零漂移、`.deps/delta` 零改动、本地 worktree 保持在 `locus-spatial-damage` 且工作树干净（待验收者于 `origin/main` 干净克隆独立终验）。
- **进度量的本步值及来源**：待验收者独立终验通过后推进 `requirements_verified(up)` 至 `6`（覆盖 `REQ-06` 合入 `main` 与 `origin/main` 干净克隆终验，并退休最终风险 `R-04`；来源：`docs/locus-spatial-damage/evidence/cycle-3/pr-and-merge-evidence.txt`、`docs/locus-spatial-damage/evidence/cycle-3/self-check-origin-main-ci.txt`）。
- **下一步提案及理由**：由独立验收者在 `origin/main`（`6af5c9231a77125ca2be969553afc6fe65faf0b2`）的干净克隆上执行终验（核实 PR #1 `MERGED`、CI Checks 全绿、分支提交为 `origin/main` 祖先、三后端 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 100% 通过零警告、隔离边界与 `.deps/delta` 零改动）；若全部通过，将 `M-03` 标为 `已完成`、退休 `R-04`、推进 `requirements_verified` 至 `6` 并以 `已完成` 终结任务。理由：全部 3 个核心目标、6 项编号要求与 4 项风险的交付与合入动作均已完成。
- **复评或换量提案**：无（设计决定、估算与进度量均与实测吻合）。
- **向主 agent 提过的问题及得到的回答**：无（合入流程与验收口径明确无歧义）。
