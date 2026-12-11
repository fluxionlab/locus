```text
status: 已完成
design-round: 1/3
cycle: 3/2
current-milestone: M-02
milestones: 2/2
risks: 5/5
progress: requirements_verified(up): 0, 3, 5, 10
reentries: 0
next-step: 无（任务已完成）
```

# locus-scene-graph 设计文档

## 1. 背景与基线

- **任务目标定位**：在独立子包 `src/scene/`（包路径 `fluxionlab/locus/scene`）构建 `fluxionlab/locus` 的核心汇聚层——无环 Arena 保留场景树 `SceneGraph`、`@delta.OwnerScope` 确定性零泄漏生命周期与单值/列表响应式绑定体系、防 ABA 跨仓布局/`ShapedTextId` 退役接缝，以及双矩阵运动学分裂律（`W_self` vs `W_children`）、零幽灵像素帧锁存与 `O(|Δ_scene|)` 帧级增量同步内核，为下游并行开发的 `src/input/`（Q-05）与 `src/display_list/`（Q-06）提供零修改直接消费的只读几何/材质/层级/空间查询接口。
- **基线状态**（证据：`docs/locus-scene-graph/evidence/d0/baseline-env-and-delta-audit.txt`、`docs/locus-scene-graph/evidence/d0/clean-clone-ci-slice.txt`）：
  - Git revision：`056add67a450c6556d4d44cabad29af847616d4e`（分支 `main`，`隔离 = main`，除新建 `docs/locus-scene-graph/` 外工作树干净）。
  - 工具链：`moon 0.1.20261207 (454d7df 2026-12-07)`、`node v26.13.0`；`.deps/delta -> /Users/draco/Work/fluxionlab/delta`（只读，`0` 脏文件）。
  - 基线测试：`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端均 `79/79 passed, 0 failed`、零警告（本机热运行 `708 ms`；临时干净克隆 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 冷运行 `3343 ms`）。
  - 上游接口审计确认：`src/math/`、`src/primitive/`、`src/spatial/` 及 `.deps/delta` 所需公开接口全部就绪，无需修改任何上游包或根包 `src/`；已实证 `.deps/delta/src/core/runtime.mbt` 中 `dispose_scope` 以 `O(1)` 从父作用域摘除子作用域，且 `dispose_effect` 立即清零 `slot.on_notify = None`。

## 2. 目标与完成定义

| 要求 | 承重核心目标 | 确立方式 |
|---|---|---|
| 核心目标 1：无环 Arena 保留场景树与 `@delta.OwnerScope` 零泄漏生命周期 | 核心目标 1 | 验收契约 1（`src/scene/` 黑盒测试 + `bash scripts/ci.sh` 三后端全绿） |
| 核心目标 2：`@delta` 单值/`RxList` 响应式绑定与防 ABA 跨仓布局/`ShapedTextId` 退役 | 核心目标 2 | 验收契约 2（`src/scene/` 黑盒测试 + `bash scripts/ci.sh` 三后端全绿） |
| 核心目标 3：双矩阵分裂律、零幽灵像素帧锁存与 `O(|Δ_scene|)` 帧级增量同步 | 核心目标 3 | 验收契约 3（`src/scene/` 黑盒测试 + `bash scripts/ci.sh` 三后端全绿 + `origin main` 同步） |
| `REQ-01` 子包独立与范围边界 | 核心目标 1 | 核查 `src/scene/moon.pkg` 单向依赖、源码零 `extern`、`git diff` 仅含 `src/scene/` 与 `docs/locus-scene-graph/`、`.deps/delta` 零改动 |
| `REQ-02` 树拓扑、环路拦截、稳定 `z_index` 与祖先链 | 核心目标 1 | `create_node` / `append_child` / `insert_child` / `remove_child` / `reparent` 环路拦截 / `remove_node` 递归卸载 / 稳定 `z_index` 排序 / `ancestors` 单测 |
| `REQ-03` 显式与环境 `OwnerScope`、已销毁作用域拒绝与双路径零泄漏 | 核心目标 1 | `rt.current_scope()` 自动挂靠、`!scope.is_alive()` 拒绝、手动 `remove_node` + 重复 `bind_*` 覆盖 + `OwnerScope::dispose()` 双路径断言 `scene.diagnostics().is_clean() && rt.diagnostics().is_clean()` |
| `REQ-04` 7 类单值响应式闭包绑定 | 核心目标 2 | `NodeVisual` / `Transform2D` / `origin` / `rect` / `scroll` / `visible` / `z_index` 兼容 `Atom` / `Computed` / 内联闭包与 `QueueScheduler`、同值短路与覆盖幂等单测 |
| `REQ-05` `bind_children_list` 增量 `ListPatch` | 核心目标 2 | `Splice` / `SetAt` / `Reorder` / `ReplaceAll` / `Clear` 增量同步、存活兄弟零拆卸零矩阵重算、环路与非法/重复句柄拦截单测 |
| `REQ-06` 跨仓布局、`user_tag` ABA 拦截与 `ShapedTextId` 退役队列 | 核心目标 2 | 按 `SceneNodeId` 与 `user_tag` 单点/批量布局写入、同帧槽位复用过期 `user_tag` 拦截、`ShapedTextId` 异值替换/同值不误退役/卸载退役队列精确排空单测 |
| `REQ-07` 双矩阵分裂律与奇异安全坐标换算/IME 定位 | 核心目标 3 | `W_self` / `W_children` 精确验证、滚动容器背景与裁剪框不动而子节点与 `local_to_world_rect` 精确平移、奇异矩阵 `world_to_local_point` 返回 `None` 零 `NaN` 单测 |
| `REQ-08` 零幽灵像素帧锁存与原地视觉脏区 | 核心目标 3 | 同帧连续移动+改阴影+卸载/离树旧渲染区 100% 入脏区、原地改色/换文本/改 `z_index` 上报脏区、静态帧严格输出 `[]` 单测 |
| `REQ-09` `flush_frame` `O(|Δ_scene|)` 增量级联与空间/脏区同步 | 核心目标 3 | 1,000 节点树改单叶节点断言 `last_flush_recomputed_nodes() == 1`、`SpatialIndex::validate_invariants()` 恒成立、4K 双角微更新不退化单测 |
| `REQ-10` 下游零修改消费、`.mbti` 与推送 `origin main` | 核心目标 1、2、3 | `src/scene/downstream_test.mbt` 对照 Q-05/Q-06 全部消费契约验证 + `bash scripts/update-mbti.sh` 零漂移 + `bash scripts/ci.sh` + `git push origin main` |

**完成定义**：全部 3 份核心目标验收契约通过，全部风险（`R-01`..`R-05`）均已退休，全部里程碑（`M-01`、`M-02`）状态为 `已完成`，`bash scripts/ci.sh` 在最后提交的干净克隆上三后端零警告全绿，且提交已推送至 `origin main`。

## 3. 决定登记

### D-01：子包依赖边界与文件组织
- **结论**：新建独立子包 `src/scene/`（包名 `fluxionlab/locus/scene`），`src/scene/moon.pkg` 仅导入：
  - `"fluxionlab/delta" @delta`
  - `"fluxionlab/delta/core" @delta_core`
  - `"fluxionlab/delta/patch" @delta_patch`
  - `"fluxionlab/delta/list" @delta_list`
  - `"fluxionlab/locus/math" @math`
  - `"fluxionlab/locus/primitive" @primitive`
  - `"fluxionlab/locus/spatial" @spatial`
  源码按职责拆分为：`types.mbt`（`RetainedDiagnostics`、`LayoutUpdate`、内部 `NodeSlot` 与脏位常量）、`scene_graph.mbt`（树拓扑、生命周期、`OwnerScope` 挂靠、属性与只读访问器）、`kinematics.mbt`（双矩阵 `W_self`/`W_children`、坐标换算、帧锁存与 `flush_frame` 增量级联）、`reactive.mbt`（7 类单值绑定与 `bind_children_list` 增量 `ListPatch` 消费）、`layout_seam.mbt`（`SceneNodeId`/`user_tag` 单点与批量布局写入及 `ShapedTextId` 退役队列），配套黑盒测试 `*_test.mbt` 与 `downstream_test.mbt`。不修改 `src/math/`、`src/primitive/`、`src/spatial/`、根包 `src/` 及 `.deps/delta`。
- **理由**：严格遵守 `REQ-01` 与单向分层铁律，职责解耦且避免单文件过长。
- **证据位置**：`docs/locus-scene-graph/evidence/d0/baseline-env-and-delta-audit.txt`。
- **被否替代方案**：在根包 `src/` 直接导出或修改上游子包增加便利方法（违反 `REQ-01` 边界并增加跨任务耦合）。
- **若错的返工后果**：违反 `Q-04` 边界将破坏仓库分层规范或触发下游冲突。

### D-02：无环 Arena 节点模型、`root` 哨兵与 `RetainedDiagnostics` 语义
- **结论**：
  - `SceneGraph` 依托 `@math.GenArena[NodeSlot]` 管理全部槽位，节点之间**仅通过 `#valtype` `SceneNodeId` 建立父子索引**（`parent : SceneNodeId`、`children : Array[SceneNodeId]`），严禁持有节点对象间指针，从类型结构上根除节点间 Perceus 双向强引用环。
  - `SceneGraph::new(rt : @delta_core.Runtime, damage_config? : @spatial.DamageConfig)` 预分配不可移除的根节点哨兵 `root_id`（`remove_node(root_id)`、`reparent(root_id, _)` 及将 `root_id` 作为子节点挂载均安全返回 `false`）。另提供 `SceneGraph::dispose(self)` 清理全部用户节点与根节点绑定。
  - `RetainedDiagnostics`（`#derive(Eq, Debug)`）公开字段/访问器：`active_nodes : Int32`（当前存活的非根用户节点数，即 `arena.active_count() - 1`）、`active_value_bindings : Int32`（全树含根节点的活跃单值响应式绑定数）、`active_list_bindings : Int32`（全树含根节点的活跃列表绑定数），以及 `is_clean(self) -> Bool`（三者同时为 `0`）。
- **理由**：真实应用与测试常在顶层创建 `SceneGraph`，再在组件 `OwnerScope` 中创建用户节点与绑定；以非根用户节点数作为 `active_nodes` 使手动移除全部用户节点或组件 `scope.dispose()` 后 `scene.diagnostics().is_clean()` 自然成立，同时根节点本身不构成泄漏。
- **证据位置**：`docs/l2-architecture-and-seam-contract.md` 第 3.5 节、`prompt/locus.md` Q-04 正文。
- **被否替代方案**：将不可移除的 `root` 计入 `active_nodes`（会导致 `remove_node` 移除全部业务节点后 `scene.diagnostics().is_clean()` 恒为 `false`，违背 Q-04 双路径验收语义）。
- **若错的返工后果**：所有生命周期测试在 `remove_node` 路径下均会误判泄漏。

### D-03：显式与环境 `@delta.OwnerScope` 挂靠与防闭包累积的 O(1) 子作用域协议
- **结论**：
  - **节点作用域挂靠**（`create_node(..., scope? : @delta_core.OwnerScope)`）：
    1. 若显式传入 `Some(s)` 且 `!s.is_alive()`：立即拒绝分配，返回 `SceneNodeId::none()`，不分配 Arena 槽位、不增加 `active_nodes`、不分配任何 `@delta` 资源。
    2. 若显式传入存活 `Some(s)`，或未传入且 `rt.current_scope()` 为 `Some(_)`：在该作用域下创建一个轻量级子作用域 `node_scope = rt.create_scope()`（显式传入时在 `s.with_scope(...)` 内创建），在节点槽位中仅存 `#valtype` `node_scope_id : @delta_core.ScopeId?`，并在 `node_scope.on_cleanup` 注册 `ignore(self.remove_node(id))`。
    3. 若未传入且 `rt.current_scope()` 为 `None`：`node_scope_id = None`（零 `@delta` 作用域分配）。
    4. 手动调用 `remove_node(id)` 时，先将 `slot.node_scope_id = None` 再调用 `rt.dispose_scope(sid)`，利用 `@delta` `dispose_scope` 的 O(1) 父摘除特性立即释放子作用域与闭包，杜绝长寿命父作用域在高频创建/移除节点时的闭包累积；外层 `scope.dispose()` 则触发 `node_scope` 清理回调幂等卸载节点。
  - **绑定作用域挂靠**（`bind_*`、`bind_children_list`）：
    1. 对无效/已销毁节点、`!scope.is_alive()` 显式作用域、或 `!children.is_alive()` 已销毁 `RxList` 一律立即返回 `false`，零资源分配且不破坏已有状态。
    2. 每个绑定槽位分配单调递增 `token : Int32`；有显式存活 `scope` 或环境 `rt.current_scope()` 时，在对应作用域下创建子作用域 `bind_scope` 并在其中建立 `EffectHandle` / `PatchSubscription` 及 `on_cleanup` 令牌幂等清理钩子；无作用域时在 `rt.without_owner(...)` 内创建。
    3. 任何路径（手动 `remove_node`、重复调用 `bind_*` 覆盖旧绑定、`unbind_*`、节点所属 `scope.dispose()`、或绑定所属 `scope.dispose()`）均调用同一幂等释放函数：校验 `token` 匹配后先清槽位、递减对应活跃绑定计数一次，再 `dispose()` `EffectHandle` / `PatchSubscription` 与 `bind_scope`（使 `@delta` 立即清零 `on_notify = None` 与清理闭包，断开全部闭环引用）。
- **理由**：同时满足「未传 `scope` 自动检测 `rt.current_scope()`」「已销毁 `scope` 拒绝分配」「手动卸载/覆盖/外层销毁任意顺序幂等清零」「根节点上的作用域绑定随作用域销毁自动释放」以及「零 Perceus 环与零长寿命父作用域累积」。
- **证据位置**：`docs/locus-scene-graph/evidence/d0/baseline-env-and-delta-audit.txt`（`.deps/delta/src/core/runtime.mbt` 第 2146–2156 行与第 5795–5812 行实证）。
- **被否替代方案**：直接把闭包挂在外部父作用域 `scope.on_cleanup`（手动 `remove_node` 无法移除已注册闭包，高频增删会在父作用域无限累积且延长 `SceneGraph` 引用）；或在 `rt.without_owner` 下创建全部绑定且不挂钩作用域（绑定在 `root` 上的订阅无法随组件 `scope.dispose()` 清理）。
- **若错的返工后果**：出现 `active_effects`/`active_scopes` 残留、计数器负值/重复递减、或长寿命作用域内存泄漏。

### D-04：树拓扑、环路检测、稳定 `z_index` 层叠序与祖先链约定
- **结论**：
  - 拓扑修改：`append_child(parent, child)`、`insert_child(parent, index, child)`（越界 `index` 钳制到 `[0, children.length()]`）、`remove_child(parent, child)`、`reparent(child, new_parent, index?)`、`remove_node(id)`。
  - **环路拦截**：在 `append_child`/`insert_child`/`reparent` 及 `bind_children_list` 挂载前，检查 `child != root`、`child != parent` 且 `child` 不位于 `parent` 向上直至根的祖先链中；任一违反立即返回 `false` 且保持原树拓扑零改动。
  - **稳定 `z_index` 层叠序**：`children(id)` 返回插入序副本；`children_in_paint_order(id)` 返回按 `z_index : Int32` 升序排列的子节点数组，同 `z_index` 严格保持在 `children` 中的稳定插入序（快路径：全部子节点 `z_index` 相等时直接返回 `children.copy()`；否则基于 `(z_index, insertion_idx)` 确定性比较排序，三后端行为完全一致）。
  - **祖先链约定**：`ancestors(id)` 返回严格祖先链 `[parent(id), parent(parent(id)), ..., top_ancestor]`（自底向上冒泡序，不含 `id` 本身；根节点、无父节点或无效句柄返回 `[]`），直接支撑桌面焦点与事件冒泡；同步提供 `path_from_root(id)` 返回 `[top_ancestor, ..., parent(id), id]`（自顶向下根到目标序，无效句柄返回 `[]`），直接支撑 Q-05 命中路径与 LCA Hover 差分。
- **理由**：同时以最清晰、无歧义的顺序满足 Q-04 冒泡祖先查询与 Q-05/Q-06 逆/正向层叠序遍历。
- **证据位置**：`prompt/locus.md` Q-04 / Q-05 / Q-06 正文。
- **被否替代方案**：依赖未保证稳定性的原地 `sort_by` 只比 `z_index`（可能打乱同层兄弟的绘制与命中顺序）。
- **若错的返工后果**：同 `z_index` 兄弟节点在绘制与点击命中时出现不确定翻转。

### D-05：`@delta` 单值闭包绑定与 `RxList` 增量 `ListPatch` 消费协议
- **结论**：
  - **7 类单值响应式绑定**：提供 `bind_visual`、`bind_local_transform`、`bind_transform_origin`、`bind_rect`、`bind_scroll_offset`、`bind_visible`、`bind_z_index`（及对应 `unbind_*`），统一签名接收 `getter : () -> T`、`scheduler? : &@delta_core.Scheduler`、`scope? : @delta_core.OwnerScope`；底层使用 `@delta_core.autorun_with_options` 立即执行一次初值同步并自动追踪 `getter` 内读取的任意 `Atom`、`Computed` 或内联派生表达式，每次变更回调调用对应 `set_*`（天然具备 `==` 同值短路）。
  - **动态子图层列表绑定**：`bind_children_list(parent, children : @delta_list.RxList[SceneNodeId], scheduler? : &@delta_core.Scheduler, scope? : @delta_core.OwnerScope)`（及 `unbind_children_list`）：
    1. 初始阶段读取 `children.peek_array()` 同步挂载（保留已在 `parent` 且仍存在于新列表中的存活子节点不拆卸，对已不在列表中的原旧子项仅执行父子拆卸 `remove_child` 语义）。
    2. 通过 `children.on_change(scheduler?, handler)` 消费全部五类 `@delta_patch.ListPatch[SceneNodeId]`（**统一语义**：初始同步与全部五类 `ListPatch` 的一切移出路径均仅执行父子拆卸 `remove_child`，绝不调用 `remove_node` 销毁槽位、释放子节点自身 `OwnerScope`/绑定或误退役 `ShapedTextId`，并与 `D-07` 的 `pending_detached` 离树清理/墓碑机制无缝衔接）：
       - `Splice(start~, delete_count~, deleted~, inserted~)`：仅拆卸真正离开列表的 `deleted` 子项并挂载新进入的 `inserted` 子项至目标位置，未受影响的存活兄弟零拆卸、零矩阵重算。
       - `SetAt(index~, old_value~, new_value~)`：`old_value == new_value` 立即 `O(1)` 短路；否则仅拆卸该槽位旧子项并挂载新子项，不动其他兄弟。
       - `Reorder(info)`：直接应用 `info.apply_to_array` 重排兄弟顺序（零拆卸、零重建、零矩阵重算），并通过 `info.for_each_moved_dest` 仅对发生位次变化的节点标记 `DIRTY_ORDER` 触发重叠区重绘。
       - `ReplaceAll(old_items~, new_items~)`：集合差分保留交集存活兄弟不拆卸，仅拆卸差集旧子项并按新序挂载新增子项。
       - `Clear(deleted~)`：拆卸全部已挂载子项。
    3. 内部维护原始列表镜像 `raw_items : Array[SceneNodeId]` 以在存在非法/死句柄/环路/重复句柄时保持 `ListPatch` 索引严格对齐而不漂移；在正常全有效无重复快路径下与 `parent.children` 严格 1:1 `O(|Δ|)` 增量操作。
- **理由**：严格满足跨仓契约 3.1 节与 Q-04 `O(|Δ|)` 增量要求，避免任何存活兄弟被无谓拆卸或触发全子树矩阵重算。
- **证据位置**：`.deps/delta/src/patch/pkg.generated.mbti`（`ListPatch` 与 `ReorderInfo::apply_to_array`/`for_each_moved_dest`）。
- **被否替代方案**：收到任何 `ListPatch` 都清空 `parent.children` 并重新 `peek_array` 挂载（时间退化为 `O(N)` 且导致全部未变化兄弟被误拆卸并触发全子树脏区重算）。
- **若错的返工后果**：违反 `REQ-05` 存活兄弟不拆卸与 `O(|Δ|)` 增量约束。

### D-06：跨仓布局接缝、防 ABA `user_tag` 校验与 `ShapedTextId` 确定性退役队列
- **结论**：
  - 每个节点槽位独占维护布局几何与文本塑形状态：`rect : @math.Rect`（未滚动父相布局框）、`content_size : @math.Size`（内容溢出总尺寸）、`first_baseline : Double?`（首行基线；非有限值在写入入口规范化为 `None` 防 `NaN` 污染）、`shaped_text : @primitive.ShapedTextId`（默认 `ShapedTextId::none()`，唯一事实源，与 `TextRunVisual` 严格解耦）。
  - 提供单点与批量写入接口：
    - `apply_layout(id, rect, content_size?, first_baseline?, shaped_text?) -> Bool`
    - `apply_layout_by_user_tag(user_tag : UInt64, rect, content_size?, first_baseline?, shaped_text?) -> Bool`（内部经 `@math.SceneNodeId::from_u64(user_tag)` 解包并经 `GenArena` 校验代数；过期/无效/已复用槽位直接返回 `false`，零状态修改且绝不污染退役队列）
    - `LayoutUpdate` 结构体（含 `user_tag : UInt64` 或 `LayoutUpdate::for_node(id, ...)` / `LayoutUpdate::for_user_tag(tag, ...)`）与 `apply_layout_batch(updates : Array[LayoutUpdate]) -> Int32`（返回成功应用的条数，跳过过期 ABA 项）。
    - 另提供细粒度 `set_content_size`、`set_first_baseline`、`set_shaped_text` 及只读访问器 `content_size`、`first_baseline`、`shaped_text`。
  - **退役队列不变量**：当存活节点旧 `shaped_text` 满足 `old.is_valid() && old != new_id` 时，确定性地将 `old` 推入 `retired_shaped_texts : Array[@primitive.ShapedTextId]`；当节点被 `remove_node`（含递归子树卸载、外层 `OwnerScope::dispose()` 或 `SceneGraph::dispose()`）销毁时，若 `slot.shaped_text.is_valid()`，确定性地推入退役队列并置为 `none()`；若写入 `new_id == old`，严格不退役。对外暴露 `drain_retired_shaped_texts() -> Array[@primitive.ShapedTextId]`（FIFO 取出并清空）与 `retired_shaped_text_count() -> Int32`。
- **理由**：保证只要节点存活其 `ShapedTextId` 永不误退役，一旦替换或销毁确定性零泄漏通知宿主，且 `user_tag` 64 位打包解包彻底拦截同帧 ABA。
- **证据位置**：`docs/l2-architecture-and-seam-contract.md` 第 3.2/3.3 节、`src/math/handle.mbt`（`to_u64`/`from_u64`）、`src/primitive/visual.mbt`（`TextRunVisual` 不含 `ShapedTextId`）。
- **被否替代方案**：仅按裸槽位 `index` 索引布局结果（同帧销毁重建后发生 ABA 覆写新节点布局并误退役新节点文本句柄）。
- **若错的返工后果**：引发跨仓布局错位、悬垂文本句柄渲染乱码或宿主字形缓存永久泄漏。

### D-07：双矩阵运动学分裂律（`W_self` / `W_children`）、帧锁存 `rendered_world_aabb` 与 `O(|Δ_scene|)` `flush_frame`
- **结论**：
  - **双矩阵公式**（列向量乘法，与 `Transform2D::mul` / `around_origin` 完全一致）：
    - `W_self(N) = W_children(parent(N)) * Translate(rect.x(), rect.y()) * Transform2D::around_origin(origin, local_transform)`
      （等价于 `W_children(parent(N)) * Translate(rect.x + origin.x, rect.y + origin.y) * local_transform * Translate(-origin.x, -origin.y)`，且利用 `around_origin` 因子化形式防大坐标相消；根节点 `W_children(parent(root)) = Transform2D::identity()`）。
    - `W_children(N) = W_self(N) * Transform2D::translate(-scroll.x(), -scroll.y())`。
  - **坐标换算与 IME 定位**：
    - `local_to_world_point(id, pt)` 使用 `W_self(id).transform_point(pt)`；
    - `world_to_local_point(id, pt)` 使用 `W_self(id).inverse()`（奇异或不可逆返回 `None`，零 `NaN`/`Infinity`）；
    - `local_to_world_rect(id, local_rect)` 使用 `W_self(id).transform_rect_aabb(local_rect)`；
    - 当节点处于干净状态时以上查询为 `O(1)` 读取缓存矩阵；若在两次 `flush_frame` 之间存在尚未提交的脏变更，查询沿 `O(depth)` 祖先链实时求值当前 `W_self`/`W_children` 而不提前修改 `rendered_world_aabb` 或脏位。
  - **裁剪传播与帧锁存 `rendered_world_aabb`**：
    - 节点自身墨水框 `local_ink = slot.visual.local_ink_bounds(slot.rect.size())` 经 `W_self` 变换后，与**祖先**有效裁剪世界包围盒 `ancestor_clip_world_aabb` 求交（不以节点自身 `self.clip` 截断自身外描边/外投影，与 `NodeVisual::local_ink_bounds` 语义完全对齐）；若 `!effective_visible` 则 `new_rendered_world_aabb = Rect::empty()`。
    - 传递给子节点的有效裁剪世界包围盒：`child_clip = intersect_opt(ancestor_clip_world_aabb, self_clip_world_aabb)`，其中 `self_clip_world_aabb = slot.visual.clip().local_aabb().map(fn(r) { W_self.transform_rect_aabb(r) })`（`ClipShape::None` 不引入额外裁剪；空裁剪形状产出 `Some(Rect::empty())` 使全部后代裁为空矩形）。
    - **锁存不变量**：同帧内无论发生多少次属性修改、移动、改阴影或响应式刷清，均只置脏位，**绝不提前覆盖 `slot.rendered_world_aabb` 与 `slot.subtree_world_aabb`**；只有 `flush_frame` 提交时才对比锁存的 `old_aabb` 与新算出的 `new_aabb` 提交 `DamageTracker`，再将 `slot.rendered_world_aabb = new_aabb` 锁存；`remove_node` 立即将非空 `old_aabb` 推入 `damage.record_removal(old_aabb)` 并 `spatial.remove(id)`；`remove_child` 记入 `pending_detached`，在 `flush_frame` 时若该子树仍处于离树状态则递归提交 `record_removal(old_aabb)`、`spatial.remove` 并清空锁存框，若同帧内已重新挂回根树则自然合并为一次 `old_aabb -> new_aabb` 迁移。
    - **原地视觉、群组合成与层叠脏区**：
      - 自身内容原地变更（`DIRTY_VISUAL`，如填充/描边/阴影/文本句柄变化）：当 `old_aabb == new_aabb` 且非空时显式调用 `damage.record_dirty_rect(new_aabb)` 防止 `record_transition` 同框短路漏绘（当 `old_aabb != new_aabb` 时 `record_transition` 已覆盖新旧两区）。
      - 群组合成属性变更（`DIRTY_COMPOSITE`，覆盖 `opacity` 或 `blend_mode` 变化）与层叠顺序变更（`DIRTY_ORDER`，覆盖 `z_index` 或兄弟顺序变化）：即使节点自身为 `Container`（`local_ink_bounds` 恒为空）或存在越界子节点，在 `flush_frame` 完成子树包围盒更新前后均分别提交锁存的 `old_subtree_world_aabb` 与更新后的 `new_subtree_world_aabb`（非空即调 `damage.record_dirty_rect`，不因两者相等而短路），确保下游 Q-06 `PushOpacityLayer` 与重叠兄弟层叠变化 100% 触发重绘且零残影，且不触发多余的子树矩阵重算。
      - 无任何变更的静态帧 `flush_frame` 严格返回 `[]`。
  - **`O(|Δ_scene|)` 脏子树级联与全拓扑覆盖的 `subtree_world_aabb` 更新**：
    - 维护 `dirty_nodes` 列表与细粒度脏位（`DIRTY_TRANSFORM`、`DIRTY_CHILDREN_TRANSFORM`、`DIRTY_CLIP`、`DIRTY_VISIBLE`、`DIRTY_VISUAL`、`DIRTY_COMPOSITE`、`DIRTY_ORDER`），另维护独立的 `dirty_subtree_bounds_ancestors` 队列（配合每槽位 `DIRTY_SUBTREE_BOUNDS` 去重位）。
    - **原父节点收缩入队**：凡会缩减原父节点子树包围盒的拓扑写操作——包括 `remove_child(old_parent, child)`、`remove_node(child)`（其原 `parent`）、`reparent(child, new_parent)`（其原 `old_parent`）及跨父挂载的 `append_child`/`insert_child`（`child` 已有不同 `old_parent` 时）——均立即将 `old_parent` 标记 `DIRTY_SUBTREE_BOUNDS` 并入队 `dirty_subtree_bounds_ancestors`。
    - `flush_frame` 执行顺序：① 先处理 `pending_detached`（仍离树子树递归发墓碑、移出 `SpatialIndex` 并清空锁存框）；② 对 `dirty_nodes` 筛出根树内无更高级联脏祖先的极大脏根，从父节点已缓存的 `W_children` / `effective_visible` / `children_clip_world_aabb` 出发仅重算受影响子树（`DIRTY_CHILDREN_TRANSFORM` 仅重算自身 `W_children` 并级联子节点，不触发自身 `rendered_world_aabb` 假脏；纯 `DIRTY_VISUAL`/`DIRTY_COMPOSITE`/`DIRTY_ORDER` 不级联子节点矩阵），记录真实重算节点数到 `last_flush_recomputed_nodes()`，增量同步 `SpatialIndex`（非空 `upsert`、空则 `remove`），并把任何 `rendered_world_aabb` 发生变化的节点及其父节点入队 `dirty_subtree_bounds_ancestors`；③ 先为全部带 `DIRTY_COMPOSITE` / `DIRTY_ORDER` 的节点提交锁存的 `old_subtree_world_aabb`，再自底向上按深度降序刷新 `dirty_subtree_bounds_ancestors` 直至 `root`（`subtree_world_aabb(N) = rendered_world_aabb(N) ∪ ⋃ subtree_world_aabb(child)`，仅在单调扩张且非收缩入队时走 `O(1)` 并集快路径，收缩/拓扑变更时扫描直接子节点精确重算，确保脱离的 `old_parent` 至 `root` 绝不残留过期大包围盒），随后为 `DIRTY_COMPOSITE` / `DIRTY_ORDER` 节点提交更新后的 `new_subtree_world_aabb`；④ 调用 `damage.flush(viewport?)` 返回有界多矩形脏区。
  - **面向 Q-05 / Q-06 的无二义性只读访问器**：对外完整暴露 `root`、`contains`、`parent`、`children`、`children_in_paint_order`、`ancestors`、`path_from_root`、`visual`、`rect`、`size`、`content_size`、`first_baseline`、`shaped_text`、`local_transform`、`transform_origin`、`scroll_offset`、`visible`、`is_effectively_visible`、`z_index`、`world_self_transform`、`world_children_transform`、`rendered_world_aabb`、`subtree_world_aabb`，以及三个语义严格分离的世界裁剪只读访问器：
    - `ancestor_clip_world_aabb(id) -> @math.Rect?`：严格位于 `id` 之上的全部祖先裁剪交集（**不含** `id` 自身 `self.clip`，即裁切 `id` 自身墨水框 `rendered_world_aabb` 的有效世界裁剪；`None` 表示无祖先裁剪，`Some(Rect::empty())` 表示被祖先完全裁空）；
    - `self_clip_world_aabb(id) -> @math.Rect?`：`id` 自身 `visual.clip().local_aabb()` 经 `W_self(id)` 变换后的世界包围盒（`ClipShape::None` 返回 `None`）；
    - `children_clip_world_aabb(id) -> @math.Rect?`：`intersect_opt(ancestor_clip_world_aabb(id), self_clip_world_aabb(id))`（**含** `id` 自身 `self.clip`，即向下传递给 `id` 后代的有效世界裁剪）；
    以及空间查询与诊断访问器 `query_point`、`query_rect`、`spatial_index_count`、`validate_spatial_invariants`、`is_dirty`、`last_flush_recomputed_nodes`。
- **理由**：同时保证滚动分离、零残影、原地改色不漏绘、静态帧零开销、`O(|Δ_scene|)` 增量复杂度以及下游 Q-05 命中测试与 Q-06 脏区子树剪枝零修改消费。
- **证据位置**：`prompt/locus.md` Q-04 / Q-05 / Q-06 正文、`src/primitive/visual.mbt` 第 886–919 行、`src/spatial/damage_tracker.mbt` 第 374–392 行。
- **被否替代方案**：每次 `flush_frame` 从 `root` 全树遍历（1,000 节点改 1 叶退化为 `O(N)`）；或在 `set_rect` 时即刻覆盖 `rendered_world_aabb`（同帧第二次移动丢失上一已提交帧的真实像素位置，产生幽灵残影）；或仅用 `record_transition`（同框原地改色会因 `old_r == new_r` 被短路漏绘）。
- **若错的返工后果**：导致幽灵像素残影、原地变色不刷新、或 1,000 节点树单叶更新复杂度退化。

## 4. 风险清单

| 编号 | 不确定的量 | 依赖它的决定 | 消除方式与分支 | 状态 |
|---|---|---|---|---|
| `R-01` | 上游 `src/math`、`src/primitive`、`src/spatial` 及 `.deps/delta` 现有公开接口是否完整覆盖 `src/scene/` 需求，是否存在缺失访问器 | `D-01`、`D-03`、`D-05`、`D-06`、`D-07` | 立项期义务：逐项比对四包 `pkg.generated.mbti` 与 `.deps/delta` 源码。已确认所需符号 100% 就绪，无需修改任何上游包（证据 `evidence/d0/baseline-env-and-delta-audit.txt`）。 | 已退休 |
| `R-02` | 临时干净克隆目录在当前 79 测基线上运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 是否无手工干预三后端全绿 | 验收契约 1–3 | 立项期义务：在 `/tmp/locus-scene-graph-d0-clone-*` 实测冷运行。已三后端 `79/79` 全绿，冷运行 `3343 ms`（证据 `evidence/d0/clean-clone-ci-slice.txt`）。 | 已退休 |
| `R-03` | `O(|Δ_scene|)` 脏根过滤与自底向上 `subtree_world_aabb` 更新、同帧拆卸再挂回、以及滚动分离（`DIRTY_CHILDREN_TRANSFORM`）在复杂嵌套裁剪/隐藏/奇异矩阵场景下是否存在漏算或双倍脏区 | `D-07` | 排入 `M-01`：已完成 1,000 节点单叶重算计数 `== 1`、滚动分离、奇异矩阵、同帧多改+卸载/跨父离树再挂回、裁剪尺寸原地重绘与嵌套裁剪/兄弟收缩对抗验证并在三后端全绿（证据 `evidence/cycle-2/acceptance-c2.txt`）。 | 已退休 |
| `R-04` | `bind_*` / `bind_children_list` 在跨不同 `OwnerScope` 挂载、重复覆盖、手动提前 `remove_node`、外层 `OwnerScope::dispose()` 及 `QueueScheduler` 延迟刷清交错下是否存在 `@delta` `active_scopes`/`active_effects` 泄漏或计数偏移 | `D-03`、`D-05` | 排入 `M-02`：已完成全部 7 类单值绑定与列表绑定跨作用域、30 次重复覆盖 `O(1)` 恒定作用域、`QueueScheduler` 解绑/卸载后刷清、重入回调、`pause_collect_child` 及 8 作用域乱序拆解全路径断言 `scene.diagnostics().is_clean() && rt.diagnostics().is_clean()` 并在三后端全绿（证据 `evidence/cycle-3/acceptance-c3.txt`）。 | 已退休 |
| `R-05` | `src/scene/` 公开接口是否完整支撑下游并行开发的 `src/input/`（Q-05）与 `src/display_list/`（Q-06）零修改消费 | `D-04`、`D-06`、`D-07` | 排入 `M-02`：已逐符号审计 `src/scene/pkg.generated.mbti` 并通过 `src/scene/downstream_test.mbt` 纯黑盒消费测试完整验证 Q-05（命中/裁剪/逆序/穿透/奇异矩阵/祖先冒泡/LCA Hover/IME）与 Q-06（静态零开销/子树剪枝/正序层叠/状态栈/文本图像与世界裁剪访问器）零修改直接消费，三后端全绿（证据 `evidence/cycle-3/acceptance-c3.txt`）。 | 已退休 |

## 5. 验收契约

本任务全部为 **A 类**确定性契约；三份契约共享仓库权威三后端门禁 `bash scripts/ci.sh`（执行前设置 `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH"`，干净克隆时传入 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）。

### 契约 1（对应核心目标 1：无环保留场景树与 `@delta.OwnerScope` 零泄漏生命周期）
- **人口权威来源**：`src/scene/pkg.generated.mbti` 全部树拓扑/作用域/诊断公开符号 + `src/scene/*_test.mbt` 全量测试集 + `scripts/ci.sh` 扫描的全部 `src/**/moon.pkg` 子包。
- **信任基**：MoonBit 1.0 编译器与三后端运行时（`native`/`js`/`wasm-gc`）、`scripts/ci.sh`、只读上游 `@delta` `Runtime::diagnostics()` 与已验收的 `src/math` / `src/primitive` / `src/spatial`。
- **未知即失败**：任何编译警告、未追踪/漂移 `.mbti`、三后端任一失败、`scene.diagnostics().is_clean()` 或 `rt.diagnostics().is_clean()` 为 `false`、或改动超出范围边界均判失败。
- **残余容忍**：`0`（抄自 Task「价值判断」）。
- **资格化方式**：正向与负向对照确定性黑盒测试（环路 `reparent` 负例拦截、已销毁 `OwnerScope` 负例拒绝、重复 `remove_node` 幂等、双路径销毁 `RetainedDiagnostics` 归零断言）。
- **立项真实切片运行**：基线 `056add6` 上运行 `bash scripts/ci.sh`（本机热运行 `708 ms`，干净克隆冷运行 `3343 ms`），处理 `4` 个现有子包 / `79` 个测试：通过 `79`、失败 `0`、未知 `0`（清单：`docs/locus-scene-graph/evidence/d0/clean-clone-ci-slice.txt`）。

### 契约 2（对应核心目标 2：`@delta` 响应式绑定与防 ABA 跨仓布局/`ShapedTextId` 退役）
- **人口权威来源**：`src/scene/pkg.generated.mbti` 全部响应式绑定、布局写入与退役队列符号 + `src/scene/*_test.mbt` 全量测试集 + `scripts/ci.sh`。
- **信任基**：同契约 1。
- **未知即失败**：任一单值/列表绑定失效、`ListPatch` 误拆卸存活兄弟、过期 `user_tag` ABA 漏拦截、`ShapedTextId` 同值误退役或替换/销毁漏退役、或三后端任一测试失败均判失败。
- **残余容忍**：`0`（抄自 Task「价值判断」）。
- **资格化方式**：正向与负向对照确定性黑盒测试（`Atom`/`Computed`/内联闭包/`QueueScheduler` 同步、5 类 `ListPatch` 增量与环路/死句柄负例、同帧槽位复用过期 `user_tag` 负例拦截、`ShapedTextId` 替换/同值/销毁退役全覆盖）。
- **立项真实切片运行**：同契约 1 基线切片（`79/79` 通过，`0` 失败，`0` 未知；冷运行单位成本 `3.34 s / 完整三后端 CI`，证据：`docs/locus-scene-graph/evidence/d0/clean-clone-ci-slice.txt`）。

### 契约 3（对应核心目标 3：双矩阵分裂律、零幽灵像素帧锁存与 `O(|Δ_scene|)` 帧级增量同步）
- **人口权威来源**：`src/scene/pkg.generated.mbti` 全部双矩阵/坐标换算/`flush_frame`/只读访问与空间查询符号 + `src/scene/*_test.mbt` + `src/scene/downstream_test.mbt` + `scripts/ci.sh` + `origin main` 同步状态。
- **信任基**：同契约 1。
- **未知即失败**：1,000 节点单叶重算计数超出 `O(|Δ_scene|)`、滚动导致自身背景/裁剪框偏移、同帧多改/卸载/离树旧渲染区漏入脏区、原地改色漏入脏区、静态帧输出非空脏区、奇异矩阵产出 `NaN`/`Infinity`、或 `origin/main` 未同步均判失败。
- **残余容忍**：`0`（抄自 Task「价值判断」）。
- **资格化方式**：正向与负向对照确定性黑盒测试 + 1,000 节点规模复杂度计数断言 + Q-05/Q-06 下游只读消费模式模拟测试 + 干净克隆 `bash scripts/ci.sh` 三后端全绿核验。
- **立项真实切片运行**：同契约 1 基线切片（`79/79` 通过，`0` 失败，`0` 未知；冷运行单位成本 `3.34 s`，证据：`docs/locus-scene-graph/evidence/d0/clean-clone-ci-slice.txt`）。

## 6. 圈计划

### M-01：竖切片——无环保留场景树、双矩阵运动学、`O(|Δ_scene|)` 帧锁存 `flush_frame` 与节点 `OwnerScope` 生命周期
- **状态**：`已完成`
- **可观察结果**：`src/scene/` 可独立编译并在三后端通过全部树拓扑、环路拦截、稳定 `z_index`、祖先链、显式/环境 `OwnerScope` 节点生命周期、双矩阵分裂律（滚动容器背景/裁剪不动而子节点与 IME `local_to_world_rect` 精确平移）、零幽灵像素帧锁存、`O(|Δ_scene|)` 1,000 节点单叶重算计数断言及 `SpatialIndex`/`DamageTracker` 帧级增量同步测试。
- **覆盖的 Task 要求**：`REQ-01`、`REQ-02`、`REQ-03`（节点作用域生命周期与 `RetainedDiagnostics` 骨架）、`REQ-07`、`REQ-08`、`REQ-09`。
- **前置里程碑**：无。
- **验收命令**：`bash scripts/update-mbti.sh && bash scripts/ci.sh`（干净克隆上运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`），并核查 `git status` 改动仅限 `src/scene/` 与 `docs/locus-scene-graph/`、源码零 `extern`、`.deps/delta` 零改动。
- **退休的风险**：`R-03`。
- **进度量**：`requirements_verified(up)`（范围 `0..10`，本里程碑目标 `0 -> 6`，对应 `REQ-01, 02, 07, 08, 09` 完整确立 + `REQ-03` 节点部分确立并由 `M-02` 收口，计 `5` 项完全确立的 REQ：`0 -> 5`）。
- **估算圈数及依据**：`1` 圈（参考前序同仓任务 Q-01/Q-02/Q-03 实测：工作者 `~5.3–8.5 min/步`，验收者 `~2.7–3.0 min/圈`，本里程碑核心数据结构与运动学闭环可一次工作会话完成并提交检查点）。
- **量反映不了的完成条件**：1,000 节点树改单叶节点 `last_flush_recomputed_nodes() == 1`；滚动容器滚动时自身 `rendered_world_aabb` 与 `self_clip_world_aabb` 纹丝不动且不发自身假脏区；同帧连续移动+改阴影+卸载/离树旧渲染区 100% 被 `flush_frame` 脏矩形覆盖；静态帧返回 `[]`；奇异矩阵 `world_to_local_point` 返回 `None` 零 `NaN`；已销毁 `OwnerScope` 拒绝分配零存活计数污染；`git push origin main` 已同步。
- **初始步划分**：
  - `M-01 / Step 1`：新建 `src/scene/`（`moon.pkg`、`types.mbt`、`scene_graph.mbt`、`kinematics.mbt`）与对应黑盒测试（`scene_graph_test.mbt`、`kinematics_test.mbt`），跑通 `bash scripts/update-mbti.sh && bash scripts/ci.sh` 并自查提交检查点（标 `待审`）。

### M-02：`@delta` 单值/列表响应式绑定、防 ABA 跨仓布局/`ShapedTextId` 退役接缝与下游 Q-05/Q-06 消费终验
- **状态**：`已完成`
- **可观察结果**：`src/scene/` 完整具备 7 类单值响应式闭包绑定（`Atom`/`Computed`/内联闭包/`QueueScheduler`）、`bind_children_list` 全部 5 类 `ListPatch` 增量消费（存活兄弟零拆卸）、按 `SceneNodeId` 与 64 位 `user_tag`（ABA 拦截）的单点/批量布局写入、`ShapedTextId` 替换/卸载确定性退役队列、跨作用域双路径双重 `RetainedDiagnostics` 归零断言，以及覆盖 Q-05（`src/input/`）与 Q-06（`src/display_list/`）全部消费契约的 `downstream_test.mbt`，全部通过三后端门禁并同步 `origin main`。
- **覆盖的 Task 要求**：`REQ-03`（完整）、`REQ-04`、`REQ-05`、`REQ-06`、`REQ-10`。
- **前置里程碑**：`M-01`。
- **验收命令**：`bash scripts/update-mbti.sh && bash scripts/ci.sh`（干净克隆上运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`），核查 `src/scene/pkg.generated.mbti` 零漂移、范围边界合规及 `origin/main` 同步一致。
- **退休的风险**：`R-04`、`R-05`。
- **进度量**：沿用 `requirements_verified(up)`（本里程碑目标 `5 -> 10`）。
- **估算圈数及依据**：`1` 圈（同上实测单位成本：工作者 `~6–8 min/步`，验收者 `~2.7–3.0 min/圈`）。
- **量反映不了的完成条件**：`bind_*` 重复覆盖/手动 `remove_node`/外层 `OwnerScope::dispose()` 全路径下严格满足 `scene.diagnostics().is_clean() && rt.diagnostics().is_clean()`；`RxList` `Splice`/`Reorder` 存活兄弟零拆卸且矩阵重算计数为 `0`；同帧槽位复用后过期 `user_tag` 写入 100% 拦截且不污染目标槽位与退役队列；`ShapedTextId` 同值不误退役、异值替换与节点/子树销毁退役队列精确排空；`downstream_test.mbt` 完整验证 Q-05/Q-06 全部只读契约；`git push origin main` 已同步。
- **初始步划分**：
  - `M-02 / Step 1`：新增 `src/scene/reactive.mbt`、`src/scene/layout_seam.mbt` 及黑盒测试 `reactive_test.mbt`、`layout_seam_test.mbt`、`downstream_test.mbt`，更新 `src/scene/pkg.generated.mbti`，通过 `bash scripts/ci.sh` 并自查提交检查点（标 `待审`）且推送 `origin main`。

## 7. 估算与硬预算

- **预计总圈数 `C`**：`2`（`M-01` 预计 `1` 圈 + `M-02` 预计 `1` 圈；假设每步一次工作会话内完成且不触发结构性返工，单位成本取自本仓前序任务 Q-03/Q-02 终止总结实测值：工作者 `~5.3–8.5 min/步`、验收者 `~2.7–3.0 min/圈`、干净克隆三后端 `ci.sh` 冷运行实测 `3.34 s`、历史复评频率 `0.0`）。
- **下一次估算核对点**：`Cycle 1` 验收结束时，对照 `M-01` 实际耗时、缺陷卡片数与 `requirements_verified` 增量核对 `C = 2` 是否仍成立。
- **用户硬预算**（与估算独立，不随估算上调）：
  - 付费验证硬预算上限：`0 美元`（来源：Task「价值判断」与 `prompt/locus.md`「各项共同约定」）；已用量：`0 美元`。
  - 时间/圈数硬限额：无（任务无人值守运行至完成或独立评审裁定停止）。
