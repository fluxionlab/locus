# locus-scene-graph 验收记录

## 未闭合缺陷

无（首次立项评审已通过，尚未进入实现圈）。

## 根因与范围

无（基线 `056add67a450c6556d4d44cabad29af847616d4e` 三后端 `79/79` 通过，`.deps/delta` 零改动）。

## 下一步要达成的结果

- **目标步**：`M-01 / Step 1`（里程碑 `M-01`：竖切片——无环保留场景树、双矩阵运动学、`O(|Δ_scene|)` 帧锁存 `flush_frame` 与节点 `OwnerScope` 生命周期；对应 `REQ-01`、`REQ-02`、`REQ-03`（节点作用域生命周期与 `RetainedDiagnostics` 骨架）、`REQ-07`、`REQ-08`、`REQ-09`，并退休 `R-03`）。
- **要成立的不变量**：
  1. **范围与单向依赖边界（`REQ-01`）**：新增独立子包 `src/scene/`（包路径 `fluxionlab/locus/scene`），仅依赖 `fluxionlab/delta`（含 `core`/`patch`/`list`）、`fluxionlab/locus/math`、`fluxionlab/locus/primitive` 与 `fluxionlab/locus/spatial`；100% 纯 MoonBit（源码零 `extern`）；不改动 `src/math/`、`src/primitive/`、`src/spatial/`、根包 `src/moon.pkg`/`src/locus.mbt` 及 `.deps/delta`。
  2. **无环保留场景树与稳定层叠序（`REQ-02`、`D-02`、`D-04`）**：`SceneGraph` 依托 `GenArena` 仅以 `#valtype` `SceneNodeId` 维护父子关系（零对象强引用环），预置不可移除/不可 reparent 的 `root` 哨兵；`append_child` / `insert_child` / `reparent` 完整拦截自身成环、祖先成环与挂载 `root` 并保持原树零改动；`remove_node` 递归卸载子树；`children_in_paint_order` 按 `z_index : Int32` 升序且同 `z_index` 严格保持稳定插入序；`ancestors`（自底向上不含自身）与 `path_from_root`（自顶向下含自身）语义精确。
  3. **节点 `OwnerScope` 生命周期与诊断骨架（`REQ-03` 节点部分、`D-02`、`D-03`）**：未显式传 `scope?` 时自动挂靠 `rt.current_scope()`；显式传入 `!scope.is_alive()` 时拒绝分配返回 `SceneNodeId::none()` 且零存活计数/零 `@delta` 资源污染；手动提前 `remove_node` 与外层 `OwnerScope::dispose()` 双路径均幂等释放节点与子作用域并严格满足 `scene.diagnostics().is_clean() && rt.diagnostics().is_clean()`。
  4. **双矩阵运动学分裂律与奇异安全坐标换算（`REQ-07`、`D-07`）**：`W_self(N)` 与 `W_children(N) = W_self(N) * Translate(-scroll.x, -scroll.y)` 严格分离，滚动容器滚动时自身背景/圆角边框/阴影与 `self_clip_world_aabb` 纹丝不动且不发自身假脏区，而子节点世界坐标与桌面 IME `local_to_world_rect` 精确平移；`world_to_local_point` 在奇异矩阵下返回 `None`（零 `NaN`/`Infinity`）；脏态未提交前的坐标查询实时反映当前变换而不破坏已锁存的 `rendered_world_aabb` 与 `subtree_world_aabb`。
  5. **零幽灵像素帧锁存、原地/群组合成脏区与 `subtree_world_aabb` 精确收缩（`REQ-08`、`D-07`）**：同帧内多次移动/改阴影/拆卸再挂回/离树/卸载绝不提前覆盖锁存的 `rendered_world_aabb` 与 `subtree_world_aabb`，旧渲染区 100% 进入 `flush_frame` 脏矩形；原地 `DIRTY_VISUAL`、群组 `DIRTY_COMPOSITE`（含 `Container` `opacity`/`blend_mode`）与 `DIRTY_ORDER`（含 `z_index`/顺序）以及同外框裁剪形状切换均可靠触发重绘；静态帧严格返回 `[]`；`remove_child`/`remove_node`/`reparent`/跨父挂载后 `old_parent` 至 `root` 的 `subtree_world_aabb` 精确收缩无过期残留。
  6. **`O(|Δ_scene|)` 增量级联、空间索引同步与无二义性裁剪访问器（`REQ-09`、`D-07`）**：1,000 节点树修改单个叶节点时 `last_flush_recomputed_nodes() == 1`；`SpatialIndex` 增量同步（空框及时移除）且 `validate_spatial_invariants()` 恒成立；4K 双角微更新不退化全屏重绘；对外无二义性暴露 `ancestor_clip_world_aabb`、`self_clip_world_aabb`、`children_clip_world_aabb` 及 `D-07` 所列只读访问器。
- **输入范围**：`src/scene/` 全部树拓扑、节点作用域生命周期、双矩阵运动学、帧锁存脏区与增量同步代码及对应黑盒测试（含边界与负例：环路拦截、已销毁作用域、奇异矩阵、1,000 节点单叶变更、同帧多改+离树/再挂回/卸载、`Container` 群组 `opacity`/`blend_mode` 与同外框裁剪形状变更、跨父迁移收缩 `old_parent` `subtree_world_aabb`）。
- **判定标准与完成条件**：
  - `bash scripts/update-mbti.sh` 产出无漂移 `src/scene/pkg.generated.mbti`；
  - `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端编译零警告且全量测试 100% 通过，`.deps/delta` 零改动；
  - 全部上述 6 项不变量均有确定性黑盒测试直接断言，且自查无逃逸缺陷；
  - 检查点已提交至 `main` 并执行 `git push origin main` 同步远端，运行证据落盘至 `docs/locus-scene-graph/evidence/cycle-1/`；
  - 验收条件全部达成时将 `M-01` 标为 `待审` 并写入末尾「工作者提案」。
- **下一圈（Cycle 1）可二元判定的预期与预计投入**：
  1. `M-01 / Step 1` 交付 `src/scene/` 核心树/运动学/增量同步与节点 `OwnerScope` 生命周期实现及配套黑盒测试，在干净克隆上运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 三后端零警告 100% 通过且 `.deps/delta` 零改动。
  2. 1,000 节点树单叶更新 `last_flush_recomputed_nodes() == 1`、滚动双矩阵分离、同帧多改+卸载/离树零幽灵像素、`Container` 群组 `opacity`/`blend_mode` 脏区、`old_parent` `subtree_world_aabb` 收缩、奇异矩阵返回 `None`、以及节点双路径 `OwnerScope` 销毁 `scene.diagnostics().is_clean() && rt.diagnostics().is_clean()` 均经独立复验成立，`R-03` 退休、`requirements_verified(up)` 由 `0` 推进至 `5`。
  3. 预计投入：工作者 `~6–9 min`，验收者 `~3 min`（总计 `1` 圈收口 `M-01`）。

## 门禁

- **当前应红（新建后应绿）**：`src/scene/` 全部新增黑盒测试（树拓扑、环路拦截、节点 `OwnerScope` 双路径零泄漏、双矩阵运动学、帧锁存零幽灵像素、1,000 节点 `O(|Δ_scene|)` 增量级联、`SpatialIndex` 不变量）。
- **完成应绿**：
  - `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && bash scripts/update-mbti.sh && bash scripts/ci.sh`（干净克隆下传入 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）
  - 改动范围核查：仅 `src/scene/` 与 `docs/locus-scene-graph/`；源码零 `extern`；`.deps/delta` 零改动；`origin/main` 与本地 `main` 同步。
- **不得退化**：基线既有 `79` 项测试（`src/math/`、`src/primitive/`、`src/spatial/`、`src/`）在 `native` / `js` / `wasm-gc` 三后端全部保持通过且零警告。

## 工作者提案

- **检查点提交**：`f5755108feeaf0c94e9a788c6e1f5cc90a233621`（`feat(scene): implement acyclic arena scene graph, dual-matrix kinematics, and O(|delta_scene|) flush_frame`，分支 `main`，同步推送 `origin/main`）。
- **本步做了什么**：
  1. 新建独立子包 `src/scene/`（包路径 `fluxionlab/locus/scene`），`src/scene/moon.pkg` 严格仅导入 `fluxionlab/delta/core`、`fluxionlab/locus/math`、`fluxionlab/locus/primitive`、`fluxionlab/locus/spatial`（测试额外导入 `fluxionlab/delta` 与 `moonbitlang/core/math`），100% 纯 MoonBit（源码 `0` 处 `extern`），未修改 `src/math/`、`src/primitive/`、`src/spatial/`、根包 `src/` 及 `.deps/delta`。
  2. 实现 `src/scene/types.mbt` 与 `src/scene/scene_graph.mbt`：无环 `GenArena[NodeSlot]` 场景树（节点间仅存 `#valtype` `SceneNodeId`）、不可移除/不可挂载的 `root()` 哨兵、`RetainedDiagnostics`（`active_nodes`/`active_value_bindings`/`active_list_bindings`/`is_clean()`）、`append_child`/`insert_child`（越界钳制与同父仅标 `DIRTY_ORDER` 零矩阵重算）/`remove_child`（入队 `pending_detached` 与原父收缩）/`reparent`/`remove_node`（迭代式子树递归卸载、墓碑上报、`SpatialIndex` 移除与 `O(1)` 子作用域释放）、自身与祖先环路拦截、稳定 `z_index` 层叠序 `children_in_paint_order`、`ancestors` 与 `path_from_root`，以及显式/环境 `@delta.OwnerScope` 挂靠与已销毁作用域拒绝分配（零存活计数与 `@delta` 污染）。
  3. 实现 `src/scene/kinematics.mbt`：双矩阵运动学分裂律（`W_self` vs `W_children = W_self * Translate(-scroll.x, -scroll.y)`）、奇异安全 `world_to_local_point` 与桌面 IME `local_to_world_rect`（干净态 `O(1)` 读缓存，脏态或存在未提交 `pending_detached` 时沿 `O(depth)` 祖先链实时求值且不触碰帧锁存框）、零幽灵像素帧锁存 `rendered_world_aabb` 与 `subtree_world_aabb`、`flush_frame` 按深度分桶 `O(|Δ_scene|)` 脏子树级联（内置 `last_flush_recomputed_nodes()`、支持原地改色/90° 原地旋转/`Container` 群组 `opacity` 与 `blend_mode`/`z_index`/同外框裁剪形状切换可靠上报脏区、静态帧严格返回 `[]`）、全拓扑自底向上 `subtree_world_aabb` 精确收缩与 `O(1)` 扩张快路径、`SpatialIndex`/`DamageTracker` 同步，以及 `ancestor_clip_world_aabb`/`self_clip_world_aabb`/`children_clip_world_aabb` 与全套 `D-07` 只读/空间查询接口。
  4. 新增黑盒测试 `src/scene/scene_graph_test.mbt`（4 组测试）与 `src/scene/kinematics_test.mbt`（7 组测试，含对抗性自查：3 层嵌套裁剪与 `PathVisual` 负坐标、满视口脏标记、脏队列中槽位复用 ABA 防护、1,000 节点树改单叶 `last_flush_recomputed_nodes() == 1`、4K 双角微更新不退化、同坐标跨父 `reparent` 收缩与滚动容器双矩阵分离），并经 `bash scripts/update-mbti.sh` 生成 `src/scene/pkg.generated.mbti`。
- **实际投入**：~6 min（1 次完整会话；`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 `90/90 passed, 0 failed`、零警告）。
- **对照预期的完成情况**：
  - 6 项不变量全部达成且均有确定性黑盒测试直接断言；
  - `src/scene/pkg.generated.mbti` 零漂移，`bash scripts/ci.sh` 三后端 `90/90` 全绿（基线 79 测零退化 + 新增 11 组全覆盖黑盒测试），`.deps/delta` 零改动，源码零 `extern`；
  - 已在 `docs/locus-scene-graph/locus-scene-graph.md` 将 `M-01` 标为 `待审`（不标 `已完成`），完整证据落盘于 `docs/locus-scene-graph/evidence/cycle-1/ci-and-audit.txt`。
- **进度量的本步值及来源**：`requirements_verified(up)` 拟由 `0` 推进至 `5`（`REQ-01`、`REQ-02`、`REQ-07`、`REQ-08`、`REQ-09` 完整确立，`REQ-03` 节点作用域生命周期与 `RetainedDiagnostics` 骨架已确立，待 `M-02` 补齐响应式绑定后整体收口；待验收者独立复验并执行 `progress append`）。
- **下一步提案及理由**：若验收者复验 `M-01` 通过并退休 `R-03`，推进至 `M-02 / Step 1`（实现 `src/scene/reactive.mbt`、`src/scene/layout_seam.mbt` 及黑盒测试 `reactive_test.mbt`、`layout_seam_test.mbt`、`downstream_test.mbt`，完整覆盖 `REQ-03`–`REQ-06`、`REQ-10` 并退休 `R-04`、`R-05`）。
- **复评或换量提案**：无（估算 `C = 2` 与进度量 `requirements_verified(up)` 均与实测吻合，无决定被证伪）。
- **向主 agent 提过的问题及得到的回答**：无（Task、设计与项目规则均已明确回答全部实现决策）。
