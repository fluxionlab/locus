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

（待 `M-03 / Step 1` 工作者填写）
