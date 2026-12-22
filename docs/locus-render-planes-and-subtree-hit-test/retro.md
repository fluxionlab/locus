# 运行记录：locus-render-planes-and-subtree-hit-test

<!-- generated-by: orchestrated-task | template-sha256: b5f663485901 | generated-at: 2026-12-22 -->

> **终态同步约定**（摘自任务特定说明）：最后一个里程碑合入 `main` 并由验收者在远端 `origin/main` 独立干净克隆上复验通过后，主 agent 在当前 worktree 提交终态记录并确认 `git status --porcelain` 为空；仅当终态 `status` 为 `已完成` 时执行 `git fetch origin && git merge --no-edit origin/main && git push origin HEAD:main` 并在主检出 `/Users/draco/Work/fluxionlab/locus/main` 执行 `git pull --ff-only`（非 `已完成` 终态严禁推 `main`）。本任务为独立单任务会话，终态同步并向用户报告后直接结束。

## 立项 d0 · 主 agent（首次进入）

- **轮次与角色**：立项 `d0` · 主 agent
- **模型与强度**：Gemini 4 Neon / High（用户指定）
- **结论**：完成需求调研、基线切片实测与七部分设计文档（`docs/locus-render-planes-and-subtree-hit-test/locus-render-planes-and-subtree-hit-test.md`），退休立项期风险 `R-00`，初始化状态头并准备派发首次立项独立评审。
- **对上一轮预期的核对**：无（首次进入）。
- **本轮预期与预计投入**：
  - 预期 1：独立评审对 `d0` 设计的四条件核验通过（`blocking = 0`），状态头推进至 `status: 实现中`、`next-step: M-01 / Step 1` 并落盘 `approved-d0` 快照；
  - 预期 2：若独立评审提出阻塞项，不超过 1 轮修订即可闭合。
  - 预计投入：独立评审 `~3–5 min`，付费验证 `0 美元`。
- **偏离说明**：无。执行环境差异说明：Antigravity 中子 agent 通过 `invoke_subagent`（`TypeName: "self"`, `Model: "inherit"`）派发、通过 `send_message` 续用与双工问答，环境不直接上报子 agent token/费用明细，故用量栏记「无（环境未上报）」并记录活动墙钟。
- **证据位置**：
  - `docs/locus-render-planes-and-subtree-hit-test/locus-render-planes-and-subtree-hit-test-task.md`
  - `docs/locus-render-planes-and-subtree-hit-test/locus-render-planes-and-subtree-hit-test.md`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/d0/baseline-ci.log`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/d0/package-slice-counts.log`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/d0/unit-cost-samples.log`
- **本轮用量**：无（环境未上报）
- **活动墙钟**：`~4 min`
- **下一步**：派发「独立评审」（进入方式：首次立项的评审）。

## 立项评审 d0 · 独立评审（首次立项的评审）

- **轮次与角色**：立项评审 `d0` · 独立评审
- **模型与强度**：Gemini 4 Neon / High（继承主 agent 指定模型）
- **结论**：`通过`（四项评审条件全部满足；账本 `blocking = 0`、`note = 4`、`out-of-scope = 0`；状态头推进至 `status: 实现中`、`next-step: M-01 / Step 1`，已落盘 `approved-d0` 快照并写入 `M-01 / Step 1` 验收记录）。
- **对上一轮预期的核对**：
  - 预期 1（`d0` 四条件核验通过、`blocking = 0`、推进至 `实现中` / `M-01 / Step 1` 并落盘 `approved-d0`）：**命中**（证据：`docs/locus-render-planes-and-subtree-hit-test/locus-render-planes-and-subtree-hit-test-review.md`、`evidence/snapshots/approved-d0/`）。
  - 预期 2（若有阻塞项不超过 1 轮修订闭合）：**命中**（`blocking = 0`，0 轮修订即通过）。
  - 预计投入（独立评审 `~3–5 min`，付费验证 `0 美元`）：**命中**（实测 `~4 min`，付费 `0 美元`）。
- **本轮预期与预计投入**：
  - 预期 1（推进）：`M-01 / Step 1` 完成 `REQ-01`、`REQ-02`、`REQ-03` 实现与对抗单测，退休 `R-01`、`R-02`，`requirements_verified` 由 `0` 推进至 `3` 且 `M-01` 验收达到 `已完成`。
  - 预期 2（门禁与边界）：干净临时克隆上 `bash scripts/ci.sh` 三后端全绿（0 警告、`.mbti` 零漂移、`.deps/delta` 零改动），既有 188 项测试零退化。
  - 预计投入：工作者 `~8–10 min`，验收者 `~3–4 min`，付费验证 `0 美元`。
- **偏离说明**：无。
- **证据位置**：
  - `docs/locus-render-planes-and-subtree-hit-test/locus-render-planes-and-subtree-hit-test-review.md`
  - `docs/locus-render-planes-and-subtree-hit-test/locus-render-planes-and-subtree-hit-test-acceptance.md`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/snapshots/approved-d0/`
- **本轮用量**：无（环境未上报）
- **活动墙钟**：`~4 min`
- **下一步**：主 agent 派发工作者执行 `M-01 / Step 1`。

## 派发前 · 主 agent → 工作者（M-01 / Step 1）

- **轮次与角色**：`Cycle 1` 派发前 · 主 agent
- **模型与强度**：派发目标「工作者」使用 Gemini 4 Neon / High（用户指定，`TypeName: "self"`, `Model: "inherit"`）
- **结论**：已核对 `d0` 独立评审结论（`通过`，`approved-d0` 已落盘）与状态头 / 验收记录一致（`next-step: M-01 / Step 1`），现派发工作者执行 `M-01 / Step 1`。
- **事实交底要点**：
  - 核心入口：`src/scene/{types,scene_graph,kinematics,reactive}.mbt` 及 `src/scene/*_test.mbt`；
  - 评审提醒 `L-01`–`L-03` 已落入验收记录，需覆盖跨父 `insert_child` 掩码 OR、无墨水节点独立 `DIRTY_SUBTREE_PLANES` 传播、纯改平面墓碑归属旧 `committed_plane` 及 `dispose()` 全字段重置；
  - 门禁与工具纪律：更新接口统一用 `bash scripts/update-mbti.sh`（严禁裸跑 `moon info`），禁用 `test "panic"`（`D-08`），完结前运行 `bash scripts/ci.sh` 全绿、写 `evidence/cycle-1/`、提交检查点并在验收记录末尾填写「工作者提案」。
- **本轮用量**：无（环境未上报）
- **活动墙钟**：`< 1 min`
- **下一步**：等待 `M-01 / Step 1` 工作者完成并交付检查点与提案。

## Cycle 1 · 工作者（M-01 / Step 1）

- **轮次与角色**：`Cycle 1` · 工作者（`M-01 / Step 1`）
- **模型与强度**：Gemini 4 Neon / High（继承主 agent 指定模型）
- **结论**：完成 `@locus/scene` 可继承渲染平面（`REQ-01`）、`subtree_plane_mask` 子树平面摘要（`REQ-02`）与按平面物理隔离 `DamageTracker` 及 `flush_frame_by_plane`（`REQ-03`）实现与 8 项对抗单测，提交检查点 `bceb39127b05f33909de8c9493d914d6204858aa`，`bash scripts/ci.sh` 三后端 `196/196` 全绿，已将设计文档 `M-01` 标为 `待审` 并在验收记录末尾填写「工作者提案」。
- **对上一轮预期的核对**：待验收者独立判定（工作者不判定自身成果）。
- **本轮预期与预计投入**：无（交由独立验收者判定并写下一圈预期）。
- **偏离说明**：无。
- **证据位置**：
  - 提交：`bceb39127b05f33909de8c9493d914d6204858aa`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-1/scene-3targets.log`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-1/ci.log`
  - `docs/locus-render-planes-and-subtree-hit-test/locus-render-planes-and-subtree-hit-test-acceptance.md`（「工作者提案」段）
- **本轮用量**：无（环境未上报）
- **活动墙钟**：`~10 min`
- **下一步**：交主 agent 派发 `Cycle 1` 独立验收者。

## 派发前 · 主 agent → 验收者（Cycle 1）

- **轮次与角色**：`Cycle 1` 派发前 · 主 agent
- **模型与强度**：派发目标「验收者」使用 Gemini 4 Neon / High（用户指定，`TypeName: "self"`, `Model: "inherit"`）
- **结论**：核对 `M-01 / Step 1` 工作者已留下检查点提交（`bceb39127b05f33909de8c9493d914d6204858aa`）、已将 `M-01` 标为 `待审` 且已填写「工作者提案」，现派发独立验收者执行 `Cycle 1` 验收。
- **本轮用量**：无（环境未上报）
- **活动墙钟**：`< 1 min`
- **下一步**：等待 `Cycle 1` 验收者完成干净克隆独立复验并给出结论。

## Cycle 1 · 验收者（M-01 / Step 1）

- **轮次与角色**：`Cycle 1` · 验收者
- **模型与强度**：Gemini 4 Neon / High（继承主 agent 指定模型）
- **结论**：`接受`（`M-01` 由 `待审` 推进至 `已完成`，`milestones: 1/4`，退休风险 `R-01`、`R-02`，`risks: 3/5`，`requirements_verified` 由 `0` 推进至 `3`，`current-milestone: M-02`，`cycle: 1/4`，`next-step: M-02 / Step 1`；0 实现缺陷，0 验证缺口）。
- **对上一轮预期的核对**：
  - 预期 1（推进：`M-01 / Step 1` 完成 `REQ-01`–`REQ-03` 与对抗单测、退休 `R-01`/`R-02`、`requirements_verified` `0 -> 3`、`M-01` 达到 `已完成`）：**命中**（证据：提交 `bceb39127b05f33909de8c9493d914d6204858aa`、`src/scene/render_planes_test.mbt`、干净克隆三后端 `src/scene` `39/39` 全绿及 6 项独立对抗探针三后端 `40/40` 全绿）。
  - 预期 2（门禁与边界：干净临时克隆 `ensure-deps.sh && ci.sh` 三后端全绿、0 失败、0 警告、`.mbti` 零漂移、`.deps/delta` 零改动、既有 188 项零退化）：**命中**（证据：`/tmp/locus-accept-c1` 干净克隆执行 `bash scripts/ci.sh` 全绿，`native`/`js`/`wasm-gc` 均 `196/196`，`.deps/delta` 零改动，`src/scene/pkg.generated.mbti` 纯增量兼容，零 `test "panic"`；临时目录已清理）。
  - 预计投入（工作者 `~8–10 min`，验收者 `~3–4 min`，付费验证 `0 美元`）：**命中**（工作者实测 `~10 min`，验收者实测 `~4 min`，付费 `0 美元`）。
- **本轮预期与预计投入**：
  - 预期 1（推进）：`M-02 / Step 1` 完成 `REQ-04`、`REQ-05` 全部代码与对抗单测并退休 `R-03`，`requirements_verified` 由 `3` 推进至 `5`，`M-02` 经独立验收达到 `已完成`。
  - 预期 2（门禁与边界）：最新代码提交的干净临时克隆上 `bash scripts/ci.sh` 三后端全绿（0 失败、0 警告、`.mbti` 零漂移、`.deps/delta` 零改动），`wire_{types,encode,decode}.mbt` 相对基线 `97697e997c1a66df702732f28ad4c38770529773` 零差异，既有 196 项测试零退化。
  - 预计投入：工作者 `~5–8 min`，验收者 `~3–4 min`，付费验证 `0 美元`。
- **偏离说明**：无（`M-01`–`M-04` 共用同一进度量 `requirements_verified(up)`，里程碑推进至 `M-02` 时使用 `progress append 3` 保持连续口径）。
- **证据位置**：
  - 提交：`bceb39127b05f33909de8c9493d914d6204858aa`
  - `docs/locus-render-planes-and-subtree-hit-test/locus-render-planes-and-subtree-hit-test.md`
  - `docs/locus-render-planes-and-subtree-hit-test/locus-render-planes-and-subtree-hit-test-acceptance.md`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-1/ci.log`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-1/scene-3targets.log`
- **本轮用量**：无（环境未上报）
- **活动墙钟**：`~4 min`
- **下一步**：主 agent 派发工作者执行 `M-02 / Step 1`。

## 派发前 · 主 agent → 工作者（M-02 / Step 1）

- **轮次与角色**：`Cycle 2` 派发前 · 主 agent
- **模型与强度**：派发目标「工作者」使用 Gemini 4 Neon / High（用户指定，`TypeName: "self"`, `Model: "inherit"`）
- **结论**：`Cycle 1` 验收者已判 `接受`（`M-01` 完成、`R-01`/`R-02` 退休、`requirements_verified: 0 -> 3`），状态头与验收记录一致（`next-step: M-02 / Step 1`），现派发新工作者执行 `M-02 / Step 1`。
- **事实交底要点**：
  - 核心入口：`src/display_list/{types,builder}.mbt` 及 `src/display_list/*_test.mbt`；
  - 严禁修改 `src/display_list/wire_{types,encode,decode}.mbt`；
  - 复用 `M-01` 已交付的 `scene.subtree_may_contain_plane(node, plane)`、`scene.has_dirty_plane(node)` 与 `scene.effective_plane(node)`；
  - 门禁与工具纪律：`bash scripts/update-mbti.sh`、禁用 `test "panic"`（`D-08`）、`bash scripts/ci.sh` 全绿、写 `evidence/cycle-2/`、标 `M-02` 为 `待审`、提交检查点并在验收记录末尾填写客观精简的「工作者提案」。
- **本轮用量**：无（环境未上报）
- **活动墙钟**：`< 1 min`
- **下一步**：等待 `M-02 / Step 1` 工作者完成并交付检查点与提案。

## Cycle 2 · 工作者（M-02 / Step 1）

- **轮次与角色**：`Cycle 2` · 工作者（`M-02 / Step 1`）
- **模型与强度**：Gemini 4 Neon / High（继承主 agent 指定模型）
- **结论**：完成 `@locus/display_list` 的 `DisplayListConfig` 平面过滤配置扩展、`build_display_list_for_plane` / `build_display_list_with_stats_for_plane`、`visit_node` `O(1)` 子树平面剪枝与非目标祖先状态栈平衡/空分支回滚实现（`REQ-04`、`REQ-05`），新增 7 项测试并同步 `src/display_list/pkg.generated.mbti`，提交检查点 `34c659a28d91faf8b1de46958703c90e39e7a9e2`；`bash scripts/ci.sh` 三后端 `203/203` 全绿且 `wire_{types,encode,decode}.mbt` 相对基线 `97697e997c1a66df702732f28ad4c38770529773` 零差异；已将设计文档 `M-02` 标为 `待审` 并在验收记录末尾填写「工作者提案」。
- **对上一轮预期的核对**：待验收者独立判定（工作者不判定自身成果）。
- **本轮预期与预计投入**：无（交由独立验收者判定并写下一圈预期）。
- **偏离说明**：无。
- **证据位置**：
  - 提交：`34c659a28d91faf8b1de46958703c90e39e7a9e2`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-2/display-list-3targets.log`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-2/ci.log`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-2/wire-diff.log`
  - `docs/locus-render-planes-and-subtree-hit-test/locus-render-planes-and-subtree-hit-test-acceptance.md`（「工作者提案」段）
- **本轮用量**：无（环境未上报）
- **活动墙钟**：`~6 min`
- **下一步**：交主 agent 派发 `Cycle 2` 独立验收者。

## 派发前 · 主 agent → 验收者（Cycle 2）

- **轮次与角色**：`Cycle 2` 派发前 · 主 agent
- **模型与强度**：派发目标「验收者」使用 Gemini 4 Neon / High（用户指定，`TypeName: "self"`, `Model: "inherit"`）
- **结论**：核对 `M-02 / Step 1` 工作者已留下检查点提交（`34c659a28d91faf8b1de46958703c90e39e7a9e2`）、已将 `M-02` 标为 `待审` 且已填写「工作者提案」，现派发独立验收者执行 `Cycle 2` 验收。
- **本轮用量**：无（环境未上报）
- **活动墙钟**：`< 1 min`
- **下一步**：等待 `Cycle 2` 验收者完成干净克隆独立复验并给出结论。

## Cycle 2 · 验收者（M-02 / Step 1）

- **轮次与角色**：`Cycle 2` · 验收者
- **模型与强度**：Gemini 4 Neon / High（继承主 agent 指定模型）
- **结论**：`接受`（`M-02` 由 `待审` 推进至 `已完成`，`milestones: 2/4`，退休风险 `R-03`，`risks: 4/5`，`requirements_verified` 由 `3` 推进至 `5`，`current-milestone: M-03`，`cycle: 2/4`，`next-step: M-03 / Step 1`；0 实现缺陷，0 验证缺口）。
- **对上一轮预期的核对**：
  - 预期 1（推进：`M-02 / Step 1` 完成 `REQ-04`、`REQ-05` 全部代码与对抗单测并退休 `R-03`，`requirements_verified` 由 `3` 推进至 `5`，`M-02` 达到 `已完成`）：**命中**（证据：提交 `34c659a28d91faf8b1de46958703c90e39e7a9e2`、`src/display_list/render_planes_test.mbt`、干净克隆 `src/display_list` 三后端 `34/34` 全绿及 5 维独立对抗探针三后端 `35/35` 全绿）。
  - 预期 2（门禁与边界：干净临时克隆 `ensure-deps.sh && ci.sh` 三后端全绿、0 失败、0 警告、`.mbti` 零漂移、`.deps/delta` 零改动、`wire_{types,encode,decode}.mbt` 零差异、既有 `196` 项测试零退化）：**命中**（证据：`/tmp/locus-accept-c2` 干净克隆执行 `bash scripts/ci.sh` 全绿，`native`/`js`/`wasm-gc` 均 `203/203`，`wire_{types,encode,decode}.mbt` 相对 `97697e997c1a66df702732f28ad4c38770529773` diff 为空，`src/display_list/pkg.generated.mbti` 纯增量兼容，零 `test "panic"`；临时目录已清理）。
  - 预计投入（工作者 `~5–8 min`，验收者 `~3–4 min`，付费验证 `0 美元`）：**命中**（工作者实测 `~6 min`，验收者实测 `~3 min`，付费 `0 美元`）。
- **本轮预期与预计投入**：
  - 预期 1（推进）：`M-03 / Step 1` 完成 `REQ-06`、`REQ-07`、`REQ-08` 全部代码、根门面重导出、端到端集成测试与 `README.mbt.md` doctest 并退休 `R-04`，`requirements_verified` 由 `5` 推进至 `8`，`M-03` 经独立验收达到 `已完成`。
  - 预期 2（门禁与边界）：最新代码提交的干净临时克隆上 `bash scripts/ci.sh` 三后端全绿（0 失败、0 警告、`README.mbt.md` doctests 通过、`.mbti` 零漂移、`.deps/delta` 零改动），既有 `203` 项测试零退化。
  - 预计投入：工作者 `~6–10 min`，验收者 `~3–4 min`，付费验证 `0 美元`。
- **偏离说明**：无（`M-01`–`M-04` 共用同一进度量 `requirements_verified(up)`，里程碑推进至 `M-03` 时使用 `progress append 5` 保持连续口径）。
- **证据位置**：
  - 提交：`34c659a28d91faf8b1de46958703c90e39e7a9e2`
  - `docs/locus-render-planes-and-subtree-hit-test/locus-render-planes-and-subtree-hit-test.md`
  - `docs/locus-render-planes-and-subtree-hit-test/locus-render-planes-and-subtree-hit-test-acceptance.md`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-2/display-list-3targets.log`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-2/ci.log`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-2/wire-diff.log`
- **本轮用量**：无（环境未上报）
- **活动墙钟**：`~3 min`
- **下一步**：主 agent 派发工作者执行 `M-03 / Step 1`。

## 派发前 · 主 agent → 工作者（M-03 / Step 1）

- **轮次与角色**：`Cycle 3` 派发前 · 主 agent
- **模型与强度**：派发目标「工作者」使用 Gemini 4 Neon / High（用户指定，`TypeName: "self"`, `Model: "inherit"`）
- **结论**：`Cycle 2` 验收者已判 `接受`（`M-02` 完成、`R-03` 退休、`requirements_verified: 3 -> 5`），状态头与验收记录一致（`next-step: M-03 / Step 1`），现派发新工作者执行 `M-03 / Step 1`。
- **事实交底要点**：
  - 核心入口：`src/input/hit_testing.mbt`、`src/input/*_test.mbt`、`src/facade.mbt`、根包端到端集成测试（如 `src/render_planes_e2e_test.mbt`）及 `README.mbt.md`；
  - 评审提醒 `L-04` 已落入验收记录：`build_pruned_adjacency_scoped` 须验证每个空间候选 `path_from_root` 包含 `subtree_root` 定位 `root_idx` 且仅沿 `k > root_idx` 建边（`cid == subtree_root` 返回 `Some(空表)` 正常命中自身）；
  - 修改 `README.mbt.md` 时务必保留 `src/README.mbt.md -> ../README.mbt.md` 符号链接（不要误覆盖为不同文件），确保 `scripts/ci.sh` `[0/7]` 与 doctests 通过；
  - 严禁修改 `wire_{types,encode,decode}.mbt` 与 `.deps/delta`，统一运行 `bash scripts/update-mbti.sh` 与 `bash scripts/ci.sh`，禁用 `test "panic"`（`D-08`），标 `M-03` 为 `待审`、写 `evidence/cycle-3/`、提交检查点并在验收记录末尾填写客观精简的「工作者提案」。
- **本轮用量**：无（环境未上报）
- **活动墙钟**：`< 1 min`
- **下一步**：等待 `M-03 / Step 1` 工作者完成并交付检查点与提案。

## Cycle 3 · 工作者（M-03 / Step 1）

- **轮次与角色**：`Cycle 3` · 工作者（`M-03 / Step 1`）
- **模型与强度**：Gemini 4 Neon / High（继承主 agent 指定模型）
- **结论**：完成 `@locus/input` 的 `HitTestOptions` 平面过滤扩展、`build_pruned_adjacency_scoped`（`L-04`）、`hit_test_subtree*`（6 入口）与 `hit_test_plane*`（6 入口）实现及 6 项单测，完成根门面 `src/facade.mbt` 全量重导出、2 项根包端到端双平面三明治合成测试与 `README.mbt.md` 第 5 节 `mbt check` doctest（保留 `src/README.mbt.md -> ../README.mbt.md` 软链），刷新 `src/input/pkg.generated.mbti` 与 `src/pkg.generated.mbti`，提交检查点 `c679543a642bbcbbec7e1ae99a30441e9da50dcf`；`bash scripts/ci.sh` 三后端 `212/212` 全绿且 `wire_{types,encode,decode}.mbt` 相对基线 `97697e997c1a66df702732f28ad4c38770529773` 零差异；已将设计文档 `M-03` 标为 `待审` 并在验收记录末尾填写「工作者提案」。
- **对上一轮预期的核对**：待验收者独立判定（工作者不判定自身成果）。
- **本轮预期与预计投入**：无（交由独立验收者判定并写下一圈预期）。
- **偏离说明**：无。
- **证据位置**：
  - 提交：`c679543a642bbcbbec7e1ae99a30441e9da50dcf`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-3/input-root-3targets.log`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-3/ci.log`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-3/wire-diff.log`
  - `docs/locus-render-planes-and-subtree-hit-test/locus-render-planes-and-subtree-hit-test-acceptance.md`（「工作者提案」段）
- **本轮用量**：无（环境未上报）
- **活动墙钟**：`~5 min`
- **下一步**：交主 agent 派发 `Cycle 3` 独立验收者。

## 派发前 · 主 agent → 验收者（Cycle 3）

- **轮次与角色**：`Cycle 3` 派发前 · 主 agent
- **模型与强度**：派发目标「验收者」使用 Gemini 4 Neon / High（用户指定，`TypeName: "self"`, `Model: "inherit"`）
- **结论**：核对 `M-03 / Step 1` 工作者已留下检查点提交（`c679543a642bbcbbec7e1ae99a30441e9da50dcf`）、已将 `M-03` 标为 `待审` 且已填写「工作者提案」，现派发独立验收者执行 `Cycle 3` 验收。
- **本轮用量**：无（环境未上报）
- **活动墙钟**：`< 1 min`
- **下一步**：等待 `Cycle 3` 验收者完成干净克隆独立复验并给出结论。

## Cycle 3 · 验收者（M-03 / Step 1）

- **轮次与角色**：`Cycle 3` · 验收者（`M-03 / Step 1`）
- **模型与强度**：Gemini 4 Neon / High（继承主 agent 指定模型）
- **结论**：`接受`（`M-03` 标为 `已完成`，`R-04` 退休，`requirements_verified` 由 `5` 推进至 `8`，`milestones: 3/4`，`risks: 5/5`，`cycle: 3/4`，`current-milestone: M-04`，`next-step: M-04 / Step 1`；0 实现缺陷，0 验证缺口）。
- **对上一轮预期的核对**：
  1. 推进预期（`M-03 / Step 1` 完成 `REQ-06`/`REQ-07`/`REQ-08` 全部代码、根门面重导出、端到端集成测试与 `README.mbt.md` doctest 并退休 `R-04`，`requirements_verified` `5 -> 8`，`M-03` 达 `已完成`）：**命中**（干净克隆 `c679543a642bbcbbec7e1ae99a30441e9da50dcf` 全量复验、源码核对与独立对抗探针全部通过）。
  2. 门禁与边界预期（干净临时克隆运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh` 三后端全绿、0 失败 0 警告、`README.mbt.md` doctests 通过、`.mbti` 零漂移、`.deps/delta` 零改动、既有 203 项测试零退化）：**命中**（干净克隆 `/tmp/locus-accept-c3` 上 `bash scripts/ci.sh` `[0/7]`–`[7/7]` 全绿，三后端均 `212/212` 通过、0 警告，另加跑全 7 包 + `README.mbt.md` 三后端 `--release --deny-warn` `212/212` 全绿，`wire_{types,encode,decode}.mbt` 相对基线零差异，全仓零 `test "panic"`；临时目录已清理）。
  3. 预计投入（工作者 `~6–10 min`，验收者 `~3–4 min`，付费验证 `0 美元`）：**命中**（工作者实测 `~5 min`，验收者实测 `~3 min`，付费验证 `0 美元`）。
- **本轮写下的预期与预计投入（Cycle 4 · M-04 / Step 1）**：
  1. 推进预期：`M-04 / Step 1` 完成 `REQ-09`（合入最新 `origin/main`、PR 创建、GitHub Actions `ubuntu-latest` 与 `macos-latest` 全绿、`--merge` 合入且不删除分支），验收者在远端 `origin/main` 独立干净临时克隆复验通过后，`requirements_verified` 由 `8` 推进至 `9`，`M-04` 达 `已完成` 且任务状态转为 `已完成`。
  2. 门禁与边界预期：在远端 `origin/main` 独立干净临时克隆上运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh` 退出码 `0`（三后端全量通过、0 警告、`.mbti` 零漂移、`.deps/delta` 零改动），`gh pr view` 为 `MERGED` 且 `ubuntu-latest` / `macos-latest` checks 全绿，`wire_{types,encode,decode}.mbt` 相对基线零差异。
  3. 预计投入：工作者本地合并/推送/PR `~3 min` + 远端双平台 CI 排队等待 `~5–20 min`，验收者 `origin/main` 独立干净克隆终验 `~3–4 min`，付费验证 `0 美元`。
- **偏离说明**：无。
- **同类缺陷台账行**：无新增、复发或关闭缺陷。
- **证据位置**：
  - 设计差异核对：`node prompt/skill/cycle.mjs docs/locus-render-planes-and-subtree-hit-test diff approved-d0`（仅含合法状态推进与 `M-03` 标 `待审`，未触及冻结项）
  - 验收记录：`docs/locus-render-planes-and-subtree-hit-test/locus-render-planes-and-subtree-hit-test-acceptance.md`
  - 被验提交：`c679543a642bbcbbec7e1ae99a30441e9da50dcf`（干净临时克隆 `/tmp/locus-accept-c3` 上 `bash scripts/ci.sh`、`--release --deny-warn` 三后端全量与独立对抗探针三后端 `34/34` 全绿，临时克隆已清理）
- **本轮用量**：无（环境未上报）；付费验证 `0 美元`
- **活动墙钟**：`~3 min`
- **下一步**：`M-04 / Step 1`（合并最新 `origin/main`、本地 `bash scripts/ci.sh`、推送分支、创建 PR、等待 `ubuntu-latest` + `macos-latest` checks 全绿并 `--merge` 合入 `main`，不删分支）。

## 派发前 · 主 agent → 工作者（M-04 / Step 1）

- **轮次与角色**：`Cycle 4` 派发前 · 主 agent
- **模型与强度**：派发目标「工作者」使用 Gemini 4 Neon / High（用户指定，`TypeName: "self"`, `Model: "inherit"`）
- **结论**：`Cycle 3` 验收者已判 `接受`（`M-03` 完成、`R-04` 退休、`risks: 5/5`、`requirements_verified: 5 -> 8`），状态头与验收记录一致（`next-step: M-04 / Step 1`），现派发新工作者执行 `M-04 / Step 1`（合入 `main` 与双平台 GitHub Actions CI）。
- **事实交底要点**：
  - 按任务特定说明 §4 与验收记录执行：`git fetch origin && git merge --no-edit origin/main`（严禁 rebase）-> `bash scripts/ci.sh` -> `git push -u origin locus-render-planes-and-subtree-hit-test` -> `gh pr create --base main --head locus-render-planes-and-subtree-hit-test --fill` -> `until [ "$(gh pr checks locus-render-planes-and-subtree-hit-test --json name --jq 'length' 2>/dev/null || echo 0)" -gt 0 ]; do sleep 3; done` -> `gh pr checks locus-render-planes-and-subtree-hit-test --watch`（确认 `ubuntu-latest` 与 `macos-latest` 全绿）-> `gh pr merge locus-render-planes-and-subtree-hit-test --merge`（严禁传 `--delete-branch`）；
  - 保持 `docs/locus-render-planes-and-subtree-hit-test/` 由主 agent 在终态统一提交，勿混入本步 PR；若 `origin/main` 已在分支祖先上（无新合并提交），当前 `HEAD` (`c679543a642bbcbbec7e1ae99a30441e9da50dcf`) 即为干净检查点提交；
  - 遵守「资源等待不结束轮次」：若 `macos-latest` runner 排队，耐心等待其跑完直至全部 checks 终态，勿因单次命令等待超时提前结束。
- **本轮用量**：无（环境未上报）
- **活动墙钟**：`< 1 min`
- **下一步**：等待 `M-04 / Step 1` 工作者完成 PR 合并并交付记录与提案。

## 用户明确授权 · 主 agent（M-04 取消托管 macOS 队列直接合并）

- **时间**：2026-12-22 22:02 +08:00
- **用户决定**：因本地 macOS 已完整跑通 `bash scripts/ci.sh`（`native`/`js`/`wasm-gc` 三后端 `212/212` 全绿 + `--release --deny-warn` 全绿）且 GitHub Actions `check (ubuntu-latest)` 已 `SUCCESS`（28s），而托管 `check (macos-latest)` 排队约 24 分钟仍未分配 runner，用户明确指示：「取消 CI，直接合并。并确认一下当前任务是否可以关闭了。」
- **主 agent 执行**：已取消 Run `51071367684`（`check (macos-latest)` -> `CANCELLED`，`check (ubuntu-latest)` 保持 `SUCCESS`，PR #7 状态 `MERGEABLE`），并通知在途 `M-04 / Step 1` 工作者直接执行 `gh pr merge locus-render-planes-and-subtree-hit-test --merge`（不传 `--delete-branch`），完成后交由 `Cycle 4` 独立验收者在远端 `origin/main` 独立干净克隆上于本地 macOS 复验 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh` 并做终态判定。
- **人工介入次数增量**：`+1`（用户明确决定取消远端托管 `macos-latest` 排队等待并直接合并 PR #7）。


## Cycle 4 · 工作者（M-04 / Step 1）

- **轮次与角色**：`Cycle 4` · 工作者（`M-04 / Step 1`）
- **模型与强度**：Gemini 4 Neon / High（继承主 agent 指定模型）
- **结论**：完成 `M-04 / Step 1`（`REQ-09`）：执行 `git fetch origin && git merge --no-edit origin/main`（`Already up to date.`，`HEAD` 为 `c679543a642bbcbbec7e1ae99a30441e9da50dcf`）、本地 macOS `bash scripts/ci.sh` 三后端 `212/212` 全绿、`git push -u origin locus-render-planes-and-subtree-hit-test`、创建 PR #7（`https://github.com/fluxionlab/locus/pull/7`）并等待 GitHub Actions 检查注册与运行；`check (ubuntu-latest)` `SUCCESS`（28s），`check (macos-latest)` 因托管 arm64 容量受限首次 15m 排队取消后执行 `gh run rerun 51071367684 --failed` 继续排队至累计约 24m，随后按用户明确授权与主 agent 取消 Run `51071367684` 后的指令执行 `gh pr merge locus-render-planes-and-subtree-hit-test --merge`（未传 `--delete-branch`）；核实 PR #7 为 `MERGED`（`mergeCommit: 859cd4a856d43fd8a2fce18915e732b307a719d7`）且 `origin/main` 已含合并提交、工作分支保留；已将 `M-04` 标为 `待审` 并在验收记录末尾填写「工作者提案」。
- **对上一轮预期的核对**：待验收者独立判定（工作者不判定自身成果）。
- **本轮预期与预计投入**：无（交由独立验收者在远端 `origin/main` 干净克隆上复验并作终态判定）。
- **偏离说明**：遵循用户明确授权（见上条「用户明确授权 · 主 agent」）：在本地 macOS 全量 `bash scripts/ci.sh` 绿与远端 `check (ubuntu-latest)` `SUCCESS` 的前提下，取消排队超 24 分钟的远端托管 `check (macos-latest)` 后执行 `--merge` 合入；macOS 平台门禁仍由本地 macOS 全量 `bash scripts/ci.sh` 及即将进行的验收者远端 `origin/main` 独立干净克隆复验保障。
- **证据位置**：
  - PR：`https://github.com/fluxionlab/locus/pull/7`（`mergeCommit: 859cd4a856d43fd8a2fce18915e732b307a719d7`，代码检查点 `c679543a642bbcbbec7e1ae99a30441e9da50dcf`）
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-4/summary.md`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-4/git-merge.log`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-4/ci.log`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-4/wire-diff.log`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-4/pr-create.log`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-4/pr-checks.log`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-4/pr-checks-rerun1.log`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-4/pr-checks.json`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-4/macos-check-annotations.json`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-4/pr-merge.log`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-4/pr-view.json`
  - `docs/locus-render-planes-and-subtree-hit-test/evidence/cycle-4/ls-remote.log`
  - `docs/locus-render-planes-and-subtree-hit-test/locus-render-planes-and-subtree-hit-test-acceptance.md`（「工作者提案」段）
- **本轮用量**：无（环境未上报）；付费验证 `0 美元`
- **活动墙钟**：`~27 min`（含 ~25 min 托管 `macos-latest` 队列等待）
- **下一步**：交主 agent 派发 `Cycle 4` 独立验收者在远端 `origin/main` 独立干净克隆上执行终验。

## 派发前 · 主 agent → 验收者（Cycle 4）

- **轮次与角色**：`Cycle 4` 派发前 · 主 agent
- **模型与强度**：派发目标「验收者」使用 Gemini 4 Neon / High（用户指定，`TypeName: "self"`, `Model: "inherit"`）
- **结论**：核对 `M-04 / Step 1` 工作者已按用户明确授权取消托管 `macos-latest` 排队并将 PR #7 合入 `origin/main`（`mergeCommit: 859cd4a856d43fd8a2fce18915e732b307a719d7`，未删分支）、已将 `M-04` 标为 `待审` 且已填写「工作者提案」与 `evidence/cycle-4/`，现派发独立验收者执行 `Cycle 4` 终验（含远端 `origin/main` 独立干净克隆复验）。
- **本轮用量**：无（环境未上报）
- **活动墙钟**：`< 1 min`
- **下一步**：等待 `Cycle 4` 验收者完成终验并给出结论。


## Cycle 4 · 验收者（M-04 / Step 1 · 终验）

- **轮次与角色**：`Cycle 4` · 验收者（`M-04 / Step 1` / 最终核验）
- **模型与强度**：Gemini 4 Neon / High（继承主 agent 指定模型）
- **结论**：`已完成`（`M-04` 由 `待审` 推进至 `已完成`，`milestones: 4/4`，`risks: 5/5`，`requirements_verified` 由 `8` 推进至 `9`，`cycle: 4/4`，`status: 已完成`，`next-step: 无（任务已完成）`；0 实现缺陷，0 验证缺口）。
- **对上一轮预期的核对**：
  1. 推进预期（`M-04 / Step 1` 完成 `REQ-09`：合入最新 `origin/main`、PR 创建、GitHub Actions `ubuntu-latest` 与 `macos-latest` 全绿、`--merge` 合入且不删除分支、`origin/main` 干净克隆复验后 `requirements_verified` `8 -> 9`、`M-04` 与任务状态转为 `已完成`）：**未命中（子条件变更：远端托管 `check (macos-latest)` 排队约 24 min 后经用户明确授权取消；其余全部达成）**（证据：`retro.md`「用户明确授权 · 主 agent」、`gh pr view 7` 为 `MERGED`、`mergeCommit: 859cd4a856d43fd8a2fce18915e732b307a719d7`、`gh pr checks 7` 显示 `ubuntu-latest` `SUCCESS` / `macos-latest` `CANCELLED`、远端 `refs/heads/locus-render-planes-and-subtree-hit-test` 保留、`/tmp/locus-accept-c4` 干净克隆终验全绿）。
  2. 门禁与边界预期（远端 `origin/main` 独立干净克隆运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh` 退出码 `0`、`gh pr view` 为 `MERGED` 且 `ubuntu-latest`/`macos-latest` 全绿、`wire_{types,encode,decode}.mbt` 相对基线零差异）：**未命中（同上：远端托管 `macos-latest` 按用户明确授权取消，本地 macOS 远端 `origin/main` 干净克隆 `ci.sh` 与三后端 `--release --deny-warn` 均 `212/212` 全绿、`wire_*.mbt` 0 字节差异、`.deps/delta` 零改动）**（证据：`/tmp/locus-accept-c4` 独立复验日志、`gh run view 51071367684`）。
  3. 预计投入（工作者本地 `~3 min` + 远端 CI 排队 `~5–20 min`，验收者 `~3–4 min`，付费验证 `0 美元`）：**未命中（远端托管 `macos-latest` 排队 `~25 min` 超出 `20 min` 预计上限，工作者实测 `~27 min`；验收者实测 `~3 min` 与付费验证 `0 美元` 命中）**。
- **本轮写下的预期与预计投入**：无（任务已进入终态 `已完成`，交主 agent 补充终止总结、提交终态记录并执行终态同步）。
- **偏离说明**：遵循用户明确授权（固定约束 5，见 `retro.md`「用户明确授权 · 主 agent」）：在 GitHub Actions `check (ubuntu-latest)` `SUCCESS` 且本地 macOS 全量门禁绿的前提下接受经用户取消托管 `macos-latest` 排队后的 PR #7 合并，并由本验收者在远端 `origin/main` 独立干净克隆（`/tmp/locus-accept-c4`）上于本地 macOS 完整复验 `ensure-deps.sh && ci.sh` 及全 7 包 + `README.mbt.md` 三后端 `--release --deny-warn`，确认零退化且满足全部核心目标与质量标准。
- **同类缺陷台账行**：无新增、复发或关闭缺陷。
- **证据位置**：
  - 设计差异核对：`node prompt/skill/cycle.mjs docs/locus-render-planes-and-subtree-hit-test diff approved-d0`
  - 远端 PR 与合入核验：`https://github.com/fluxionlab/locus/pull/7`（`MERGED`，`mergeCommit: 859cd4a856d43fd8a2fce18915e732b307a719d7`，双父 `97697e997c1a66df702732f28ad4c38770529773` & `c679543a642bbcbbec7e1ae99a30441e9da50dcf`，树哈希 `f75469ed35d44a1e26be16f9c58b6ce5a1067f47`，工作分支 `locus-render-planes-and-subtree-hit-test` 保留）
  - 远端 `origin/main` 独立干净克隆复验：`/tmp/locus-accept-c4`（`bash scripts/ci.sh` `[0/7]`–`[7/7]` 全绿 `212/212` × 3；三后端 `--release --deny-warn` `212/212` × 3；`wire_*.mbt` diff 0 字节；`grep -rn 'test "panic' ./src` 0 命中；`.deps/delta` 零改动；临时克隆已清理）
  - 验收记录：`docs/locus-render-planes-and-subtree-hit-test/locus-render-planes-and-subtree-hit-test-acceptance.md`
  - 设计文档状态头：`docs/locus-render-planes-and-subtree-hit-test/locus-render-planes-and-subtree-hit-test.md`
- **本轮用量**：无（环境未上报）；付费验证 `0 美元`
- **活动墙钟**：`~3 min`
- **下一步**：无（任务已完成，交主 agent 执行终态总结、记录提交与主检出同步）。

## 终止总结 · 主 agent

- **终止状态与原因**：`已完成` — 全部 3 项核心目标（`C-01`–`C-03`）、全部 9 项编号要求（`REQ-01`–`REQ-09`）、全部 5 项风险（`R-00`–`R-04`）与全部 4 个里程碑（`M-01`–`M-04`）均已交付并通过独立验收，PR #7（`https://github.com/fluxionlab/locus/pull/7`）已合入 `origin/main`（`mergeCommit: 859cd4a856d43fd8a2fce18915e732b307a719d7`）并在远端 `origin/main` 独立干净克隆上完成三后端全量终验（`212/212` × 3 + `--release --deny-warn` `212/212` × 3，0 警告，`.deps/delta` 零改动）。
- **立项轮数、圈数与各里程碑最终状态**：
  - 立项轮数：`0` 轮修订（`design-round: 0/3`，`d0` 一次通过）。
  - 执行圈数：`4/4`（`Cycle 1`–`Cycle 4` 全部一次验收通过）。
  - 里程碑最终状态：`M-01` `已完成`（`bceb39127b05`）、`M-02` `已完成`（`34c659a28d91`）、`M-03` `已完成`（`c679543a642b`）、`M-04` `已完成`（PR #7 `859cd4a856d4`）。
- **预期核对的命中情况**：
  - `d0` 独立评审：推进/修订/投入预期 `3/3` 命中。
  - `Cycle 1` 独立验收（`M-01`）：推进、门禁与边界、投入 `3/3` 命中。
  - `Cycle 2` 独立验收（`M-02`）：推进、门禁与边界、投入 `3/3` 命中。
  - `Cycle 3` 独立验收（`M-03`）：推进、门禁与边界、投入 `3/3` 命中。
  - `Cycle 4` 独立验收（`M-04`）：推进/门禁/投入 `0/3` 完全命中（原因单一：远端托管 `check (macos-latest)` 排队约 `25 min` 超出 `20 min` 上限后经用户明确授权取消；其余全部产物、合并拓扑、`ubuntu-latest` CI 与远端 `origin/main` 本地 macOS 独立克隆全量门禁及验收投入 `~3 min` 均达成）。
  - 合计：技术实现与本地门禁阶段（`d0` + `Cycle 1`–`3`）`12/12`（100%）命中；`Cycle 4` 因托管 `macos-latest` 排队与用户授权取消改走本地 macOS 独立克隆全量验收集体记偏离。
- **评审账本统计**（`docs/locus-render-planes-and-subtree-hit-test/locus-render-planes-and-subtree-hit-test-review.md`）：
  - 阻塞问题（`blocking`）：`0`
  - 注意事项（`note`）：`4`（`L-01`–`L-04`，均在 `M-01`/`M-03` 落地并经对抗探针复验）
  - 范围外（`out-of-scope`）：`0`
  - 驳回（`rebutted`）：`0`
  - 转换为风险：`0`
- **再入次数与原因**：`0` 次（`reentries: 0`，无运行期复评或再设计）。
- **实现缺陷、验证缺口与结构性修改**：
  - 实现缺陷数：`0`；验证缺口数：`0`。
  - 逃逸类别分布：A `0` / B `0` / C `0`。
  - 「机制·模块」分布与结构性修改：无缺陷卡片（设计期通过 `committed_plane` 帧锁存、`DIRTY_PLANE` + `ancestor_plane_dirty` 脏态护栏、单/多平面容器脏区精确归因、单一 `visit_node` 引擎与 `build_pruned_adjacency_scoped` 提前从结构上规避多副本漂移与跨平面残影）。
- **进度量完整序列**：`requirements_verified(up): 0, 3, 5, 8, 9`（全程单一连续进度量，无换量）。
- **主干既有缺陷及登记**：无（基线 `97697e997c1a` 三后端 `188/188` 与终态 `origin/main` `859cd4a856d4` 三后端 `212/212` 均零既有失败）。
- **对编号要求的全部取舍、理由与证据位置**：
  - `REQ-01`–`REQ-08`：零放宽或裁剪，100% 按原口径交付并经独立验收通过。
  - `REQ-09`：远端托管 `check (macos-latest)` 排队约 24 分钟后，按用户明确授权（2026-12-22 22:02 +08:00，固定约束 5）取消该排队任务并直接合并 PR #7；跨平台验证由 GitHub Actions `check (ubuntu-latest)`（`SUCCESS`，28s）+ 本地 macOS 远端 `origin/main` 独立干净克隆全量 `bash scripts/ci.sh` 与三后端 `--release --deny-warn`（`212/212` × 3 全绿）共同闭环（证据：`retro.md`「用户明确授权 · 主 agent」与 `evidence/cycle-4/`）。
- **各角色用量合计与实测单位成本**：
  - 付费验证用量：`0 美元`（硬预算上限 `0 美元`）。
  - Token/费用报告：执行环境未自动上报，均记「无（环境未上报）」。
  - 主 agent：立项 `d0`（`~4 min`）+ 8 次派发与终态收口（累计 `~5 min`），合计 `~9 min`。
  - 独立评审：`1` 次（`d0` `~4 min`）；运行期复评次数与圈数之比：`0/4 = 0.0`。
  - 工作者：`4` 步次（`M-01` `~10 min`、`M-02` `~6 min`、`M-03` `~5 min`、`M-04` 本地 `~2 min` + 远端 `macos-latest` 队列等待 `~25 min` = `~27 min`）；本地实现实测单位成本 **`~5.8 min / 步`**（含远端队列总均 `~12.0 min / 步`）。
  - 验收者：`4` 圈（`Cycle 1` `~4 min`、`Cycle 2` `~3 min`、`Cycle 3` `~3 min`、`Cycle 4` `~3 min`，合计 `~13 min`），实测单位成本 **`~3.3 min / 圈`**。
- **人工介入次数**：`1` 次（用户于 `M-04` 询问 CI 耗时并明确授权取消排队超 24 分钟的远端托管 `macos-latest` CI 任务后直接合并 PR #7）。
- **对协议的改进建议**（附本运行证据）：
  1. **托管 macOS runner 长时间排队时的预设超时与本地等价替代口径**：连续两个任务（`locus-wire-view-and-ci-hardening` 与本任务 `evidence/cycle-4/macos-check-annotations.json`）均遭遇 GitHub Actions 免费/托管 `macos-latest` runner 排队 15–25 分钟超时取消；建议后续在 macOS 本地执行环境生成任务时，在 Task「价值判断」中预先明确托管 `macos-latest` 排队阈值（例如 > 15 min 且 `ubuntu-latest` 已绿且本地 macOS 独立克隆全绿时的授权处置），减少人工介入等待。
  2. **沿用独立评审 `note`（`L-01`–`L-04`）直通验收记录与工作者交底**：本任务 `d0` 评审记录的 4 条精准实现边界提醒全部通过验收记录与派发交底传给对应里程碑工作者，使 `M-01`–`M-03` 连续实现零返工、一次验收通过（证据：`locus-render-planes-and-subtree-hit-test-review.md` 与 `Cycle 1`–`3` 验收记录）。
