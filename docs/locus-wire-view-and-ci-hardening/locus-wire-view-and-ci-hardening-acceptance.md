# 验收记录：locus-wire-view-and-ci-hardening

> 最近更新：`Cycle 2` 独立验收（结论：`接受`；`M-02` 已标为 `已完成`，`R-05` 已退休，`requirements_verified(up)` 由 `5` 推进至 `7`）。

## 未闭合缺陷

无（`Cycle 2` 在检查点提交 `291ee694e790d137e71bd1aa63c5b1c6e1ca5f69` 的干净克隆上完成全量冷运行 `bash scripts/ci.sh`、Ruby YAML AST 与 `headless` 模板逐字节比对、19 项独立对抗正负向脚本探针及范围/`.mbti`/`extern`/`.deps/delta` 审计，发现 `0` 项实现缺陷、`0` 项验证缺口）。

## 根因与范围

- **基线与已验收成果**：
  - `M-01` 检查点 `76f477cb007d7e1ebef8cf99e7ae022c2f5d5bea`（已于 `Cycle 1` 标为 `已完成`，退休 `R-02`–`R-04`，证据：`docs/locus-wire-view-and-ci-hardening/evidence/cycle-1/acceptance-clean-clone.txt`）。
  - `M-02` 检查点 `291ee694e790d137e71bd1aa63c5b1c6e1ca5f69`（已推送至 `origin locus-wire-view-and-ci-hardening`）：干净克隆冷运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 三后端 `native` / `js` / `wasm-gc` `188/188` 全绿零警告；`src/` `0` 处 `extern`；`.mbti` 相对基线 `86bb2d8474acc2eb1a07abc5231d6258119be721` 零删除/零破坏性变更；`.github/workflows/ci.yml` 通过 Ruby YAML AST 校验且与 `headless` 模板逐字节一致；`scripts/ci.sh` 7 项正负向探针（缺失/目录/悬空软链/1 字节漂移/不可读/缺失根 README 均非零退出并输出明确 stderr，逐字节一致普通副本全量 `ci.sh` 端到端通过）与 `scripts/ensure-deps.sh` 12 项对抗探针（绝对/相对/悬空/链式 `_build` 软链自愈且无嵌套残留、`_build` 候选跳过、`my_build_dir`/`foo_build` 合法软链与 CI 非软链真实目录保护、`DELTA_DIR` 覆盖与拒绝误覆、含空格路径）全部通过；M-02 改动严格限定于 `.github/workflows/ci.yml`、`scripts/ci.sh`、`scripts/ensure-deps.sh`；上游 `.deps/delta` 干净停留在 `7a803b7c2da4c4f4e5f927fd14d47aaf78712b8e`（证据：`docs/locus-wire-view-and-ci-hardening/evidence/cycle-2/acceptance-clean-clone.txt`）。
- **无未闭合阻塞或范围外缺陷**。

## 下一步要达成的结果

- **对应里程碑与步**：`M-03 / Step 1`（合入 `main` 与双平台 GitHub Actions 全绿终验；覆盖 `REQ-08`；退休风险 `R-06`）。
- **要成立的不变量与输入范围**：
  1. **分支同步与本地全量门禁（合并而非变基）**：
     - 将最新 `origin/main` 合并进 `locus-wire-view-and-ci-hardening`（`git fetch origin && git merge --no-edit origin/main`，严禁 rebase），并确认未将 `docs/locus-wire-view-and-ci-hardening/` 中未跟踪流程草稿误引入非预期改动，或若需纳入须满足全量范围边界（注意：代码改动面相对基线 `86bb2d8474acc2eb1a07abc5231d6258119be721` 必须严格限于 `src/display_list/`、`src/` 门面与测试、`README.mbt.md`、受影响 `.mbti`、`scripts/ci.sh`、`scripts/ensure-deps.sh`、`.github/workflows/ci.yml` 与 `docs/locus-wire-view-and-ci-hardening/`，严禁触碰 `docs/locus-v2/locus-v2.md` 或 `.deps/delta`）；
     - 合并后执行 `bash scripts/ci.sh` 确认 `native` / `js` / `wasm-gc` 三后端 `188/188` 零警告全绿、`.mbti` 零漂移、`.deps/delta` 零改动。
  2. **PR 创建、远端双平台 GitHub Actions 全绿与合入 `main`（`REQ-08`、`R-06`）**：
     - `git push -u origin locus-wire-view-and-ci-hardening`；
     - 创建指向 `main` 的 PR（`gh pr create --base main --head locus-wire-view-and-ci-hardening --fill`）；
     - 轮询确认远端 checks 已注册后执行 `gh pr checks locus-wire-view-and-ci-hardening --watch`，验证 `ubuntu-latest` 与 `macos-latest` 双平台 GitHub Actions Checks 均以锁定 `fluxionlab/delta` SHA `7a803b7c2da4c4f4e5f927fd14d47aaf78712b8e` 与 `MOONBIT_INSTALL_VERSION: '1.0.0-rc2+ca74ebe6d'` 100% 全绿（若远端 CI 暴露权限、版本或脚本问题，须按日志定位修复并重推验证至双平台全绿，未全绿绝不合入）；
     - 双平台 Checks 全绿后执行 `gh pr merge locus-wire-view-and-ci-hardening --merge`（严禁传 `--delete-branch`，保留本地 worktree 与分支供主 agent 终态收口）；
     - 核实 PR 状态为 `MERGED` 且 `origin/main` 已包含合并提交。
  3. **证据保存与交验**：
     - 将合并后 `bash scripts/ci.sh`、`gh pr view --json state,mergeCommit,statusCheckRollup,url`、`gh pr checks` 及 `git diff 86bb2d84..origin/main --name-only` 输出保存至 `docs/locus-wire-view-and-ci-hardening/evidence/cycle-3/`；
     - 将 `M-03` 标为 `待审`，在验收记录末尾写入「工作者提案」并追加 `retro.md`。
- **下一圈（Cycle 3）可二元判定的预期**：
  1. **推进与合入预期**：`M-03 / Step 1` 完成 PR 创建、远端双平台（`ubuntu-latest` + `macos-latest`）GitHub Actions 全绿并 `MERGED` 合入 `main`，经独立验收者在 `origin/main` 干净克隆上冷运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh` 全绿通过后，`M-03` 标为 `已完成`，`R-06` 退休，`requirements_verified(up)` 由 `7` 推进至 `8`，状态头 `status` 推进至 `已完成`。
  2. **范围与环境预期**：`git diff 86bb2d84..origin/main --name-only` 全部文件位于任务允许边界内（零越界、零修改 `docs/locus-v2/locus-v2.md`、零修改 `.deps/delta`），本地 worktree 仍保留在 `locus-wire-view-and-ci-hardening` 分支。
  3. **预计投入**：工作者 `M-03 / Step 1` `~5–9 min`（含远端双平台 GitHub Actions 排队执行），独立验收者 `Cycle 3` `~2–4 min`（付费验证 `0 美元`）。

## 门禁

- **当前应红（待达成的最终条件）**：
  - 尚无已合入 `main` 的 PR，`origin/main` 仍停留在基线 `86bb2d8474acc2eb1a07abc5231d6258119be721`，远端双平台 GitHub Actions 尚未实跑新 `.github/workflows/ci.yml`（`R-06` 仍开放）。
- **完成应绿（`M-03` 验收命令与终验门禁）**：
  - `gh pr view locus-wire-view-and-ci-hardening --json state,mergeCommit,statusCheckRollup`（`state == "MERGED"`，`ubuntu-latest` 与 `macos-latest` 全绿）
  - `git fetch origin && git merge-base --is-ancestor <pr_head> origin/main`
  - 独立验收者在 `origin/main` 干净克隆上执行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh` 退出码 `0`（三后端 `188/188` 全绿零警告、`.mbti` 零漂移、`.deps/delta` 零改动）
- **不得退化**：`M-01`（`REQ-01`–`REQ-05`）与 `M-02`（`REQ-06`–`REQ-07`）全部既有测试、`.mbti` 向后兼容、正负向脚本门禁与源码 `0` 处 `extern` 不得退化；`.deps/delta` 与同级仓库严格只读。

## 工作者提案

- **本步做了什么（`M-03 / Step 1`）**：
  1. 执行非变基合并 `git fetch origin && git merge --no-edit origin/main`（`Already up to date.`，`origin/main` 原为 `86bb2d8474acc2eb1a07abc5231d6258119be721`），运行本地全量 `bash scripts/ci.sh` 确认三后端 `native` / `js` / `wasm-gc` 均 `188/188 passed, 0 failed`、零警告、`.mbti` 零漂移，边界审计确认相对 `86bb2d84` 仅 13 个允许文件、`src/` `0` 处 `extern` 声明、`.deps/delta` 零改动且停留在 `7a803b7c2da4c4f4e5f927fd14d47aaf78712b8e`（证据：`docs/locus-wire-view-and-ci-hardening/evidence/cycle-3/ci.txt`、`docs/locus-wire-view-and-ci-hardening/evidence/cycle-3/boundary-audit.txt`）。
  2. 推送分支 `git push -u origin locus-wire-view-and-ci-hardening`（PR 头提交 `291ee694e790d137e71bd1aa63c5b1c6e1ca5f69`），创建 PR [#6](https://github.com/fluxionlab/locus/pull/6)（`gh pr create --base main --head locus-wire-view-and-ci-hardening --fill`）。
  3. 轮询确认远端 checks 注册后执行 `gh pr checks locus-wire-view-and-ci-hardening --watch`：`check (ubuntu-latest)` `35s` 一次通过；`check (macos-latest)` 首次在 GitHub Actions 队列等待 `15m1s` 未分配到 runner（`runner_name: ""`, `steps: []`, `conclusion: cancelled`），按「资源等待不结束轮次」执行 `gh run rerun 50025461561 --failed` 重新排队后于 `56s` 通过（日志核实双平台均检出锁定 `fluxionlab/delta` SHA `7a803b7c2da4c4f4e5f927fd14d47aaf78712b8e`、安装并校验 `moonc v1.0.0-rc2+ca74ebe6d`、全量三后端 `188/188 passed, 0 failed`；证据：`docs/locus-wire-view-and-ci-hardening/evidence/cycle-3/pr-checks-watch.txt`、`docs/locus-wire-view-and-ci-hardening/evidence/cycle-3/origin-main-selfcheck.txt`）。
  4. 双平台 Checks 全绿后执行 `gh pr merge locus-wire-view-and-ci-hardening --merge`（不传 `--delete-branch`），PR #6 状态为 `MERGED`，合并提交 `2af908ee23f46a9a5c8d982a7c8afef2cdb8cb73`；`git fetch origin` 验证 `git merge-base --is-ancestor 291ee694e790d137e71bd1aa63c5b1c6e1ca5f69 origin/main` 通过，`git diff 86bb2d84..origin/main --name-only` 严格限定于 13 个允许文件，本地 worktree 仍停留在 `locus-wire-view-and-ci-hardening` 分支（证据：`docs/locus-wire-view-and-ci-hardening/evidence/cycle-3/pr-and-merge.txt`）。
  5. 交验前在 `origin/main`（`2af908ee23f46a9a5c8d982a7c8afef2cdb8cb73`）临时干净克隆上自查 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh`，三后端 `188/188` 全绿零警告、克隆与 `.deps/delta` 零脏文件，并已清理临时克隆目录（证据：`docs/locus-wire-view-and-ci-hardening/evidence/cycle-3/origin-main-selfcheck.txt`）。
  6. 已将 `M-03` 标为 `待审`，留存本步文档与证据检查点提交并推送至 `origin locus-wire-view-and-ci-hardening`（不触碰 `main`）。
- **实际投入**：总活动墙钟 `~20 min`（本地构建/合并/自查合计 `~3 min`，GitHub Actions `macos-latest` 队列等待与重跑合计 `~17 min`）；付费验证 `0 美元`。
- **对照预期的完成情况**：
  - 预期 1（PR 创建、双平台 CI 全绿、`MERGED` 合入 `main` 且 `origin/main` 干净克隆自查通过）：已备齐全部产物与证据（PR #6 `MERGED`、`mergeCommit: 2af908ee23f46a9a5c8d982a7c8afef2cdb8cb73`、`ubuntu-latest` 35s PASS、`macos-latest` 56s PASS），交 Cycle 3 独立验收者终验。
  - 预期 2（`git diff 86bb2d84..origin/main --name-only` 零越界、零改 `docs/locus-v2/locus-v2.md` 与 `.deps/delta`、worktree 停留在 `locus-wire-view-and-ci-hardening` 分支）：全部满足。
  - 预期 3（预计投入 `~5–9 min`）：实际总墙钟 `~20 min` 超出预计区间，原因系 GitHub Actions 托管 `macos-latest` runner 首次排队 15 分钟未分配被自动取消并经 `gh run rerun --failed` 重跑，本地执行仅 `~3 min`。
- **进度量的本步值及来源**：建议由 Cycle 3 独立验收者在 `origin/main` 干净克隆终验通过后，将 `requirements_verified(up)` 由 `7` 推进至 `8`（`REQ-08` 闭合）、退休 `R-06`（`risks: 6/6`）、将 `M-03` 由 `待审` 标为 `已完成`（`milestones: 3/3`），并推进任务状态至 `已完成`。
- **下一步提案及理由**：由独立验收者执行 `Cycle 3` 终验——核验 PR #6 状态与双平台 checks、`git merge-base --is-ancestor 291ee694e790d137e71bd1aa63c5b1c6e1ca5f69 origin/main`、在 `origin/main`（`2af908ee23f46a9a5c8d982a7c8afef2cdb8cb73`）干净克隆上冷运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh` 并核查改动边界；全部通过后置 `status: 已完成`，交主 agent 落盘终态记录并执行队列接力。
- **复评或换量提案**：无。
- **向主 agent 提过的问题及得到的回答**：无（Task、设计与验收记录规则明确，无未决歧义）。
