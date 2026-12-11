# locus-hit-test-and-input 验收记录

## 未闭合缺陷

无（当前里程碑 `M-03` 无未闭合缺陷）。

- 已闭合历史缺陷（`M-02`）：`DEF-01`（多指针并发下死节点监听器桶过早清理缺陷，`多副本漂移` · `src/input`）已于提交 `305dc5ccd9f962540975dd005bb23b700fb97cf2` 通过单一权威跨指针引用保活门控 `is_node_referenced_by_any_pointer` + `cleanup_dead_node_if_unreferenced` 结构性闭合全部 5 处自动清理路径，并补齐 5 类多指针交错回归单测；Cycle 4 独立验收者于提交 `b2de3a610dea22caac8c7b44ddce3306628f4fc1` 干净克隆运行 `bash scripts/ci.sh`（三后端 `128/128` 零警告、`3202 ms`）与额外 7 组深度对抗探针（`A-PROBE-1`–`A-PROBE-7`，三后端 `33/33` 全绿）复验通过。

## 根因与范围

- **Cycle 4 独立验收结论**：**`接受`**。`M-02` 标为 **`已完成`**（`milestones: 2/3`），风险 `R-04` 标为 **`已退休`**（`risks: 4/5`），进度量 `requirements_verified(up)` 推进至 `7`（已验证闭合 `REQ-01`、`REQ-02`、`REQ-03`、`REQ-04`、`REQ-05`、`REQ-06`、`REQ-07`，外加 `REQ-08` 下游消费契约；剩余 `REQ-08` 合入 `main` 与 `origin/main` 干净克隆终验归属 `M-03`），`current-milestone` 推进至 `M-03`，`cycle` 推进至 `4/4`（说明：依据固定约束与「交接与账目」，到达预计圈数 `C = 4` 不触发停止或复评，当前已推进至最终收口里程碑 `M-03`，只需 1 圈有界工作即可完成全部目标），接受工作者下一步提案并将 `next-step` 设为 `M-03 / Step 1`。
- **上一圈预期（Cycle 3 写入）逐条核对**：
  1. 推进预期（续用同一步工作者闭合 `DEF-01` 并新增覆盖全部 5 类交错场景的回归测试、完成负向变异自查、将证据写入 `docs/locus-hit-test-and-input/evidence/cycle-4/`、提交并推送检查点至 `origin locus-hit-test-and-input`、标 `M-02` 为 `待审` 并写明「工作者提案」）→ **命中**（证据：提交 `305dc5c`、`b2de3a6` 已推送至 `origin/locus-hit-test-and-input`，`evidence/cycle-4/{red-repro,ci,static-checks,self-check-mutation}.txt` 与验收记录「工作者提案」齐全）。
  2. 门禁预期（干净克隆运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 三后端零警告 100% 通过、总测试数 `> 123`、`.mbti` 零漂移、边界纯净、`.deps/delta` 零改动、`0` 处 `extern`，原 `PROBE-1`/`2`/`3`/`4`/`9` 全绿且双诊断归零）→ **命中**（证据：于 `b2de3a6` 临时干净克隆实跑 `bash scripts/ci.sh` 耗时 `3202 ms`，`native`/`js`/`wasm-gc` 三后端全部 **`128/128 passed, 0 failed`**、零警告、`.mbti` 零漂移；`git diff 7228916..HEAD --name-only` 仅含 `src/input/` 与 `docs/locus-hit-test-and-input/`、`0` 处 `extern`、`.deps/delta` 零改动；单源审计确认 `remove_node_listeners` 仅经显式 `prune_dead_nodes` 与唯一自动清理门控 `cleanup_dead_node_if_unreferenced` 调用；独立新增 7 组深度对抗探针 `A-PROBE-1`–`A-PROBE-7` 在三后端 `33/33` 全绿；详见 `docs/locus-hit-test-and-input/evidence/cycle-4/acceptance-clean-clone.txt`）。
  3. 预计投入（工作者定向续修 `~2–4 min`，Cycle 4 独立验收 `~2.5–3.5 min`）→ **命中**（工作者实测 `~3 min`，本圈独立验收实测 `~3 min`）。
  4. 偏离与自查核对：工作者无偏离；先红复现 5/5 稳定失败（`evidence/cycle-4/red-repro.txt`），负向变异自查绕过 `is_node_referenced_by_any_pointer` 门控立即失败 `6` 项，还原后 `26/26` 全绿（`evidence/cycle-4/self-check-mutation.txt`）。

## 下一步要达成的结果

- **目标里程碑与步**：`M-03 / Step 1`（合并最新 `origin/main`、全量 CI 通过后经 PR + GitHub Actions 双平台全绿合入 `main`，准备 `origin/main` 干净克隆终验）。
- **必须成立的不变量与范围（覆盖 `REQ-08` 与退休 `R-05`）**：
  1. **分支同步与非 rebase 纪律**：在隔离 worktree `/Users/draco/Work/fluxionlab/locus/locus-hit-test-and-input`（分支 `locus-hit-test-and-input`）内执行 `git fetch origin && git merge origin/main`（**严禁 rebase**；若存在冲突按仓库规则解决，共享台账/清单取并集，且本分支自身改动严格保持在 `src/input/` 与 `docs/locus-hit-test-and-input/`，绝不改动非归属包、根包、队列文档或 `.deps/delta`）；
  2. **合入前全量本地门禁**：执行 `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && bash scripts/update-mbti.sh && bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 100% 通过且零警告、`.mbti` 零漂移、`.deps/delta` 零改动、`src/input/` `0` 处 `extern`；
  3. **PR 创建、双平台 CI 全绿与安全合入 `main`**：
     - 推送合并后提交至 `origin locus-hit-test-and-input`（`git push -u origin locus-hit-test-and-input`）；
     - 创建 PR（`gh pr create --fill`）并等待 GitHub Actions 双平台（`ubuntu-latest` / `macos-latest`）CI Checks 全部通过（`gh pr checks --watch`）；
     - 执行 `gh pr merge --merge` 合入 `main`（**严禁传 `--delete-branch`**，以免 worktree 内切回 `main` 报错）；
     - 核实 `git fetch origin && git merge-base --is-ancestor <pr_head> origin/main` 成立且 PR 状态为 `MERGED`、本地 worktree 保持在 `locus-hit-test-and-input` 分支且工作树干净；
  4. **证据落盘与交接**：将合并提交信息、本地 `bash scripts/ci.sh` 输出、PR 编号/链接、`gh pr checks` 双平台通过记录与 `gh pr view` `MERGED` 状态写入 `docs/locus-hit-test-and-input/evidence/cycle-5/`，提交记录检查点并推送至 `origin locus-hit-test-and-input`，将 `M-03` 标为 `待审` 并填写下方「工作者提案」。
- **下一圈（Cycle 5）可二元判定的预期与预计投入**：
  1. **推进预期**：工作者完成 `M-03 / Step 1`（合并最新 `origin/main`、本地三后端 CI 全绿、PR 创建与双平台 GitHub Actions 全绿、`gh pr merge --merge` 合入 `main`、留存证据至 `docs/locus-hit-test-and-input/evidence/cycle-5/`、提交推送检查点、标 `M-03` 为 `待审` 并写明「工作者提案」）。
  2. **门禁预期**：Cycle 5 独立验收者核实 PR 状态为 `MERGED`、GitHub Actions 双平台全绿、`<pr_head>` 为 `origin/main` 祖先且本地 `.deps/delta` 零改动，并在从 `origin/main` 建立的临时干净克隆上运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端零警告 100% 通过，退休 `R-05`、将 `M-03` 标为 `已完成` 并置任务终态 `已完成`。
  3. **预计投入**：工作者合入与等待双平台 PR CI 约 `~3–6 min`，Cycle 5 独立验收者 `origin/main` 干净克隆终验约 `~2.5–3.5 min`。

## 门禁

- **当前应红**：`origin/main` 尚未包含本任务 `src/input/` 提交（`M-03` 尚未合入 `main`）。
- **完成应绿**：
  - `git fetch origin && git merge-base --is-ancestor <pr_head> origin/main`
  - PR 状态 `MERGED` 且 GitHub Actions `ubuntu-latest` / `macos-latest` Checks 全部 `SUCCESS`
  - 于 `origin/main` 临时干净克隆执行 `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 三后端零警告 100% 通过
  - 本分支自身改动边界纯净（仅 `src/input/` 与 `docs/locus-hit-test-and-input/`）、源码 `0` 处 `extern`、`.deps/delta` 零改动。
- **不得退化**：已完成的 `M-01`（`hit_test`）与 `M-02`（`PointerRouter` + 下游消费测试，三后端 `128/128` 零警告）及主干合并引入的所有其他子包测试全部保持 100% 通过且零警告。

## 工作者提案

- **本步做了什么（`M-03 / Step 1`）**：
  1. 在隔离 worktree `/Users/draco/Work/fluxionlab/locus/locus-hit-test-and-input`（分支 `locus-hit-test-and-input`）先提交 Cycle 4 验收与 Cycle 5 派发记录（`0855468`），随后执行 `git fetch origin && git merge --no-edit origin/main`（严格非 rebase，零冲突合并包含 Q-06 `src/display_list/` 的最新 `origin/main` 提交 `51ef6d3`，生成合并提交 `8be6414749b040269eba735dd0bdd559bf290d68`）。
  2. 在合并提交 `8be6414` 上执行 `bash scripts/update-mbti.sh && bash scripts/ci.sh`（耗时 `3069 ms`），`native` / `js` / `wasm-gc` 三后端全部 **`150/150 passed, 0 failed`**、零警告、`.mbti` 零漂移、`.deps/delta` 零改动；边界静态核查确认 `git diff origin/main...HEAD --name-only` 全部仅位于 `src/input/` 与 `docs/locus-hit-test-and-input/`、`0` 处 `extern`（证据：`docs/locus-hit-test-and-input/evidence/cycle-5/ci.txt`、`docs/locus-hit-test-and-input/evidence/cycle-5/static-checks.txt`）。
  3. 执行 `git push -u origin locus-hit-test-and-input` 与 `gh pr create --fill` 创建 PR [#4](https://github.com/fluxionlab/locus/pull/4)，通过 `gh pr checks 4 --watch` 等待 GitHub Actions 双平台 CI 全部通过（`CI/check (ubuntu-latest)` `32s` `SUCCESS`、`CI/check (macos-latest)` `46s` `SUCCESS`），随后执行 `gh pr merge 4 --merge`（未传 `--delete-branch`）安全合入 `main`（合并提交 `e3b1cc2881929249714e3b7bd70b9e8b7590edd3`），并核实 `git merge-base --is-ancestor 8be6414749b040269eba735dd0bdd559bf290d68 origin/main` 通过、本地 worktree 保持在 `locus-hit-test-and-input` 分支（证据：`docs/locus-hit-test-and-input/evidence/cycle-5/pr-and-merge.txt`）。
  4. 交给验收前自查：直接从远端 `git@github.com:fluxionlab/locus.git` 的 `main` 分支建立临时干净克隆（`clone_head == origin_main == e3b1cc2881929249714e3b7bd70b9e8b7590edd3`），运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`，三后端全部 **`150/150 passed, 0 failed`**、零警告且 `src/input/` `0` 处 `extern`（证据：`docs/locus-hit-test-and-input/evidence/cycle-5/origin-main-selfcheck.txt`）。
  5. 已将 `M-03` 标为 `待审`，留存本步全部证据与记录提交并推送至 `origin locus-hit-test-and-input`。
- **实际投入**：约 `~7.5 min`（其中约 `~5.5 min` 为 GitHub Actions `macos-latest` 队列等待，本地合并、门禁、自查与记录约 `~2 min`；严格遵守「资源等待不结束轮次」）。
- **对照预期的完成情况**：已完成验收记录「下一步要达成的结果」中全部 4 项要求（合并 `origin/main` 非 rebase、合入前本地三后端全绿与边界纯净、PR #4 双平台 CI 全绿后 `--merge` 合入 `main` 且核实祖先关系、证据落盘至 `evidence/cycle-5/` 并推送检查点、标 `M-03` 为 `待审`），由 Cycle 5 独立验收者在 `origin/main` 干净克隆上独立判定。
- **进度量的本步值及来源**：建议由 Cycle 5 独立验收者在 `origin/main` 干净克隆复验通过并退休 `R-05` 后，将 `requirements_verified(up)` 从 `7` 更新为 `8`（`REQ-01`–`REQ-08` 全部闭合；来源：PR #4 `MERGED`、双平台 CI 全绿及 `evidence/cycle-5/{ci,static-checks,pr-and-merge,origin-main-selfcheck}.txt`）。
- **下一步提案及理由**：由 Cycle 5 独立验收者核验 PR #4 `MERGED` 状态、双平台 CI 结果与 `<pr_head>` 祖先关系，并在 `origin/main` 临时干净克隆执行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 完成终验；若全部通过，退休 `R-05`、将 `M-03` 标为 `已完成` 并将任务状态置为 `已完成`。
- **复评或换量提案**：无。
- **向主 agent 提过的问题及得到的回答**：无。
