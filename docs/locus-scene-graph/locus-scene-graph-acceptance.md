# locus-scene-graph 验收记录

## 未闭合缺陷

当前里程碑 `M-02` 暂无未闭合缺陷（`0` 项）。

- **上一里程碑 `M-01` 收口结论（Cycle 2）**：已在提交 `6cce5e1d36b50fb3acf32b6fc8b54bd83a9314c0`（代码提交 `161dda8622e53566dbf535af05c11c6a91cfa65b`）的干净克隆上独立复验并闭合 `DEF-01` 与 `DEF-02`，三后端 `92/92 passed, 0 failed`（冷运行 `3620 ms`），扩展对抗探针 3 组测试三后端 `16/16` 全绿；`M-01` 已标为 `已完成`，`R-03` 已标为 `已退休`（证据：`docs/locus-scene-graph/evidence/cycle-2/acceptance-c2.txt`）。

## 根因与范围

- **`M-01` 闭合核验与做法偏离核对**：
  - `DEF-01`（离线跨父迁移漏离树清理）与 `DEF-02`（祖先裁剪下仅改 `rect.size()` 漏报原地脏区）均已通过先红后绿回归用例与扩展对抗探针（同帧双重拆卸+离线空容器迁出+离树后修改、两层预建离线父链同坐标挂回根树、裁剪下仅增宽/仅平移/完全裁空零伪脏区、跨 `OwnerScope` 销毁与兄弟 `subtree_world_aabb` 收缩及跨帧显隐切换）验证彻底闭合。
  - 已独立验证成立的编号要求：`REQ-01`、`REQ-02`、`REQ-07`、`REQ-08`、`REQ-09`（以及 `REQ-03` 节点 `OwnerScope` 生命周期与 `RetainedDiagnostics` 骨架），实测进度 `requirements_verified(up) = 5`。
  - 做法偏离核对：工作者在 `M-01` 沿用最小 `src/scene/moon.pkg` 导入（暂不引入尚未消费的 `fluxionlab/delta/patch` 与 `fluxionlab/delta/list`），符合 `REQ-01`/`D-01` 单向边界与 `--deny-warn` 目的，予以认可；进入 `M-02` 后按 `D-01` 补齐 `patch`/`list` 依赖即可。
- **当前里程碑 `M-02` 范围与待退休风险**：
  - 覆盖要求：`REQ-03`（完整含全部单值/列表绑定双路径零泄漏）、`REQ-04`（7 类单值响应式闭包绑定）、`REQ-05`（`bind_children_list` 全部 5 类 `ListPatch` 增量同步）、`REQ-06`（跨仓布局接缝、防 ABA `user_tag` 与 `ShapedTextId` 确定性退役队列）、`REQ-10`（下游 Q-05/Q-06 零修改消费验证、`.mbti` 零漂移、三后端门禁与 `origin main` 同步）。
  - 待退休风险：`R-04`（跨作用域/重复覆盖/手动卸载/`OwnerScope::dispose()`/`QueueScheduler` 交错下零泄漏）、`R-05`（下游 Q-05 `src/input/` 与 Q-06 `src/display_list/` 零修改消费完备性）。

## 下一步要达成的结果

- **目标步**：`M-02 / Step 1`（新起工作者执行，交付 `@delta` 单值/列表响应式绑定、防 ABA 跨仓布局与 `ShapedTextId` 退役队列、以及下游 Q-05/Q-06 消费验证，完成后标 `M-02` 为 `待审`）。
- **要成立的不变量**：
  1. **7 类单值响应式闭包绑定不变量（`REQ-04`、`REQ-03`、`D-03`、`D-05`）**：
     - 覆盖 `NodeVisual`、`Transform2D`、`transform_origin`、`rect`、`scroll_offset`、`visible`、`z_index` 全部 7 类属性绑定及对应解绑接口；统一接收可追踪读取闭包 `() -> T` 与可选 `scheduler? : &@delta_core.Scheduler`、`scope? : @delta_core.OwnerScope`，无缝兼容 `Atom`、`Computed` 与内联派生表达式，首次绑定立即同步初值，支持自定义 `QueueScheduler` 延迟刷清与同值短路；
     - 对无效/已销毁节点或已销毁显式作用域 `!scope.is_alive()` 立即返回 `false`，零资源分配且不破坏已有绑定与存活计数；
     - 同一节点的同一属性重复调用 `bind_*` 时幂等释放旧订阅且 `active_value_bindings` 不重复增长；手动 `unbind_*`、手动 `remove_node`、节点所属 `OwnerScope::dispose()`、绑定所属 `OwnerScope::dispose()` 或 `SceneGraph::dispose()` 任意顺序交错下均幂等清零，严格满足 `scene.diagnostics().is_clean() && rt.diagnostics().is_clean()`（含在 `root()` 上挂靠作用域绑定的自动清理）。
  2. **动态子图层列表增量 `ListPatch` 同步不变量（`REQ-05`、`REQ-03`、`D-03`、`D-05`）**：
     - `bind_children_list(parent, children, scheduler?, scope?)`（及 `unbind_children_list`）对无效节点、已销毁 `scope` 或已销毁 `RxList` 返回 `false` 且零污染；
     - 初始同步及消费全部 5 类 `ListPatch`（`Splice`、`SetAt`、`Reorder`、`ReplaceAll`、`Clear`）均按 `O(|Δ|)` 增量维护父子挂载与顺序：移出项一律仅执行父子拆卸（绝不调用 `remove_node` 销毁槽位、释放子节点自身 `OwnerScope`/绑定或误退役 `ShapedTextId`），未受影响的存活兄弟零拆卸且在 `Splice`/`Reorder` 帧上不触发多余矩阵重算（`last_flush_recomputed_nodes() == 0`）；
     - 正确拦截环路、`root()`、死句柄与重复句柄，且存在非法/重复项时后续 `ListPatch` 索引不漂移；重复覆盖、解绑、卸载或 `OwnerScope::dispose()` 下严格满足 `scene.diagnostics().is_clean() && rt.diagnostics().is_clean()`。
  3. **跨仓布局接缝、防 ABA `user_tag` 与 `ShapedTextId` 确定性退役不变量（`REQ-06`、`D-06`）**：
     - 支持按 `SceneNodeId` 与 64 位 `user_tag : UInt64`（经 `SceneNodeId::from_u64` 校验代数）单点与批量写入 `rect`、`content_size`、`first_baseline`（非有限值规范化为 `None`）与 `shaped_text`；
     - 同帧节点销毁并复用槽位后，携带旧代数的过期 `user_tag` 写入 100% 被拦截（返回 `false` / 批量计数不递增），绝不污染新节点布局、文本句柄或退役队列；
     - 存活节点有效 `ShapedTextId` 被不同句柄替换（含替换为 `none()`）或节点/整棵子树卸载（手动 `remove_node`、`OwnerScope::dispose()`、`SceneGraph::dispose()`）时，旧有效句柄确定性按 FIFO 进入退役队列并可由 `drain_retired_shaped_texts` 排空；同值重复写入或 `none()` 绝不误退役；且文本句柄替换触发原地视觉脏区。
  4. **下游 Q-05/Q-06 零修改消费与终验边界不变量（`REQ-10`、`REQ-01`、`R-05`）**：
     - 对照 `prompt/locus.md` Q-05（`src/input/` 指针命中测试与 Hover/Capture/冒泡事件路由）与 Q-06（`src/display_list/` 脏区子树剪枝、层叠序遍历、群组透明/混合层与文本/图像图元渲染）编写独立黑盒消费测试 `src/scene/downstream_test.mbt`，证实无需修改 `src/scene/` 即可完整消费所需只读几何/视觉/裁剪/层叠/包围盒/空间查询/祖先路径接口；
     - 改动严格限定在 `src/scene/` 与 `docs/locus-scene-graph/`，源码 `0` 处 `extern`，`.deps/delta` 零改动，不修改根包 `src/` 及 `src/{math,primitive,spatial}/`；
     - `bash scripts/update-mbti.sh && bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端零警告全绿，`.mbti` 零漂移，检查点提交至 `main` 并 `git push origin main` 同步远端。
- **输入范围**：`src/scene/moon.pkg`、`src/scene/types.mbt`、`src/scene/scene_graph.mbt`、`src/scene/reactive.mbt`、`src/scene/layout_seam.mbt`、`src/scene/pkg.generated.mbti` 及配套黑盒测试 `src/scene/reactive_test.mbt`、`src/scene/layout_seam_test.mbt`、`src/scene/downstream_test.mbt`。
- **判定标准与完成条件**：
  - 上述 4 组不变量全部具备正向与负向确定性黑盒测试覆盖，双路径 teardown 断言 `scene.diagnostics().is_clean() && rt.diagnostics().is_clean()`；
  - `bash scripts/update-mbti.sh && bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端零警告 100% 通过，`.deps/delta` 零改动，源码零 `extern`，改动范围合规；
  - 检查点提交至 `main` 并 `git push origin main` 同步远端，证据落盘至 `docs/locus-scene-graph/evidence/cycle-3/`；
  - 完成自查后将 `M-02` 标为 `待审`（不标 `已完成`）并填写末尾「工作者提案」。
- **下一圈（Cycle 3）可二元判定的预期与预计投入**：
  1. `M-02 / Step 1` 交付 `reactive.mbt`、`layout_seam.mbt` 及 3 组黑盒测试，更新 `src/scene/pkg.generated.mbti` 并同步 `origin/main`，干净克隆运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 三后端零警告 100% 通过（总测试数 `>= 100`）且 `.deps/delta` 零改动、范围与零 `extern` 边界合规。
  2. Cycle 3 独立验收与对抗性审查确认 `REQ-03`–`REQ-06`、`REQ-10` 与全项目终验条件全部成立、`R-04` 与 `R-05` 退休、`M-02` 标为 `已完成`、`requirements_verified(up)` 推进至 `10` 且任务状态置为 `已完成`。
  3. 预计投入：工作者 `~6–9 min`，Cycle 3 验收者 `~3–4 min`。

## 门禁

- **当前应红（完成 `M-02 / Step 1` 后应绿）**：
  - `REQ-04` / `REQ-05` / `REQ-06` / `REQ-10` 全部新增黑盒测试（`reactive_test.mbt`、`layout_seam_test.mbt`、`downstream_test.mbt`）在 `native` / `js` / `wasm-gc` 三后端全部通过且无任何 `RetainedDiagnostics` / `@delta.Runtime::diagnostics()` 泄漏。
- **完成应绿**：
  - `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && bash scripts/update-mbti.sh && bash scripts/ci.sh`（干净克隆下传入 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）
  - 范围与同步核查：仅改动 `src/scene/` 与 `docs/locus-scene-graph/`；源码 `0` 处 `extern`；`.deps/delta` 零改动；`origin/main` 与本地 `main` 同步一致。
- **不得退化**：基线 `79` 项测试 + `M-01` 已验收通过的 `13` 组 `src/scene/` 测试（合计 `92` 项）在 `native` / `js` / `wasm-gc` 三后端全部保持 100% 通过且零警告。

## 工作者提案

- **本步完成了什么（`M-02 / Step 1`，代码检查点 `4014d50806e3128f962d3794b8effaa30400d5ee`）**：
  1. **完善依赖与槽位/生命周期底座**（`src/scene/moon.pkg`、`src/scene/types.mbt`、`src/scene/scene_graph.mbt`）：按 `D-01` 补齐 `fluxionlab/delta/patch` 与 `fluxionlab/delta/list` 导入；在 `NodeSlot` 中新增 7 路单值绑定槽位、`bind_children` 列表绑定槽位、`children_epoch` 外部拓扑变更守卫以及可写 `content_size`/`first_baseline`/`shaped_text` 字段；在 `SceneGraph` 维护单调 `next_binding_token` 与 FIFO `retired_shaped_texts` 队列；在 `remove_node`（改为确定性前序遍历）与 `SceneGraph::dispose()` 中先清槽位并递减活跃计数、推入全部有效 `ShapedTextId`（`dispose()` 保留退役队列供宿主排空），再统一释放 `EffectHandle` / `PatchSubscription` / `ScopeId`，根除重入、重复递减与 Perceus 强引用环。
  2. **实现 7 类单值响应式闭包绑定与增量 `bind_children_list`**（`src/scene/reactive.mbt`）：
     - 提供 `bind_visual` / `bind_local_transform` / `bind_transform_origin` / `bind_rect` / `bind_scroll_offset` / `bind_visible` / `bind_z_index` 及对应 `unbind_*`，统一接收可追踪闭包 `() -> T` 与可选 `scheduler?`、`scope?`，兼容 `Atom` / `Computed` / 内联派生表达式与 `QueueScheduler`，首次绑定立即同步初值、同值短路、重复覆盖幂等释放旧订阅且 O(1) 摘除子作用域，拒绝无效句柄与已销毁显式作用域而不污染既有状态或计数；
     - 提供 `bind_children_list` / `unbind_children_list`，维护原始列表镜像 `raw_items` 与 `children_epoch` 对齐守卫，在初始同步与全部 5 类 `ListPatch`（`Splice`、`SetAt`、`Reorder`、`ReplaceAll`、`Clear`）下均严格遵循「移出仅执行 `remove_child` 拆卸、绝不销毁槽位/绑定或误退役 `ShapedTextId`」与「未受影响存活兄弟零拆卸、`Splice`/`Reorder` 零多余矩阵重算」不变量，同时过滤 `root()`、环路、死句柄与重复句柄且保持原始列表索引不漂移。
  3. **实现防 ABA 跨仓布局接缝与 `ShapedTextId` 确定性退役队列**（`src/scene/layout_seam.mbt`）：提供 `LayoutUpdate`（`for_node` / `for_user_tag` 及只读访问器，构造期将非有限 `first_baseline` 规范化为 `None` 保证 `Eq` 零 `NaN`）、`set_content_size`、`set_first_baseline`、`set_shaped_text`、`apply_layout`、`apply_layout_by_user_tag`（经 `SceneNodeId::from_u64` 校验代数彻底拦截同帧槽位复用 ABA 与越界/零标签）、`apply_layout_batch`、`drain_retired_shaped_texts` 与 `retired_shaped_text_count`；同值不退役、异值替换与节点/子树/作用域/`SceneGraph::dispose()` 卸载按 FIFO 确定性入队且文本替换触发原地视觉脏区。
  4. **新增 3 组黑盒测试并更新接口清单**（`src/scene/reactive_test.mbt`、`src/scene/layout_seam_test.mbt`、`src/scene/downstream_test.mbt`、`src/scene/pkg.generated.mbti`）：
     - 共新增 10 组确定性黑盒测试（`src/scene/` 合计 23 组、全仓合计 102 项），覆盖 7 类单值绑定、跨作用域与 `root()` 绑定双路径零泄漏、重复覆盖 30 次 O(1) 作用域恒定、`QueueScheduler` 延迟与解绑前取消、全部 5 类 `ListPatch`（含 `sort_self` 置换与显式 3-cycle `reorder`、重叠 `Splice`、`SetAt` 重复恢复、外部 `remove_node` 漂移恢复及 `@delta.filter` 派生管道）、同帧槽位复用 ABA 拦截、伪造越界/负下标 `user_tag`、`ShapedTextId` 全路径 FIFO 退役，以及 Q-05（`src/input/` 圆角裁剪滚动命中、`z_index`、`PointerEvents::BoxNone`、奇异矩阵、LCA Hover、IME `local_to_world_rect`）与 Q-06（`src/display_list/` 静态零遍历、50 子节点远端剪枝、正序层叠、状态栈平衡、`ShapedTextId`/`first_baseline`/`ImageId` 读取与群组透明脏区）纯黑盒消费验证。
- **实际投入**：约 `~7 min`（符合预计投入 `6–9 min`）。
- **对照预期的完成情况**：
  - 4 组不变量（单值闭包绑定、列表 `ListPatch` 增量同步、跨仓布局/防 ABA/`ShapedTextId` 退役、下游 Q-05/Q-06 零修改消费与范围边界）已全部实现并经正向/负向与对抗性自查验证通过；
  - `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 `102/102 passed, 0 failed`、零警告、`.mbti` 零漂移；改动严格限定在 `src/scene/` 与 `docs/locus-scene-graph/`，源码 `0` 处 `extern` 关键字，`.deps/delta` 零改动；`M-02` 已标为 `待审` 并推送 `origin main`（证据：`docs/locus-scene-graph/evidence/cycle-3/ci-and-audit.txt`）。
- **进度量的本步值及来源**：建议由验收者复验后将 `requirements_verified(up)` 由 `5` 推进至 `10`（本次补齐 `REQ-03` 完整版、`REQ-04`、`REQ-05`、`REQ-06`、`REQ-10` 共 5 项，全任务 10/10 达成，退休 `R-04` 与 `R-05`；来源：`docs/locus-scene-graph/evidence/cycle-3/ci-and-audit.txt` 与 `src/scene/{reactive,layout_seam,downstream}_test.mbt`）。
- **下一步提案及理由**：交由 Cycle 3 独立验收者在最新提交的干净克隆上执行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 及全项目终验与对抗审查；若全部通过则退休 `R-04`/`R-05`、将 `M-02` 标为 `已完成` 并将任务状态置为 `已完成`。
- **复评或换量提案**：无（进度量 `requirements_verified(up)` 准确反映 10 项编号要求推进情况，无设计决定被证伪）。
- **向主 agent 提过的问题及得到的回答**：无（设计 `D-01`–`D-07` 与验收记录定义清晰完备，未遇到未决歧义）。
