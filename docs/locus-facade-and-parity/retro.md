# locus-facade-and-parity 运行记录

本任务属于队列 `/Users/draco/Work/fluxionlab/locus/main/prompt/locus.md`。主 agent 在任何终止出口（状态头 status 为 已完成、停止尝试、不可实现 或 协议失败）向用户报告之后，使用 `/Users/draco/Work/fluxionlab/locus/main/prompt/skill/new-antigravity-session.md` 中的方法启动一个新的 chat（执行 `bash /Users/draco/Work/fluxionlab/locus/main/prompt/skill/new_antigravity_session.sh -w /Users/draco/Work/fluxionlab/locus/main --model gemini-4-neon-high "Please execute /Users/draco/Work/fluxionlab/locus/main/prompt/locus.md"`），只要启动并确认输出 conversationId 就可以结束，不要自己执行队列文档。主会话中断后恢复的主 agent 到终态时同样执行本条。

- 生成印记：`generated-by: orchestrated-task | template-sha256: 3fd969da1032 | generated-at: 2026-12-12`
- 执行环境说明：Antigravity（主 agent、独立评审、工作者、验收者均运行于 `Gemini 4 Neon / High`；子角色经原生 `invoke_subagent(TypeName="self", Model="inherit")` 隔离启动，续用与双工问答经 `send_message` 执行；执行环境不自动报告 token/费用，用量字段统一记「无」）。

## 立项 d0 — 主 agent

- **轮次与角色**：立项 `d0` / 主 agent
- **模型与强度**：Gemini 4 Neon / High
- **结论**：生成任务文件 `docs/locus-facade-and-parity/locus-facade-and-parity-task.md`（A 类，3 条核心目标、8 项编号要求 `REQ-01`–`REQ-08`），完成设计文档 `docs/locus-facade-and-parity/locus-facade-and-parity.md`（七部分完整，6 条决定 `D-01`–`D-06`，5 条风险 `R-01`–`R-05` 中 2 条立项期义务已通过全符号审计、`pub using` 隔离实验与干净克隆 `bash scripts/ci.sh` + 三后端 `--release --deny-warn` 实测退休，2 个里程碑 `M-01`/`M-02`，`C = 2`）并用 `cycle.mjs` 初始化状态头，准备派发首次立项独立评审。
- **上一轮预期核对**：无（首次立项）。
- **本轮预期与预计投入**：
  1. 独立评审在核验 `D-01`–`D-06`、三份验收契约、基线切片证据与 `M-01`–`M-02` 计划后，给出明确账本结论（预计评审墙钟 `~2–3 min`）。
- **做法偏离**：无。
- **证据位置**：`docs/locus-facade-and-parity/evidence/d0/baseline-env.txt`、`docs/locus-facade-and-parity/evidence/d0/pub-using-exp.txt`、`docs/locus-facade-and-parity/evidence/d0/clean-clone-baseline-ci.txt`、`docs/locus-facade-and-parity/locus-facade-and-parity.md`。
- **本轮用量**：无
- **活动墙钟**：~5 min
- **下一步**：派发独立评审（首次立项的评审）。


## 立项 d0 评审 — 独立评审

- **轮次与角色**：立项 `d0` 评审 / 独立评审（首次立项的评审）
- **模型与强度**：Gemini 4 Neon / High
- **结论**：`通过`（4 项评审条件全部满足；0 项阻塞问题，记入 `3` 项非阻塞注意事项 `L-01`–`L-03`；状态头已更新为 `status: 实现中`、`next-step: M-01 / Step 1`）
- **上一轮预期核对**：
  1. 独立评审核验 `D-01`–`D-06`、三份验收契约、基线切片证据与 `M-01`–`M-02` 计划并给出明确账本结论：**命中**（证据：`docs/locus-facade-and-parity/locus-facade-and-parity-review.md`）。
  2. 预计投入 `~2–3 min`：**命中**（实际活动墙钟 `~2.5 min`）。
- **本轮预期与预计投入**：
  1. `M-01 / Step 1` 交付统一根门面（`src/moon.pkg`、`src/facade.mbt`、`src/pkg.generated.mbti` 91 个公开符号 0 私有槽位泄漏）、`src/locus_test.mbt` 与 `4` 组 `README.mbt.md` 可执行 doctest，经干净克隆独立验收后 `M-01` 标 `已完成`、`R-03` 退休、`requirements_verified(up)` 由 `0` 增至 `3`。
  2. 干净克隆上 `bash scripts/ci.sh` 与 `D-06` 三后端全包 `--release --deny-warn` 均 100% 零警告通过，保持 `0` 处 `extern`、`.deps/delta` 零改动且 `HEAD == origin/main`。
  3. 预计投入：工作者 `M-01 / Step 1` `~5–8 min`，独立验收者 `Cycle 1` `~3–4 min`（付费验证 `0 美元`）。
- **做法偏离**：无。
- **证据位置**：`docs/locus-facade-and-parity/locus-facade-and-parity-review.md`、`docs/locus-facade-and-parity/locus-facade-and-parity-acceptance.md`、`docs/locus-facade-and-parity/locus-facade-and-parity.md`（并独立复核全部 6 份 `src/*/pkg.generated.mbti`、`.deps/delta/src/{moon.pkg,facade.mbt}`、`src/display_list/wire_encode.mbt`、前序任务 `retro.md` 及现场执行 `bash scripts/ci.sh` 150/150 全绿）。
- **本轮用量**：无
- **活动墙钟**：~2.5 min
- **下一步**：派发工作者执行 `M-01 / Step 1`。

## Cycle 1 派发（M-01 / Step 1 工作者）— 主 agent

- **轮次与角色**：`Cycle 1` 派发 / 主 agent
- **模型与强度**：Gemini 4 Neon / High（派发工作者：Gemini 4 Neon / High，Antigravity `invoke_subagent(TypeName="self", Model="inherit")`）
- **结论**：核对 `d0` 独立评审结论为 `通过`（`0` 阻塞项、`3` 条非阻塞注意事项 `L-01`–`L-03`），状态头（`status: 实现中`、`current-milestone: M-01`、`next-step: M-01 / Step 1`）与验收记录一致，正式派发工作者执行 `M-01 / Step 1`。
- **上一轮预期核对**：`d0` 独立评审预期（核验 `D-01`–`D-06`、契约、切片证据与计划后给出明确账本结论）→ **命中**（`d0` 一次通过，`0` 阻塞项，证据：`docs/locus-facade-and-parity/locus-facade-and-parity-review.md`）。
- **本轮预期与预计投入**：遵循 `d0` 独立评审写入验收记录的 Cycle 1 预期（工作者 `~5–8 min`，验收者 `~3–4 min`）。
- **做法偏离**：无。
- **证据位置**：`docs/locus-facade-and-parity/locus-facade-and-parity-review.md`、`docs/locus-facade-and-parity/locus-facade-and-parity-acceptance.md`。
- **本轮用量**：无
- **活动墙钟**：<1 min
- **下一步**：等待 `M-01 / Step 1` 工作者完成实现、自查、检查点提交（同步 `origin main`）与「工作者提案」。

## Cycle 1 工作（M-01 / Step 1）— 工作者

- **轮次与角色**：`Cycle 1` 工作（`M-01 / Step 1`） / 工作者
- **模型与强度**：Gemini 4 Neon / High
- **结论**：完成 `M-01 / Step 1` 全部实现、自查与全量门禁，将 `M-01` 标为 `待审`（不标 `已完成`），提交代码检查点 `0fc92a30379210d38434c67899af03af87d5de76` 及文档/证据提交并推送 `origin main`，交独立验收者判定。
- **上一轮预期核对**：工作者不判定自身成果，交 `Cycle 1` 独立验收者逐条核对。
- **本轮预期与预计投入**：遵循验收记录中 `Cycle 1` 预期（独立验收者在干净克隆上复验 `M-01` 全部契约，预计墙钟 `~3–4 min`）。
- **做法偏离**：无（额外发现原仓库因缺少 `src/README.mbt.md -> ../README.mbt.md` 软链导致 `moon test ... README.mbt.md` 静默跳过根目录 doctest，已参照 `.deps/delta/src/README.mbt.md` 补齐软链，使 `scripts/ci.sh` 与三后端 `--release` 门禁真实覆盖全部 4 组 `README.mbt.md` doctest）。
- **证据位置**：代码检查点 `0fc92a30379210d38434c67899af03af87d5de76`、`docs/locus-facade-and-parity/evidence/cycle-1/mbti-symbol-audit.txt`、`docs/locus-facade-and-parity/evidence/cycle-1/negative-self-check.txt`、`docs/locus-facade-and-parity/evidence/cycle-1/gates.txt`、`docs/locus-facade-and-parity/locus-facade-and-parity-acceptance.md`（「工作者提案」段）。
- **本轮用量**：无
- **活动墙钟**：~5 min
- **下一步**：交独立验收者执行 `Cycle 1` 干净克隆独立验收。

## Cycle 1 派发（验收者）— 主 agent

- **轮次与角色**：`Cycle 1` 验收派发 / 主 agent
- **模型与强度**：Gemini 4 Neon / High（派发验收者：Gemini 4 Neon / High，Antigravity `invoke_subagent(TypeName="self", Model="inherit")`）
- **结论**：核对 `M-01 / Step 1` 工作者已留下检查点提交（`0fc92a3` + `cf7cf46`，`HEAD == origin/main`）与「工作者提案」并将 `M-01` 标为 `待审`，新起独立验收者执行 `Cycle 1` 干净克隆独立复验。
- **上一轮预期核对**：无（待 `Cycle 1` 独立验收者逐条核对 Cycle 1 预期）。
- **本轮预期与预计投入**：遵循验收记录 Cycle 1 预期（验收者 `~3–4 min`）。
- **做法偏离**：无。
- **证据位置**：`docs/locus-facade-and-parity/locus-facade-and-parity-acceptance.md`、`docs/locus-facade-and-parity/evidence/cycle-1/`。
- **本轮用量**：无
- **活动墙钟**：<1 min
- **下一步**：等待 `Cycle 1` 独立验收者返回结论。

## Cycle 1 验收（M-01）— 验收者

- **轮次与角色**：`Cycle 1` 验收 / 验收者
- **模型与强度**：Gemini 4 Neon / High
- **结论**：`接受`（`M-01` 标为 `已完成`，`R-03` 标为 `已退休`，`milestones: 1/2`，`risks: 3/5`，`progress: requirements_verified(up): 0, 3`，`cycle: 1/2`，`current-milestone: M-02`，`next-step: M-02 / Step 1`）
- **上一轮预期核对**：
  1. 推进预期（`M-01 / Step 1` 交付统一根门面、`src/pkg.generated.mbti`、`src/locus_test.mbt` 与 4 组 `README.mbt.md` 可执行 doctest，在干净克隆上一次通过 `M-01` 验收，`requirements_verified(up)` 由 `0` 增至 `3`，`R-03` 退休）：**命中**（证据：`docs/locus-facade-and-parity/evidence/cycle-1/acceptance-verification.txt`）。
  2. 门禁预期（干净克隆上 `bash scripts/ci.sh` 与 `D-06` 三后端全包 `--release --deny-warn` 均 100% 零警告通过，`src/` `0` 处 `extern`，`.deps/delta` 零改动，`HEAD == origin/main`）：**命中**（干净克隆 `cf7cf46` 上 `ci.sh` 与三后端 `--release --deny-warn` 全部 `158/158 passed, 0 failed`，总耗时 `12 s`；独立负向探针 A/B 均按预期变红）。
  3. 预计投入（工作者 `~5–8 min`、验收者 `~3–4 min`、付费 `$0`）：**命中**（工作者 `~5 min`、验收者 `~3 min`、付费 `$0`）。
  4. 工作者额外补齐 `src/README.mbt.md -> ../README.mbt.md` 软链核对：独立验证证实该相对软链在干净克隆有效且使 4 组 doctest 真实执行一次（既不跳过也不重复），符合 `REQ-03` 与 `REQ-07`。
- **本轮预期与预计投入**：
  1. 推进预期：`M-02 / Step 1` 交付 `src/desktop_e2e_test.mbt`、`src/canvas_e2e_test.mbt` 与 `src/parity_stress_test.mbt`（`>= 2,000` 轮），在干净克隆上一次性通过全部 3 份契约与终验核查，`requirements_verified(up)` 由 `3` 推进至 `8`，`R-04`、`R-05` 退休，状态达到 `已完成`。
  2. 门禁预期：干净克隆上 `bash scripts/ci.sh` 与 `D-06` 三后端全包 `--release --deny-warn` 均 100% 零警告通过，三重诊断严格归零，`0` 处 `extern`，`.deps/delta` 零改动，且 `HEAD == origin/main`。
  3. 预计投入：工作者 `M-02 / Step 1` `~6–10 min`，验收者 `Cycle 2` `~3–5 min`（付费验证 `0 美元`）。
- **做法偏离**：`M-02` 沿用与 `M-01` 相同的统一进度量 `requirements_verified(up)`（设计 §6 定义），因此切里程碑至 `M-02` 时使用 `progress append 3` 保持同口径连续序列 `0, 3`，未调用 `progress redefine` 制造同口径分界线；同一目标（使剩余工作与里程碑推进可见）完全满足。
- **证据位置**：`docs/locus-facade-and-parity/evidence/cycle-1/acceptance-verification.txt`、`docs/locus-facade-and-parity/locus-facade-and-parity-acceptance.md`、`docs/locus-facade-and-parity/locus-facade-and-parity.md`。
- **本轮用量**：无
- **活动墙钟**：~3 min
- **下一步**：派发新工作者执行 `M-02 / Step 1`。

## Cycle 2 派发（M-02 / Step 1 工作者）— 主 agent

- **轮次与角色**：`Cycle 2` 派发 / 主 agent
- **模型与强度**：Gemini 4 Neon / High（派发新工作者：Gemini 4 Neon / High，Antigravity `invoke_subagent(TypeName="self", Model="inherit")`）
- **结论**：核对 `Cycle 1` 独立验收结论为 `接受`（`M-01` `已完成`、`R-03` `已退休`、`milestones: 1/2`、`risks: 3/5`、`progress: requirements_verified(up): 0, 3`、`cycle: 1/2`、`next-step: M-02 / Step 1`），确认状态头与验收记录一致，新起工作者执行 `M-02 / Step 1`。
- **上一轮预期核对**：`Cycle 1` 独立验收已完成核对（推进预期、门禁预期与预计投入全部命中，证据：`docs/locus-facade-and-parity/evidence/cycle-1/acceptance-verification.txt`）。
- **本轮预期与预计投入**：遵循验收记录 Cycle 2 预期（工作者 `~6–10 min`，验收者 `~3–5 min`）。
- **做法偏离**：无。
- **证据位置**：`docs/locus-facade-and-parity/locus-facade-and-parity-acceptance.md`。
- **本轮用量**：无
- **活动墙钟**：<1 min
- **下一步**：等待 `M-02 / Step 1` 工作者完成端到端集成测试与 2,048 轮 Perceus 压力测试、自查、检查点提交（同步 `origin main`）与「工作者提案」。

## Cycle 2 工作（M-02 / Step 1）— 工作者

- **轮次与角色**：`Cycle 2` 工作（`M-02 / Step 1`） / 工作者
- **模型与强度**：Gemini 4 Neon / High
- **结论**：完成 `M-02 / Step 1` 全部三大端到端集成测试与 2,048 轮 Perceus 零泄漏三后端压力测试（`src/desktop_e2e_test.mbt`、`src/canvas_e2e_test.mbt`、`src/parity_stress_test.mbt`），通过 3 组负向变异自查与全量三后端 debug + `--release --deny-warn` 门禁（全部 `165/165 passed, 0 failed` 零警告），将 `M-02` 标为 `待审`（不标 `已完成`），提交代码检查点 `f0debbab720e686ff7d9f9ab35eb7a16e1c70514` 与文档/证据提交并推送 `origin main`，交独立验收者判定。
- **上一轮预期核对**：工作者不判定自身成果，交 `Cycle 2` 独立验收者逐条核对。
- **本轮预期与预计投入**：遵循验收记录中 `Cycle 2` 预期（独立验收者在干净克隆上复验全部 3 份契约与终验核查，预计墙钟 `~3–5 min`）。
- **做法偏离**：无。
- **证据位置**：代码检查点 `f0debbab720e686ff7d9f9ab35eb7a16e1c70514`、`docs/locus-facade-and-parity/evidence/cycle-2/negative-self-check.txt`、`docs/locus-facade-and-parity/evidence/cycle-2/gates.txt`、`docs/locus-facade-and-parity/locus-facade-and-parity-acceptance.md`（「工作者提案」段）。
- **本轮用量**：无
- **活动墙钟**：~7 min
- **下一步**：交独立验收者执行 `Cycle 2` 干净克隆独立终验。
