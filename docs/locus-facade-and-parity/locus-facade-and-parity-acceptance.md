# locus-facade-and-parity 验收记录

## 未闭合缺陷

无（`M-01`、`M-02` 均已通过干净克隆独立验收并标为 `已完成`，全部 5 条风险 `R-01`–`R-05` 均已退休，全部 3 条核心目标与 `REQ-01`–`REQ-08` 终验全绿，无未闭合实现缺陷或验证缺口）。

## 根因与范围

无（基线 `c1691d3`、检查点 `cf7cf46` 与终验提交 `1278b55` 在 `native` / `js` / `wasm-gc` 三后端 debug 与 `--release --deny-warn` 下全部 `165/165` 零警告通过，其中六大子包 `149/149` 既有单测零改动零回归，根包 `16/16` 覆盖 5 项门面单测、4 组 `README.mbt.md` doctest、2 项 Desktop E2E、4 项 Canvas E2E 与 1 项 2,048 轮 Perceus 零泄漏压力测试；独立预清理探针证实 `OwnerScope::dispose()` 在 `scene.dispose()`/`router.dispose()` 之前即 100% 释放全部节点、响应式绑定与监听/捕获，且 4 组独立负向变异探针均在运行时精准捕获回归；证据：`docs/locus-facade-and-parity/evidence/cycle-2/acceptance-verification.txt`）。

## 下一步要达成的结果

- **终验状态**：`已完成`（`milestones: 2/2`、`risks: 5/5`、`progress: requirements_verified(up): 0, 3, 8`、`cycle: 2/2`、`reentries: 0`）。
- **已验证闭环清单**：
  1. **契约 1（核心目标 1：`REQ-01`、`REQ-02`、`REQ-03`）**：`src/pkg.generated.mbti` 完整导出六大子包 66 类型 + 12 函数 + 6 `WIRE_*` 常量 + 7 根包自有函数（共 91 个公开符号），0 漏导、0 私有槽位泄漏；`README.mbt.md` 经 `src/README.mbt.md -> ../README.mbt.md` 真实执行全部 4 组 `mbt check` doctest，三后端 `--deny-warn` 全绿。
  2. **契约 2（核心目标 2：`REQ-04`、`REQ-05`）**：`src/desktop_e2e_test.mbt`（2 项）与 `src/canvas_e2e_test.mbt`（4 项，含 `L-01` 显式 `QuadTo`/`CubicTo` 贝塞尔曲线）仅通过 `@locus`/`@delta` 在三后端 debug 与 `--release --deny-warn` 全绿，三重诊断归零。
  3. **契约 3（核心目标 3：`REQ-06`、`REQ-07`、`REQ-08`）**：`src/parity_stress_test.mbt` 2,048 轮确定性随机压力测试在三后端 debug 与 `--release --deny-warn` 全绿（干净克隆全套 `ci.sh` + 3 后端 `--release` 合计 `13 s`），三重诊断归零；全仓 `0` 处 `extern`，根测试与 `README.mbt.md` `0` 处子包直连别名，`.deps/delta` 零改动，`git diff --name-only c1691d3..HEAD` 严格在允许边界内，代码与文档检查点同步 `origin/main`（`1278b55`）。
- **后续动作**：无待实现步骤；交主 agent 在 `retro.md` 补充终态总结、提交并推送终态验收文档同步 `origin main`、向用户报告并执行队列接力。

## 门禁

- **当前应红**：无（任务已全部完成）。
- **完成应绿 / 不得退化**（均已在干净克隆 `1278b55` 独立复验通过）：
  - `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（退出 0，`native` / `js` / `wasm-gc` 全部 `165/165 passed, 0 failed`，耗时 `5 s`）
  - 三后端全包 `--release --deny-warn`（`D-06`，覆盖全部 7 个包 + `README.mbt.md`）：
    - `native --release --deny-warn`：`165/165 passed, 0 failed`（`7 s`）
    - `js --release --deny-warn`：`165/165 passed, 0 failed`（`1 s`）
    - `wasm-gc --release --deny-warn`：`165/165 passed, 0 failed`（`<1 s`）
  - `grep -rnE '@(math|primitive|spatial|scene|input|display_list)\.' src/locus_test.mbt src/desktop_e2e_test.mbt src/canvas_e2e_test.mbt src/parity_stress_test.mbt README.mbt.md`（输出为空）
  - `grep -rnE '\bextern\b' src/`（输出为空）
  - `git -C .deps/delta diff --exit-code`（退出 0）
  - `test "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)"`（代码检查点 `1278b55` 已同步；主 agent 终态文档提交后须再次 `git push origin main` 保持一致）

## 工作者提案

（`M-02 / Step 1` 工作者提案已于 `Cycle 2` 独立验收核定通过，任务状态已置为 `已完成`。）
