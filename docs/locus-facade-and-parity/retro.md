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

## Cycle 2 派发（验收者）— 主 agent

- **轮次与角色**：`Cycle 2` 验收派发 / 主 agent
- **模型与强度**：Gemini 4 Neon / High（派发验收者：Gemini 4 Neon / High，Antigravity `invoke_subagent(TypeName="self", Model="inherit")`）
- **结论**：核对 `M-02 / Step 1` 工作者已留下检查点提交（`f0debba` + `1278b55`，`HEAD == origin/main`）与「工作者提案」并将 `M-02` 标为 `待审`，新起独立验收者执行 `Cycle 2` 干净克隆独立复验与全量终验。
- **上一轮预期核对**：无（待 `Cycle 2` 独立验收者逐条核对 Cycle 2 预期）。
- **本轮预期与预计投入**：遵循验收记录 Cycle 2 预期（验收者 `~3–5 min`）。
- **做法偏离**：无。
- **证据位置**：`docs/locus-facade-and-parity/locus-facade-and-parity-acceptance.md`、`docs/locus-facade-and-parity/evidence/cycle-2/`。
- **本轮用量**：无
- **活动墙钟**：<1 min
- **下一步**：等待 `Cycle 2` 独立验收者返回结论。


## Cycle 2 验收（M-02 与终验）— 验收者

- **轮次与角色**：`Cycle 2` 验收（`M-02` 与终验） / 验收者
- **模型与强度**：Gemini 4 Neon / High
- **结论**：`已完成`（`M-02` 标为 `已完成`，`R-04`、`R-05` 标为 `已退休`，`milestones: 2/2`，`risks: 5/5`，`progress: requirements_verified(up): 0, 3, 8`，`cycle: 2/2`，`next-step: 已完成`，`status: 已完成`）
- **上一轮预期核对**：
  1. 推进预期（`M-02 / Step 1` 交付 `src/desktop_e2e_test.mbt`、`src/canvas_e2e_test.mbt` 与 `src/parity_stress_test.mbt`（`>= 2,000` 轮），在干净克隆上通过全部 3 份契约与终验核查，`requirements_verified(up)` 由 `3` 推进至 `8`，`R-04`、`R-05` 退休，状态达到 `已完成`）：**命中**（证据：`docs/locus-facade-and-parity/evidence/cycle-2/acceptance-verification.txt`）。
  2. 门禁预期（干净克隆上 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 与 `D-06` 三后端全包 `--release --deny-warn` 均 100% 零警告通过，三重诊断全部严格归零，全仓 `0` 处 `extern`，`.deps/delta` 零改动，且 `HEAD == origin/main`）：**命中**（干净克隆 `1278b55` 上 `ci.sh` 与三后端 `--release --deny-warn` 全部 `165/165 passed, 0 failed` 零警告，总耗时 `13 s`；`src/pkg.generated.mbti` 91/91 符号 0 私有槽位泄漏；`0` 处 `extern`；`0` 处子包直连别名；`.deps/delta` 干净；`HEAD == origin/main == 1278b55`；独立预清理探针与 4 组运行时负向变异探针均按预期结果通过）。
  3. 预计投入（工作者 `~6–10 min`、验收者 `~3–5 min`、付费 `$0`）：**命中**（工作者 `~7 min`、验收者 `~5 min`、付费 `$0`）。
  4. 做法偏离核对：工作者 `Cycle 2` 无偏离；`Cycle 1` 验收者沿用同口径 `requirements_verified(up)` 未拆分序列之偏离仍满足进度可见性目的，本圈延续为 `0, 3, 8`。
- **本轮预期与预计投入**：无（任务已达终态 `已完成`，交主 agent 完成终态总结、文档提交推送与队列接力）。
- **做法偏离**：无。
- **证据位置**：`docs/locus-facade-and-parity/evidence/cycle-2/acceptance-verification.txt`、`docs/locus-facade-and-parity/locus-facade-and-parity-acceptance.md`、`docs/locus-facade-and-parity/locus-facade-and-parity.md`。
- **本轮用量**：无
- **活动墙钟**：~5 min
- **下一步**：交主 agent 补充 `retro.md` 终态总结、提交并推送终态验收记录至 `origin main`、向用户报告并执行队列接力。

## 任务终止总结（主 agent）

- **终止状态与原因**：**`已完成`**。全部 3 条核心目标验收契约、8 项编号要求（`REQ-01`–`REQ-08`）、5 项风险（`R-01`–`R-05`）与 2 个里程碑（`M-01`、`M-02`）均经独立验收者在干净克隆上一次全量终验通过；根包统一正交门面 `src/facade.mbt`（全量重导出六大子包 `66` 类型 + `12` 函数 + `6` `WIRE_*` 常量，叠加 `7` 个根包自有便捷入口共 `91` 个公开符号，`0` 私有槽位结构泄漏）、`src/pkg.generated.mbti`、4 组 `README.mbt.md` 可执行 doctest（补齐 `src/README.mbt.md -> ../README.mbt.md` 软链使门禁真实执行）、链路 1 Desktop 120Hz VSync 端到端测试（`src/desktop_e2e_test.mbt`）、链路 2 Web & Mobile 自由矢量画布端到端测试（`src/canvas_e2e_test.mbt`）及 2,048 轮 Perceus 零泄漏三后端确定性压力门禁（`src/parity_stress_test.mbt`）全部交付（代码检查点 `0fc92a3`、`f0debba`）；Cycle 2 独立验收者在干净克隆 `1278b55` 上执行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 与 `D-06` 三后端全包 `--release --deny-warn`（耗时 `13 s`），`native` / `js` / `wasm-gc` 三后端全部 **`165/165 passed, 0 failed`**（6 子包 `149/149` 零回归 + 根包 `16/16`）、零编译警告、`.mbti` 零漂移、根包测试与 `README.mbt.md` `0` 处子包直连别名、全仓 `src/` `0` 处 `extern`、`.deps/delta` 零改动，独立预清理零泄漏探针与 4 组运行时负向变异探针均按预期通过。
- **立项轮数、圈数与各里程碑最终状态**：
  - 立项轮数：`0` 次修订（`design-round: 0/3`；`d0` 独立评审一次通过）。
  - 执行圈数：`2/2`（精确命中初始估算 `C = 2`）。
  - 里程碑最终状态：`M-01` `已完成`（Cycle 1）、`M-02` `已完成`（Cycle 2）；总计 `2/2`。
  - 风险最终状态：`R-01`–`R-05` 全部 `已退休`（`5/5`）。
- **预期核对的命中情况**：
  - `d0` 独立评审：`1/1` 命中。
  - `Cycle 1` 独立验收（`M-01`）：推进 `1/1`、门禁 `1/1`、投入 `1/1` 全部命中（`3/3`）。
  - `Cycle 2` 独立验收（`M-02` 与终验）：推进 `1/1`、门禁 `1/1`、投入 `1/1` 全部命中（`3/3`）。
  - 合计：全部 `7/7` 项预期 100% 命中。
- **评审账本统计**（`docs/locus-facade-and-parity/locus-facade-and-parity-review.md`）：
  - 阻塞问题（`blocking`）：`0`
  - 注意事项（`note`）：`3`（`L-01`–`L-03`，实现与验收均已采纳覆盖）
  - 范围外（`out-of-scope`）：`0`
  - 驳回（`rebutted`）：`0`
  - 转换为风险：`0`
- **再入次数与原因**：`0` 次（`reentries: 0`，无运行期复评或再设计）。
- **实现缺陷、验证缺口与结构性修改**：
  - 实现缺陷数：`0`；验证缺口数：`0`。
  - 逃逸类别分布：A `0` / B `0` / C `0`。
  - 「机制·模块」分布与结构性修改：无缺陷卡片（另于 `M-01` 负向自查阶段提前捕获并根治了原仓库缺失 `src/README.mbt.md -> ../README.mbt.md` 软链导致 `moon test ... README.mbt.md` 静默跳过根目录 doctest 的配置接线隐患，使 4 组 `README.mbt.md` doctest 真实进入三后端门禁）。
- **进度量完整序列**：`requirements_verified(up): 0, 3, 8`（全程连续单一进度量，无换量）。
- **主干既有缺陷及登记**：无（基线 `c1691d3` 三后端 `150/150` 与终态 `165/165` 均零既有失败）。
- **对编号要求的全部取舍**：无放宽或裁剪（`REQ-01`–`REQ-08` 100% 按原口径确立，未启用任何降级分支；基于 `d0` 工具链实测，将 `--release` 门禁路径参数由 `moon 0.1.20261207` 不支持的 `./src/...` 规范化为与 `scripts/ci.sh` 完全同构的全包枚举 `${PKGS[@]} README.mbt.md` 并附加 `--deny-warn`，100% 覆盖仓库全部 7 个包与 `README.mbt.md`，证据见 `docs/locus-facade-and-parity/evidence/d0/pub-using-exp.txt`）。
- **各角色用量合计与实测单位成本**：
  - 付费验证用量：`0 美元`（硬预算上限 `0 美元`）。
  - Token/费用报告：执行环境不自动报告，均记「无」。
  - 主 agent：立项 `d0`（`~5 min`）+ 4 次派发与终态收口（累计 `~2 min`），合计 `~7 min`。
  - 独立评审：`1` 次（`d0` `~3 min`）；运行期复评次数与圈数之比 `0/2 = 0.0`。
  - 工作者：`2` 步次（`M-01 / Step 1` `~5 min`、`M-02 / Step 1` `~7 min`，合计 `~12 min`），实测单位成本 **`~6.0 min / 步`**。
  - 验收者：`2` 圈（`Cycle 1` `~3 min`、`Cycle 2` `~5 min`，合计 `~8 min`），实测单位成本 **`~4.0 min / 圈`**（含干净克隆 `DELTA_DIR=... bash scripts/ci.sh` + 三后端 `--release --deny-warn` `12–13 s` 与多组独立对抗探针验证）。
- **人工介入次数**：`0` 次（全程无人值守完成）。
- **对协议的改进建议**（附本运行证据）：
  1. **MoonBit `source = "src"` 仓库的 `README.mbt.md` doctest 必须配套 `src/README.mbt.md -> ../README.mbt.md` 软链并在 CI 校验 doctest 计数非零**：本任务 `M-01` 工作者在负向自查时发现原仓库因缺少该软链导致 `moon test ... README.mbt.md` 静默跳过根目录 doctest（证据：`docs/locus-facade-and-parity/evidence/cycle-1/negative-self-check.txt`）；把「篡改 doctest 必须变红」作为立项或 CI 的标准负向验证可从源头消除静默跳过。
  2. **任务队列中涉及工具链命令的验收约束建议在生成前实测 CLI 语法**：`Q-07` 原文中的 `./src/...` 在 `moon 0.1.20261207` 中直接报错，本任务通过 `d0` 最小实验提前查明并收敛到与 `scripts/ci.sh` 同构的 `${PKGS[@]} README.mbt.md` 权威命令，避免了实现期返工与复评开销（证据：`docs/locus-facade-and-parity/evidence/d0/pub-using-exp.txt`）。
  3. **跨子包压力测试验收加入「预 `dispose()` 诊断检查」对抗探针价值显著**：Cycle 2 独立验收在 `router.dispose()`/`scene.dispose()` 之前额外注入诊断归零断言（`Probe 1`），直接排除「终态手动 `dispose()` 掩盖运行期 `OwnerScope` 泄漏」的假阳风险（证据：`docs/locus-facade-and-parity/evidence/cycle-2/acceptance-verification.txt`）。
