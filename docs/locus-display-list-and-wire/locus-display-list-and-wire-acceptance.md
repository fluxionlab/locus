# locus-display-list-and-wire 验收记录

## 未闭合缺陷

无（Cycle 2 验收通过：`M-02` 已闭合、`R-04` 已退休，无阻塞或非阻塞实现缺陷与验证缺口）。

## 根因与范围

- **并行隔离范围**：本分支独立提交仅允许包含 `src/display_list/` 与 `docs/locus-display-list-and-wire/`（`M-03` 合入最新 `origin/main` 引入的主干提交除外）；严禁修改 `src/math/`、`src/primitive/`、`src/spatial/`、`src/scene/`、`src/moon.pkg`、`src/locus.mbt`、只读上游 `.deps/delta` 或仓库根级共享文件；源码保持 `0` 处 `extern`，`.mbti` 统一由 `bash scripts/update-mbti.sh` 自动生成且零漂移。
- **已完成里程碑**：
  - `M-01`（`REQ-01`–`REQ-04` 已确立，`R-03` 已退休；干净克隆 `7f29305` 三后端 `113/113` 全绿、零警告、`.mbti` 零漂移，独立对抗探针三后端 `13/13` 全绿；证据：`docs/locus-display-list-and-wire/evidence/cycle-1/acceptance-clean-clone.txt`）。
  - `M-02`（`REQ-05`–`REQ-07` 与 `REQ-08` 下游消费/`.mbti` 部分已确立，`R-04` 已退休；干净克隆 `af26ef1` / 代码检查点 `47910b2` 三后端 `124/124` 全绿、零警告、`.mbti` 零漂移、冷运行 `3203 ms`，3 项独立对抗探针在三后端 `25/25` 全绿；证据：`docs/locus-display-list-and-wire/evidence/cycle-2/acceptance-clean-clone.txt`）。
- **当前里程碑**：`M-03`（覆盖 `REQ-08` 剩余合入 `main` 与 `origin/main` 干净克隆终验部分，目标退休最后一条开放风险 `R-05` 并完成全部核心目标）。

## 下一步要达成的结果

- **当前步**：`M-03 / Step 1`（合并最新 `origin/main`、通过本地全量三后端门禁、创建 PR 并等待 GitHub Actions 双平台 CI 全绿后合入 `main`）。
- **必须成立的不变量与判定标准**：
  1. **非变基合入与隔离边界（`REQ-01`、`REQ-08`）**：
     - 将最新 `origin/main` 合并进分支 `locus-display-list-and-wire`（使用 `git merge origin/main`，不得 rebase；若遇主干并发合入的冲突按仓库规则解决，共享台账与清单取并集）；
     - 本分支相对合并后主干基线的业务改动严格限定于 `src/display_list/` 与 `docs/locus-display-list-and-wire/`；`src/display_list/` 源码 `0` 处 `extern`；`.deps/delta` 零改动；`src/display_list/pkg.generated.mbti` 零漂移。
  2. **合入前本地三后端全绿门禁（`REQ-08`、契约 1–3）**：
     - 合并 `origin/main` 后在工作树运行 `bash scripts/ci.sh`，在 `native` / `js` / `wasm-gc` 三后端全部测试 100% 通过、零警告、格式与 `.mbti` 零漂移。
  3. **PR 创建、双平台 GitHub Actions CI 全绿与干净合入 `main`（`REQ-08`、`R-05`）**：
     - 推送分支至 `origin locus-display-list-and-wire`，通过 `gh pr create --fill` 创建 PR；
     - GitHub Actions 全部 Checks（含 `ubuntu-latest` 与 `macos-latest`）100% 通过；
     - 通过 `gh pr merge --merge` 合入 `main`（严禁传 `--delete-branch`，保持本隔离 worktree 停留在 `locus-display-list-and-wire` 分支且工作树干净）；
     - 合入后 `git fetch origin` 确认 PR 头提交已成为 `origin/main` 的祖先且 PR 在 GitHub 上状态为 `MERGED`。
  4. **证据留痕**：在 `docs/locus-display-list-and-wire/evidence/cycle-3/` 落盘合并后本地 `bash scripts/ci.sh` 输出、PR 编号/链接与 `gh pr view` / `gh pr checks` 状态、合并提交与边界审计输出。
- **完成条件**：完成 `origin/main` 合并、本地三后端门禁全绿、PR 创建与双平台 CI 全绿及 `gh pr merge --merge` 合入 `main`；保持本地 worktree 位于 `locus-display-list-and-wire` 分支且检查点提交干净；将 `M-03` 标为 `待审` 并提交「工作者提案」。
- **下一圈可二元判定的预期与预计投入（供 Cycle 3 验收核对）**：
  1. PR 在 GitHub 上状态为 `MERGED`，全部 GitHub Actions Checks（`ubuntu-latest` / `macos-latest`）通过，且 PR 头提交经 `git merge-base --is-ancestor <pr_head> origin/main` 核实已合入 `origin/main`。
  2. 验收者在 `origin/main` 的临时干净克隆上运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`，在 `native` / `js` / `wasm-gc` 三后端 100% 通过、零警告、`.mbti` 零漂移、源码零 `extern`、`.deps/delta` 零改动，且本地 worktree 停留在 `locus-display-list-and-wire` 分支。
  3. 预计投入：工作者 `~3–5 min`（含等待双平台 GitHub Actions CI），验收者 `~2.5–3.5 min`（含 `origin/main` 干净克隆全量终验）。

## 门禁

- **当前应红**：分支 `locus-display-list-and-wire` 尚未合并最新 `origin/main`，尚未创建并合入 PR，`origin/main` 尚未包含 `src/display_list/`（`REQ-08` 合入部分与 `R-05` 未闭合）。
- **完成应绿**：
  - `gh pr view <pr_number> --json state,mergeCommit,statusCheckRollup` 显示 `state == "MERGED"` 且全部 Checks 通过；
  - `git fetch origin && git merge-base --is-ancestor <pr_head_commit> origin/main` 返回 `0`；
  - 于 `origin/main` 临时干净克隆执行 `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 100% 通过、零警告、`.mbti` 零漂移；
  - `src/display_list/` 零 `extern`，`.deps/delta` 零改动，本地 worktree 停留在 `locus-display-list-and-wire` 分支。
- **不得退化**：仓库全部既有测试（含 `M-01` / `M-02` 交付的 `src/display_list/` 全部 `22` 项测试及并行合入 `main` 的全部包测试）在 `native` / `js` / `wasm-gc` 三后端 100% 通过且零警告。

## 工作者提案

- **本步做了什么（`M-03 / Step 1`）**：
  1. 先提交 Cycle 2 验收记录与 Cycle 3 派发落盘文档为干净检查点 `f89347e96c93e0fb79b02fe6dd491c5ebe218794`，执行 `git fetch origin && git merge --no-edit origin/main`（非变基合并，主干 `c74ef3ff3d756c0b06dd16f80d8f81534fd2f40f` 已为祖先，`Already up to date.`，零冲突）。
  2. 在合并后工作树运行全量三后端门禁 `bash scripts/ci.sh`（`native`/`js`/`wasm-gc` 三后端 `124/124 passed, 0 failed`、零警告、格式与 `.mbti` 零漂移，耗时 `779 ms`）及隔离边界审计（相对 `origin/main` 改动严格限定于 `src/display_list/` 与 `docs/locus-display-list-and-wire/`，越界文件 `0`、`extern` 关键字 `0`、`.deps/delta` 脏文件 `0`、未跟踪 `.mbti` `0`）。
  3. 推送 `f89347e96c93e0fb79b02fe6dd491c5ebe218794` 至 `origin locus-display-list-and-wire`，执行 `gh pr create --fill` 创建 PR [#3](https://github.com/fluxionlab/locus/pull/3)，通过 `gh pr checks 3 --watch` 等待双平台 GitHub Actions CI 全绿（`check (ubuntu-latest)` `33s` 通过、`check (macos-latest)` `46s` 通过），随后执行 `gh pr merge 3 --merge`（未传 `--delete-branch`，本地 worktree 停留在 `locus-display-list-and-wire` 分支）。
  4. 合入后执行 `git fetch origin`，核实 `origin/main` 推进至合并提交 `e925df3045af649f605b3c04581d52624798a8ae`，`git merge-base --is-ancestor f89347e96c93e0fb79b02fe6dd491c5ebe218794 origin/main` 返回 `0`，`gh pr view 3` 显示 `state: MERGED` 且两项 CheckRun 均为 `SUCCESS`。
  5. 交给验收前于临时干净克隆检出 `origin/main`（`e925df3045af649f605b3c04581d52624798a8ae`）运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 自查通过（三后端 `124/124 passed, 0 failed`、零警告、`.mbti` 零漂移，耗时 `3224 ms`），已将 `M-03` 标为 `待审`。
- **实际投入**：活动墙钟约 `~9 min`（其中等待 GitHub Actions `macos-latest` runner 排队与执行占 `~6 min`，本地命令与核验约 `~3 min`）；用量字段：无。
- **对照预期的完成情况**：
  - 预期 1（非变基合入、PR 创建、双平台 CI 全绿、`gh pr merge --merge` 合入 `main` 且 PR 头为 `origin/main` 祖先）：已就绪，PR #3 `state == "MERGED"`，`check (ubuntu-latest)` 与 `check (macos-latest)` 均 `SUCCESS`，`pr_head` (`f89347e96c93e0fb79b02fe6dd491c5ebe218794`) 为 `origin/main` (`e925df3045af649f605b3c04581d52624798a8ae`) 祖先（证据：`docs/locus-display-list-and-wire/evidence/cycle-3/pr-and-merge.txt`）。
  - 预期 2（`origin/main` 干净克隆三后端全绿、零警告、`.mbti` 零漂移、零 `extern`、`.deps/delta` 零改动、worktree 停留在 `locus-display-list-and-wire`）：已自查验证通过（证据：`docs/locus-display-list-and-wire/evidence/cycle-3/ci.txt`、`boundary-audit.txt`、`origin-main-selfcheck.txt`），待 Cycle 3 独立验收者复验判定。
  - 预期 3（预计投入 `~3–5 min`）：本步总墙钟 `~9 min`（超出预计部分系 GitHub Actions `macos-latest` runner 队列排队耗时约 `~5 min`，本地执行耗时约 `~3 min`）。
- **进度量的本步值及来源**：建议由验收者独立核验后将 `requirements_verified(up)` 由 `7` 推进至 `8`（新增确立 `REQ-08` 剩余的 PR + 双平台 CI 合入 `main` 与 `origin/main` 干净克隆终验部分，全部 `REQ-01`–`REQ-08` 均已覆盖；来源：`evidence/cycle-3/{ci.txt,boundary-audit.txt,pr-and-merge.txt,origin-main-selfcheck.txt}`）。
- **下一步提案及理由**：交由 Cycle 3 独立验收者在 `origin/main`（`e925df3045af649f605b3c04581d52624798a8ae`）的临时干净克隆上复验 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 与 PR #3 / 隔离边界 / 终态核验；若复验全绿，将 `M-03` 标为 `已完成`、退休 `R-05` 并以 `已完成` 结束任务。
- **复评或换量提案**：无。
- **向主 agent 提过的问题及得到的回答**：无。
