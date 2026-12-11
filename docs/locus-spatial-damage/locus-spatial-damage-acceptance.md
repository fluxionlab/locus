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

（待 Cycle 3 工作者执行 `M-03 / Step 1` 后填写。）
