# locus-scene-graph 验收记录

## 未闭合缺陷

当前里程碑 `M-02` 及全任务均无未闭合缺陷（`0` 项）。

- **Cycle 3 终验结论（`已完成`）**：已在提交 `b0bbdf5d92c45c7cb617a91750a79ba6247ba504`（代码检查点 `4014d50806e3128f962d3794b8effaa30400d5ee`，已与 `origin/main` 同步一致）的干净克隆（`/tmp/locus-scene-graph-c3-accept`）上独立运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`，`native` / `js` / `wasm-gc` 三后端全部 `102/102 passed, 0 failed`、零警告、`.mbti` 零漂移（冷运行 `8053 ms`），`.deps/delta` 零改动；在干净克隆内追加 5 组对抗性边界探针（涵盖重入销毁/作用域释放/重入重绑、`pause_collect_child`、孙节点同 `Splice` 晋升、跨列表同帧迁移、祖先环路解除恢复、1,000 子节点 `RxList` `O(|Δ|)` 插删换重算计数、30 次列表覆盖 `O(1)` 作用域恒定、同作用域父子双创建顺序销毁、10 次槽位复用 ABA 与伪造 `user_tag` 批量攻击、同节点多更新帧锁存、离树 `ShapedTextId` 存续、`-0.0` 基线规范化、非对齐 `Reorder`、批量混合 Patch 波、`QueueScheduler` 卸载后刷清及 8 绑定/8 作用域乱序拆解）在三后端 `28/28` 全绿；`M-02` 已标为 `已完成`，`R-04` 与 `R-05` 已标为 `已退休`，任务状态置为 `已完成`（证据：`docs/locus-scene-graph/evidence/cycle-3/acceptance-c3.txt`）。

## 根因与范围

- **全任务范围与边界核验**：
  - `git diff --stat 056add6..HEAD` 证实全部改动严格限定在 `src/scene/`（12 个文件）与 `docs/locus-scene-graph/`（15 个文件）；根包 `src/moon.pkg`、`src/locus.mbt` 及上游子包 `src/{math,primitive,spatial}/` 零改动；只读上游 `.deps/delta`（`/Users/draco/Work/fluxionlab/delta`）零改动；`src/scene/` 源码 `0` 处 `extern` 关键字；`src/scene/moon.pkg` 仅单向依赖 `fluxionlab/delta/{core,patch,list}` 与 `fluxionlab/locus/{math,primitive,spatial}`（测试额外依赖 `fluxionlab/delta` 与 `moonbitlang/core/math`）。
  - 做法偏离核对：本步无偏离，`src/scene/moon.pkg` 已按 `D-01` 补齐 `patch`/`list` 依赖。
- **全量编号要求、核心目标与风险终审**：
  - **核心目标 1**（`REQ-01`、`REQ-02`、`REQ-03`）：无环 `GenArena` 保留场景树、环路拦截、稳定 `z_index`、祖先链、显式与环境 `@delta.OwnerScope` 自动挂靠、已销毁作用域拒绝分配、双路径 teardown 严格满足 `scene.diagnostics().is_clean() && rt.diagnostics().is_clean()` → **已确立**。
  - **核心目标 2**（`REQ-04`、`REQ-05`、`REQ-06`）：7 类单值闭包响应式绑定（`Atom`/`Computed`/内联闭包/`QueueScheduler`）、`bind_children_list` 全部 5 类 `ListPatch` `O(|Δ|)` 增量维护（移出仅拆卸不销毁，存活兄弟零拆卸零重算）、按 `SceneNodeId` 与防 ABA `user_tag` 单点/批量布局写入及 `ShapedTextId` 确定性 FIFO 退役队列 → **已确立**。
  - **核心目标 3**（`REQ-07`、`REQ-08`、`REQ-09`、`REQ-10`）：`W_self` / `W_children` 双矩阵运动学分裂律、奇异安全求逆与 IME `local_to_world_rect`、零幽灵像素帧锁存、`O(|Δ_scene|)` `flush_frame` 增量级联与 `SpatialIndex`/`DamageTracker` 同步，以及逐符号审计 `src/scene/pkg.generated.mbti` 配合 `downstream_test.mbt` 证实下游并行 `src/input/`（Q-05）与 `src/display_list/`（Q-06）零修改直接消费 → **已确立**。
  - **全部风险**：`R-01`、`R-02`、`R-03`、`R-04`、`R-05`（`5/5`）均已退休；实测进度 `requirements_verified(up) = 10`（完整序列：`0, 3, 5, 10`）；全部里程碑 `M-01`、`M-02`（`2/2`）均为 `已完成`。

## 下一步要达成的结果

- **任务状态**：`已完成`（无剩余实现步）。
- **交付主 agent 收口动作**：按任务文件「运行记录」补充终止总结、提交并 `git push origin main` 同步终态文档记录、向用户报告，随后按「队列接力条款」启动新会话执行 `/Users/draco/Work/fluxionlab/locus/main/prompt/locus.md`。

## 门禁

- **当前应红**：无（全部核心目标、编号要求 `REQ-01`–`REQ-10` 与里程碑 `M-01`–`M-02` 均已验收通过）。
- **完成应绿（已在提交 `b0bbdf5` 干净克隆独立复验通过）**：
  - `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（`native` / `js` / `wasm-gc` 三后端全部 `102/102 passed, 0 failed`、零警告、`.mbti` 零漂移）
  - 范围与同步核查：仅改动 `src/scene/` 与 `docs/locus-scene-graph/`；源码 `0` 处 `extern`；`.deps/delta` 零改动；`origin/main == b0bbdf5`。
- **不得退化**：全仓 `102` 项测试（含基线 `79` 项 + `src/scene/` `23` 项）在 `native` / `js` / `wasm-gc` 三后端全部保持 100% 通过且零警告。

## 工作者提案

（任务已于 Cycle 3 终验通过并置为 `已完成`，无后续工作者提案。）
