```text
status: 已完成
design-round: 0/3
cycle: 4/4
current-milestone: M-04
milestones: 4/4
risks: 5/5
progress: requirements_verified(up): 0, 3, 5, 8, 9
reentries: 0
next-step: 无（任务已完成）
```

# 设计文档：渲染平面分区、多平面脏区追踪与子树/平面级命中测试

## 1. 背景与基线

- **Git 基线**：分支 `locus-render-planes-and-subtree-hit-test`，起始 commit `97697e997c1a66df702732f28ad4c38770529773`（从 `main` 切出），工作树除本任务文档目录 `docs/locus-render-planes-and-subtree-hit-test/` 外严格干净。
- **基线门禁实测**（证据：`docs/locus-render-planes-and-subtree-hit-test/evidence/d0/baseline-ci.log`、`evidence/d0/package-slice-counts.log`、`evidence/d0/unit-cost-samples.log`）：
  - 全仓 7 个包（`find ./src -name 'moon.pkg' | sort`：`./src`、`./src/math`、`./src/primitive`、`./src/spatial`、`./src/scene`、`./src/input`、`./src/display_list`）及 `README.mbt.md` doctests。
  - `bash scripts/ci.sh` 全绿：Formatting 零漂移、`.mbti` 零漂移、三后端（`native` / `js` / `wasm-gc`）`moon check --deny-warn` 零警告、`moon test` 全量 `188/188` 通过（其中 `scene` 31、`display_list` 27、`input` 26、根包 `src` 26、`primitive` 29、`math` 28、`spatial` 21），`.deps/delta` 零改动。
- **当前源码核实事实**：
  1. `src/scene/types.mbt:213` 仅持有单一 `priv damage : @spatial.DamageTracker`；`src/scene/kinematics.mbt:831` 现有待处理状态查询接口为 `SceneGraph::is_dirty(Self) -> Bool`；树结构变更接口为 `append_child`、`insert_child`、`reparent`、`remove_child`、`remove_node`（`src/scene/scene_graph.mbt:209-467`）。
  2. `src/display_list/types.mbt:261-263` 的 `DisplayListConfig` 仅含 `pixel_snap_scale : Double?`；`src/display_list/builder.mbt:404-444` 固定从 `scene.root()` 全树遍历；线协议常量为 `WIRE_MAGIC = 0x5344434CU`（`"LCDS"`，需求口语中称 `"LCUS"`），本任务严格不改动线协议格式与 `wire_*.mbt`。
  3. `src/input/hit_testing.mbt:94-97,425-454` 的 `HitTestOptions` 仅含 `tolerance` 与 `use_spatial_index`；`src/primitive/visual.mbt:468-531` 已确认 `BoxVisual::new(fill=Paint::None)` 的 `local_ink_bounds` 为 `Rect::empty()`（不进 `SpatialIndex`），而 `contains_local_point` 对非空 `box_size` 精确命中，且 `hit_test_walk` 不按 `opacity == 0.0` 过滤，故无墨水透明 `DismissScrim` 只需在非 `SpatialIndex` 路径上以 `subtree_root` / `subtree_plane_mask` 剪枝即可实现 `O(1)/O(K)` 精确命中。
  4. `src/README.mbt.md` 为指向 `../README.mbt.md` 的符号链接，修改 `README.mbt.md` 时保留该符号链接即可确保 `scripts/ci.sh` `[0/7]` 字节一致校验通过。

## 2. 目标与完成定义

| Task 条目 | 性质 | 确立方式与承重关系 |
|---|---|---|
| 核心目标 1 / `REQ-01` | A 类 | `scene` 单测验证 `BASE_PLANE = 0`、`set_plane`/`plane_override`/`effective_plane`/`bind_plane`/`unbind_plane`/`create_node(..., plane?)` 继承、覆盖、回落与无效句柄安全返回。 |
| 核心目标 1、2、3 / `REQ-02` | A 类 | `scene` / `display_list` / `input` 单测验证 `subtree_plane_mask`（`0..62` 精确位 + `bit 63` 溢出位）与 `subtree_may_contain_plane` 在增删、`reparent`、`set_plane`、脏态与 10,000 基底 + 5 浮层下的无漏报与 `O(1)` 剪枝计数。 |
| 核心目标 1 / `REQ-03` | A 类 | `scene` 单测验证多平面独立 `DamageTracker` 零污染、墓碑精确归属旧 `committed_plane`、跨平面容器 `DIRTY_COMPOSITE`/`DIRTY_ORDER`/`DIRTY_CLIP` 归因、`mark_plane_full_viewport_dirty`（含空/刚清空平面及回收空追踪器）、`mark_full_viewport_dirty`、`flush_frame_by_plane`、向后兼容 `flush_frame`/`is_dirty`、`dispose()` 双诊断严格归零。 |
| 核心目标 2 / `REQ-04`、`REQ-05` | A 类 | `display_list` 单测验证 `DisplayListConfig::{new, with_plane, plane}`、`build_display_list_for_plane`、`build_display_list_with_stats_for_plane`、非目标平面祖先 transform/scroll/clip/opacity/blend 状态栈平衡（`validate_stack_balance`）、空分支零指令回滚、单平面像素等价、10,000 基底 `visited_nodes` `O(K)`、空脏区 `is_noop`、仅墓碑 `has_damage && !has_ops`、线协议零改动与 roundtrip 通过。 |
| 核心目标 3 / `REQ-06` | A 类 | `input` 单测验证 `HitTestOptions::{new, with_plane, plane}`、`hit_test_subtree*`、`hit_test_plane*`、`O(depth)` 祖先门禁（存活/挂载/可见/`tests_children`/可逆矩阵/祖先裁剪）、完整 `root->target` `path`、圆角/矢量路径/奇异矩阵/`PointerEvents`/无墨水 `DismissScrim` 命中与空白穿透、`use_spatial_index` 平面/子树隔离、10,000 基底 `O(1)/O(K)` 访问计数。 |
| 核心目标 1–3 / `REQ-07`、`REQ-08` | A + B 类 | 根门面 `src/facade.mbt` 重导出 + 根包双平面端到端集成测试 + `README.mbt.md` doctest + `bash scripts/update-mbti.sh` + `bash scripts/ci.sh` 全仓三后端零警告全绿且 `.deps/delta` 零改动。 |
| 核心目标 3 / `REQ-09` | A + B 类 | 合入最新 `origin/main`（`--no-edit`）、推送并创建 PR、GitHub Actions `ubuntu-latest` 与 `macos-latest` 全绿、`gh pr merge --merge`（不传 `--delete-branch`），验收者在远端 `origin/main` 独立干净临时克隆上执行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh` 通过。 |

**完成定义**：全部 3 份核心目标验收契约通过、风险 `R-00..R-04` 全部退休、里程碑 `M-01..M-04` 全部为 `已完成`。

## 3. 决定登记

- **`D-01`（可继承平面模型与 `committed_plane` 帧锁存）**
  - **结论**：在 `@locus/scene` 导出 `pub const BASE_PLANE : Int32 = 0`；每个 `NodeSlot` 增加 `mut plane_override : Int32?`、`mut effective_plane : Int32`、`mut committed_plane : Int32`、`mut bind_plane : ValueBindingSlot?`（并在 `ValueBindingKind` 新增 `Plane`）。`SceneGraph` 提供 `set_plane(self, id, plane : Int32?) -> Bool`、`plane_override(self, id) -> Int32?`（对无效句柄返回 `None`，有效句柄返回 `slot.plane_override`；另提供 `effective_plane(self, id) -> Int32?`，有效句柄返回 `Some(p)`、无效句柄返回 `None`）、`bind_plane` / `unbind_plane`、`create_node(..., plane~ : Int32? = None)`。`committed_plane` 仅在 `flush_frame_by_plane`（`flush_subtree` / `clear_detached_subtree`）提交时与 `rendered_world_aabb` 同步锁存；`remove_node`、`clear_detached_subtree` 与跨平面过渡始终将旧 `rendered_world_aabb` 墓碑写入 `slot.committed_plane`，将新 `rendered_world_aabb` 写入新 `effective_plane`。
  - **理由**：即使同一帧内连续调用 `set_plane(n, Some(2))`、`set_plane(n, Some(0))` 或 `reparent` 后再 `remove_node(n)`，屏幕上次实际绘制像素仍在 `committed_plane` 上；帧锁存与 `rendered_world_aabb` 同构，根除跨平面残影与误写中间平面脏区。
  - **证据位置**：`src/scene/types.mbt:112-148`、`src/scene/scene_graph.mbt:241-243`、`src/scene/kinematics.mbt:532-564`。
  - **被否的替代方案**：在 `set_plane` 时立即写脏区并修改 `effective_plane` 不锁存 `committed_plane`（会在帧内多次修改或移除时把墓碑写入错误平面，并违背既有 `rendered_world_aabb` 帧锁存不变量）。
  - **若错的返工后果**：需返工 `M-01` 的 `NodeSlot` 与 `flush_subtree` 脏区逻辑，但不影响 `M-02`/`M-03` 公开 API。

- **`D-02`（`subtree_plane_mask : UInt64` 与脏态无漏报剪枝机制）**
  - **结论**：定义 `plane_bit(plane : Int32) -> UInt64`：当 `0 <= plane && plane < 63` 时返回 `1UL << plane`，其余平面（`< 0` 或 `>= 63`）返回溢出位 `1UL << 63`（`PLANE_MASK_OVERFLOW`）。每个 `NodeSlot` 维护 `mut subtree_plane_mask : UInt64` 与脏位 `DIRTY_PLANE = 1 << 9`、`DIRTY_SUBTREE_PLANES = 1 << 10`（及 `dirty_subtree_planes_ancestors` 或复用同深度桶自底向上刷新）。在 `set_plane` 与跨父 `insert_child` 时，立即将新平面位沿祖先链 `O(depth)` 向上 OR 进 `subtree_plane_mask` 并置 `DIRTY_PLANE`（同时入队祖先精确刷新以在 `flush_frame` 收缩过期旧位）；`SceneGraph` 暴露 `subtree_may_contain_plane(self, id, plane : Int32) -> Bool` 与 `has_dirty_plane(self, id) -> Bool`（检查 `(slot.dirty_flags & DIRTY_PLANE) != 0`）。遍历器（`display_list` / `input`）携带 `ancestor_plane_dirty : Bool`：遇到 `has_dirty_plane(node)` 时置为 `true` 对该子树关闭掩码剪枝并改读实时 `effective_plane`，而其余全部干净基底子树仍以 `O(1)` 被掩码剪枝。
  - **理由**：以单字 `UInt64` 零堆分配实现常用 63 个平面精确 `O(1)` 剪枝、任意 `Int32` 平面无漏报溢出回退，且在**未 `flush_frame` 的脏态**下对新设平面/新挂子树零漏报、对 10,000 个无关干净基底节点仍保持 `O(1)` 跳过。
  - **证据位置**：`src/scene/kinematics.mbt:720-801`、`src/display_list/builder.mbt:244-274`、`src/input/hit_testing.mbt:328-422`。
  - **被否的替代方案**：(1) 仅在 `flush_frame` 更新掩码且脏态全图退化关闭剪枝（若帧内修改基底颜色或挂接一个浮层节点就令浮层命中退化为 `O(N)`）；(2) 每节点维护 `Map[Int32, Int32]` 平面计数（每个节点额外分配哈希表，违背 10,000 节点轻量 Arena 内存模型）。
  - **若错的返工后果**：影响 `M-01` 的掩码维护与 `M-02`/`M-03` 的剪枝判定；若在 `M-01` 内彻底验证则零跨里程碑返工。

- **`D-03`（按平面物理隔离 `DamageTracker`、容器跨平面脏区归因与空追踪器回收）**
  - **结论**：`SceneGraph` 用 `priv damage_config : @spatial.DamageConfig`、`priv plane_damages : Map[Int32, @spatial.DamageTracker]` 与 `priv mut full_viewport_all_planes : Bool` 替代单一 `damage`。
    - 节点自身变更、`remove_node`、`clear_detached_subtree` 均通过 `record_plane_dirty_rect(plane, rect)` / `record_plane_removal(plane, rect)` 路由至对应平面的独立追踪器（按需懒创建，共享 `self.damage_config`）。
    - 对 `subtree_damage_nodes`（含 `DIRTY_COMPOSITE`、`DIRTY_ORDER`、带子节点 `DIRTY_CLIP`）：
      - **Step 2 前**记录更新前脏区（使用更新前 `subtree_plane_mask` 与 `rendered_world_aabb`/`committed_plane`）：若 `subtree_plane_mask` 仅含单一非溢出位 `p`，`O(1)` 向平面 `p` 记入 `slot.subtree_world_aabb`；若跨多平面或含溢出位，则遍历该容器子树，仅将非空 `rendered_world_aabb` 精确记入各自 `committed_plane`（避免无墨水 `plane = 0` 容器改 `opacity` 时污染 `plane = 0`）；
      - **Step 3b 后**按同样规则对更新后的 `subtree_world_aabb` / `effective_plane` 记录更新后脏区。
    - `mark_plane_full_viewport_dirty(plane)` 仅标记该平面追踪器 `mark_full_viewport()`；`mark_full_viewport_dirty()` 置 `full_viewport_all_planes = true`，在 `flush_frame_by_plane` 时收集 `BASE_PLANE`、`plane_damages` 已有键及 `root` 子树存活平面（`0..62` 由 `root.subtree_plane_mask` `O(1)` 提取，含溢出位时扫描活跃槽位获取精确平面号）并逐一标记全视口脏。
    - 每次 `flush_frame_by_plane` 完成后清空/移除所有空追踪器，防止长期运行中短暂平面号造成 `Map` 无限增长。
  - **理由**：彻底物理隔离不同平面脏区与墓碑，同时保证容器 `opacity`/`blend_mode`/`clip`/`z_index` 变更既不漏伤跨平面子孙也不误伤无墨水平面。
  - **证据位置**：`src/scene/kinematics.mbt:655-718,803-837`、`src/spatial/damage_tracker.mbt:297-482`。
  - **被否的替代方案**：把 `subtree_damage_nodes` 整个 `subtree_world_aabb` 仅记入容器自身 `effective_plane`（当 `plane = 0` 容器修改 `opacity` 或 `clip` 包裹 `plane = 1` 子节点时会导致 `plane = 1` 漏绘！）。
  - **若错的返工后果**：容器跨平面脏区缺陷仅局限在 `M-01` 内部 `kinematics.mbt` 修复。

- **`D-04`（`flush_frame_by_plane` 与向后兼容 `flush_frame`）**
  - **结论**：`SceneGraph::flush_frame_by_plane(self, viewport? : @math.Rect) -> Map[Int32, Array[@math.Rect]]` 按升序平面号依次 flush 各活跃平面追踪器，仅将返回非空 `Array[@math.Rect]` 的平面写入结果 `Map`（无脏区平面不出现，`by_plane.get(p).unwrap_or([])` 为空，静态帧返回空 `Map`）。既有 `SceneGraph::flush_frame(self, viewport? : @math.Rect) -> Array[@math.Rect]` 复用 `flush_frame_by_plane(viewport?)`：结果 `Map` 为空返回 `[]`；恰有 1 个平面直接返回该平面矩形数组（零额外开销，与既有单平面 100% 字节等价）；有 `>= 2` 个平面时通过共享 `self.damage_config` 的临时 `DamageTracker` 合并输出（严格遵守 `max_rects` 与确定性排序）。`is_dirty()` 返回脏队列、挂起分离队列、`full_viewport_all_planes` 或任意平面追踪器非空/全视口脏的并集。
  - **理由**：确定性升序键保障三后端（`native` / `js` / `wasm-gc`）迭代顺序一致；`flush_frame` 复用同一核心路径消除多副本漂移。
  - **证据位置**：`src/scene/kinematics.mbt:611-837`。
  - **被否的替代方案**：为未变更的存活平面也填入空数组 `[]`（增加宿主判空噪音且与需求「无脏区的平面返回空或不产生非空矩形」相比不如仅含非空脏平面简洁明确）。
  - **若错的返工后果**：低风险，仅影响 `flush_frame_by_plane` 返回约定（`M-01` 锁定后由 `M-03` 集成测试消费）。

- **`D-05`（`@locus/display_list` 按平面过滤与祖先状态栈平衡）**
  - **结论**：扩展 `DisplayListConfig` 增加 `priv plane : Int32?`（默认 `None`），提供 `DisplayListConfig::new(pixel_snap_scale~ : Double? = None, plane~ : Int32? = None)`、`with_plane(self, plane : Int32?) -> DisplayListConfig`、`plane(self) -> Int32?`（既有 `default()`、`with_pixel_snap(scale)`、`pixel_snap_scale()` 100% 兼容）。新增 `build_display_list_for_plane(scene, plane : Int32, damage_rects, config~ : DisplayListConfig = DisplayListConfig::default()) -> DisplayFrame` 与 `build_display_list_with_stats_for_plane(...)`（将 `config.with_plane(Some(plane))` 委托至 `build_display_list_with_stats`）。在 `visit_node` 中：
    1. 若 `target_plane = Some(tp)` 且 `!ancestor_plane_dirty && !scene.subtree_may_contain_plane(node, tp)`，立即递增 `culled_subtrees` 并返回 `false`（不递增 `visited_nodes`，`O(1)` 跳过无关子树）；
    2. 仅当 `target_plane` 为 `None` 或 `scene.effective_plane(node) == Some(tp)` 时调用 `emit_self_visual`；
    3. 无论当前节点是否属于 `target_plane`，均沿用既有 `PushTransform` / `PushOpacityLayer` / `PushClip*` / `PushTransform(-scroll)` 压栈与 `truncate_ops` 空分支回滚机制，确保目标平面子树完整继承所有祖先变换、滚动、裁剪与不透明度/混合图层且指令栈严格 LIFO 平衡。
    4. 完全不改动 `wire_types.mbt`、`wire_encode.mbt`、`wire_decode.mbt`。
  - **理由**：复用单一 `visit_node` 引擎消除双实现漂移；`truncate_ops` 天然保证无发射分支零指令且已发射分支严格栈平衡。
  - **证据位置**：`src/display_list/types.mbt:259-294`、`src/display_list/builder.mbt:244-444`。
  - **被否的替代方案**：从目标平面子节点直接向根反推扁平矩阵并重放祖先裁剪（无法表达任意嵌套 `PushOpacityLayer` 混合隔离与祖先多级 `PushClipPath`/`PushClipRoundedRect`，且会与单平面全树渲染语义分叉）。
  - **若错的返工后果**：局限于 `M-02` `builder.mbt`。

- **`D-06`（`@locus/input` 子树与平面作用域 `O(1)/O(K)` 精确几何命中）**
  - **结论**：扩展 `HitTestOptions` 增加 `priv plane : Int32?`（默认 `None`），提供 `HitTestOptions::new(tolerance~ : Double? = None, use_spatial_index~ : Bool = false, plane~ : Int32? = None)`、`with_plane(self, plane : Int32?) -> HitTestOptions`、`plane(self) -> Int32?`。新增：
    - 子树族：`hit_test_subtree`、`hit_test_subtree_xy`、`hit_test_subtree_with_stats`、`hit_test_subtree_xy_with_stats`、`hit_test_all_subtree`、`hit_test_xy_all_subtree`；
    - 平面便捷族：`hit_test_plane`、`hit_test_plane_xy`、`hit_test_plane_with_stats`、`hit_test_plane_xy_with_stats`、`hit_test_plane_all`、`hit_test_plane_xy_all`（委托 `options.with_plane(Some(plane))`）。
    执行内核 `hit_test_exec_from(scene, subtree_root, world_pos, options, collect_all)`：
    1. `O(depth)` 获取 `chain = scene.path_from_root(subtree_root)`，若 `chain.is_empty() || chain[0] != scene.root()` 立即返回 `([], 0)`；
    2. 逐个校验严格祖先 `chain[0 .. len-1]`：`visible == true`、`pointer_events().tests_children() == true`、`world_to_local_point` 可逆且有限、`clip.contains_local_point(local_pos, tolerance?) == true`，同步累加 `ancestor_plane_dirty` 并将 `{ node, local_pos }` 压入 `path_stack`（任何一项不满足立即返回 `([], 0)`）；
    3. 若 `target_plane = Some(tp)` 且 `!ancestor_plane_dirty && !scene.subtree_may_contain_plane(subtree_root, tp)`，直接 `O(1)` 返回 `([], 0)`；
    4. 若 `options.use_spatial_index && !scene.is_dirty()`，`build_pruned_adjacency_scoped(scene, subtree_root, world_pos, target_plane)` 仅保留落在 `subtree_root` 子树内且匹配 `target_plane` 的空间候选；
    5. `hit_test_walk` 进入前优先按 `subtree_may_contain_plane` `O(1)` 剪枝（不递增 `visited`），仅在节点匹配 `target_plane` 时测试 `test_self_narrow_phase`，完整复用既有圆角/路径/奇异矩阵/`PointerEvents`/无墨水 `DismissScrim` 逻辑，产出与全树 `hit_test` 一致的完整 `root->target` `HitTestResult.path`。
  - **理由**：默认 `use_spatial_index = false` 结合 `subtree_root` 与 `subtree_plane_mask` 同时满足无墨水 `DismissScrim` 精确命中与 `O(1)/O(K)` 复杂度，且 `PointerRouter::dispatch` 经 `HitTestOptions` 自动支持平面作用域。
  - **证据位置**：`src/input/hit_testing.mbt:88-547`、`src/primitive/visual.mbt:468-531`。
  - **被否的替代方案**：要求宿主开启 `use_spatial_index = true` 或在 `SpatialIndex` 中写入无墨水节点（前者会漏检无墨水 `DismissScrim`，后者会污染渲染脏区/空间查询语义）。
  - **若错的返工后果**：局限于 `M-03` `hit_testing.mbt`。

- **`D-07`（根门面重导出、`.mbti` 同步与 `README.mbt.md` 一致性）**
  - **结论**：`src/facade.mbt` 重导出 `BASE_PLANE`、`build_display_list_for_plane`、`build_display_list_with_stats_for_plane` 及全部 `hit_test_subtree*` / `hit_test_plane*` 函数；`README.mbt.md` 新增双平面三明治渲染与子树/平面命中 `mbt check` 示例，保留 `src/README.mbt.md -> ../README.mbt.md` 符号链接；每步接口变动后统一运行 `bash scripts/update-mbti.sh` 刷新并提交 `.mbti`。
  - **理由**：与上游下游 `prism`/`basis` 单入口导入 `@locus` 的契约一致，且 `scripts/ci.sh` 强校验 `README.mbt.md` doctest 与全仓 `.mbti`。
  - **证据位置**：`src/facade.mbt:46-101`、`scripts/ci.sh:20-65`。
  - **被否的替代方案**：不重导出到根门面，要求下游直接导入内部子包（违背根门面统一入口惯例与 Task `REQ-07`）。
  - **若错的返工后果**：低，仅在 `M-03` 增补重导出。

- **`D-08`（MoonBit 三后端测试纪律）**
  - **结论**：不编写 `test "panic ..."`（前序任务实证 MoonBit `native` 后端将其判为 `unsupported`）；全部边界行为通过 `Bool` / `Option` / `Result` / `Array` / `Map` 确定性返回值断言，确保 `native`、`js`、`wasm-gc` 三后端 100% 同构全绿。
  - **理由**：消除历史已知逃逸陷阱，确保 `bash scripts/ci.sh` 一次通过。
  - **证据位置**：`docs/locus-wire-view-and-ci-hardening/retro.md` 总结第 1 条改进建议。
  - **被否的替代方案**：使用 `test "panic"` 测异常分支（导致 `native` 后端失败）。
  - **若错的返工后果**：仅影响单个测试用例写法。

## 4. 风险清单

| 编号 | 状态 | 不确定的量 | 依赖它的决定 | 消除方式与分支 |
|---|---|---|---|---|
| `R-00` | **已退休** | 基线三后端健康度、现有符号命名（`is_dirty`/`insert_child`/`WIRE_MAGIC`）、无墨水 `BoxVisual::contains_local_point` 语义及 `src/README.mbt.md` 软链 | `D-01`, `D-05`, `D-06`, `D-07` | 已在立项期 `d0` 通过 `bash scripts/ci.sh`（188/188 × 3 后端）与源码核验退休，证据：`evidence/d0/baseline-ci.log`、`src/primitive/visual.mbt:468-531`。 |
| `R-01` | **已退休** | 帧内多次 `set_plane` + `reparent` + `remove_node`、以及跨平面容器 `DIRTY_COMPOSITE`/`DIRTY_ORDER`/`DIRTY_CLIP` 交互时，旧墓碑与新包围盒是否 100% 精确归属各平面且零交叉污染 | `D-01`, `D-03`, `D-04` | 已在 `Cycle 1`（提交 `bceb391`）通过 `src/scene/render_planes_test.mbt` 及验收者干净克隆对抗探针（含同帧改平面+隐藏、reparent 至分离父节点、同 AABB 圆角裁剪切换等）三后端全绿退休。 |
| `R-02` | **已退休** | 脏态（未 `flush_frame`）和 10,000 基底节点 + 5 浮层节点场景下，`subtree_plane_mask` 增删/改平面/收缩是否始终无漏报且维持 `O(1)` 剪枝与线性有界 flush 耗时 | `D-02` | 已在 `Cycle 1`（提交 `bceb391`）通过 `src/scene/render_planes_test.mbt`（含深层脏态继承、无墨水节点掩码收缩、溢出平面 `-1`/`63`/`1000`/`Int32` 极值与 10,000 基底 + 5 浮层剪枝测试）三后端全绿退休。 |
| `R-03` | **已退休** | 非目标平面祖先同时存在旋转/缩放 `Transform2D`、`scroll_offset`、`ClipShape`（含圆角/路径）与 `opacity < 1.0` / 非 `Normal` `blend_mode` 时，按平面 `DisplayFrame` 是否严格栈平衡、空分支零指令回滚且与全树渲染几何等价 | `D-05` | 已在 `Cycle 2`（提交 `34c659a`）通过 `src/display_list/render_planes_test.mbt`（含三层非目标状态祖先、交错平面桥接、7 类空分支回滚、未 flush 脏平面及 10,000 基底 + 5 浮层 `O(K)` 剪枝）及验收者干净克隆对抗探针（含未 flush `set_plane(None)` 继承、带状态 `root()` 祖先、clip 脱靶回滚与溢出平面 `O(1)` 剪枝）三后端全绿退休。 |
| `R-04` | **已退休** | `hit_test_subtree*` / `hit_test_plane*` 在无墨水 `DismissScrim`、复杂祖先门禁（不可见/`BoxOnly`/裁剪外/奇异矩阵）、`use_spatial_index=true` 及 10,000 基底节点下的 `O(1)/O(K)` 访问计数与 `root->target` 完整路径一致性 | `D-06` | 已在 `Cycle 3`（提交 `c679543`）通过 `src/input/render_planes_test.mbt`、`src/render_planes_e2e_test.mbt`、`README.mbt.md` doctest 及验收者干净克隆对抗探针（含未 flush 深层跨平面 `reparent`、未 flush 祖先隐藏/奇异矩阵门禁、`subtree_root` 自身裁剪与 `BoxOnly`、`use_spatial_index=true` 跨平面 `z_index` 平局排序、`PointerRouter::sync_hover` 平面过滤与 10,000 基底 + 双溢出平面 `-42`/`200` `O(K)` 剪枝）三后端全绿退休。 |

## 5. 验收契约

### 契约 C-01（对应核心目标 1：可继承渲染平面分区与多平面物理隔离脏区追踪）

- **性质**：A 类（功能行为、跨平面零污染/零残影与复杂度断言）+ B 类（`src/scene` 接口、格式与三后端零警告门禁）。
- **人口的权威来源**：A 类为 `src/scene/*_test.mbt` 全部测试（含新增平面与多平面脏区全场景单测）；B 类为 `find ./src -name 'moon.pkg'` 全部 7 个包及其 `pkg.generated.mbti` 与 `.deps/delta` 只读树。
- **信任基**：MoonBit `1.0` 编译器与标准库、`fluxionlab/delta` 只读契约、`scripts/{ci,ensure-deps,update-mbti}.sh`。
- **未知即失败**：任何新增或既有测试失败、跳过、编译警告、`.mbti` 漂移或 `RetainedDiagnostics` / `@delta.Runtime::diagnostics()` 非零均判失败。
- **残余容忍**：`0`（与 Task「价值判断」一致）。
- **适用条件与探索边界**：覆盖 `BASE_PLANE = 0`、`1..62`、溢出平面（`< 0` 与 `>= 63`）、未 flush 脏态与已 flush 干净态、单/多平面容器 `DIRTY_COMPOSITE`/`DIRTY_ORDER`/`DIRTY_CLIP`、帧内多次 `set_plane`+`reparent`+`remove_node`/`remove_child`、空/刚清空平面 `mark_plane_full_viewport_dirty` 与追踪器回收、10,000 基底 + 5 浮层节点、`dispose()` 双诊断归零；全部断言在三后端全绿且零未决阻塞项时结束。
- **资格化方式**：既有 188 项测试 + 新增正反对照回归测试（构造跨平面污染、误平面墓碑、脏态漏报等已知错误形态时对应断言必红，正确实现后全绿）。
- **一次真实切片上的运行（立项 `d0` 基线切片）**：
  - 命令：`bash scripts/ci.sh` 与全 7 包 `moon test --target native <pkg>`；
  - 计数：全仓 7 包（实际处理成员数 `7 >= 5`）全部通过，`188` 通过、`0` 失败、`0` 未知（三后端合计 `564/564`；其中 `src/scene` `31/31`）；
  - 清单与证据位置：`docs/locus-render-planes-and-subtree-hit-test/evidence/d0/baseline-ci.log`、`evidence/d0/unit-cost-samples.log`；
  - 实测单位成本：单包 `native` 测试中位数 `68 ms`（7 包样本：`56, 58, 67, 68, 72, 73, 269 ms`），全仓 `bash scripts/ci.sh` 约 `1–5 s`。
- **A/B 类验收命令与预期**：
  - `moon test --target native ./src/scene && moon test --target js ./src/scene && moon test --target wasm-gc ./src/scene` -> 退出码 `0`，`failed: 0`；
  - `bash scripts/ci.sh` -> 退出码 `0`，`All CI gates passed.`。

### 契约 C-02（对应核心目标 2：按平面过滤且自动保持祖先状态栈平衡的绘制流构建）

- **性质**：A 类（按平面发射、祖先状态栈平衡、空分支回滚、单平面像素等价、`O(K)` 剪枝计数、`is_noop`/墓碑擦除与线协议不变）+ B 类（`src/display_list` 接口与全仓三后端零警告门禁）。
- **人口的权威来源**：A 类为 `src/display_list/*_test.mbt` 与 `*_wbtest.mbt` 全集；B 类为 `find ./src -name 'moon.pkg'` 全 7 包及 `src/display_list/wire_*.mbt` 零变更核对（`git diff HEAD -- src/display_list/wire_*.mbt`）。
- **信任基**：同 C-01，并包含既有 `validate_stack_balance`、`encode_frame`、`decode_frame`、`validate_frame_view`。
- **未知即失败**：任一栈不平衡、op 坐标偏差、剪枝计数越界、wire 变更或编译警告均判失败。
- **残余容忍**：`0`（与 Task「价值判断」一致）。
- **适用条件与探索边界**：覆盖 `DisplayListConfig::plane() == None`（全树兼容）与 `Some(p)`（含 `0`、`1`、溢出平面）、非目标平面祖先组合（非单位 `Transform2D` + `scroll_offset` + `Rect`/`RoundedRect`/`Path` 裁剪 + `opacity < 1.0`/`BlendMode`）、目标分支在脏区外/透明时完整回滚为零 op、10,000 基底 + 5 浮层下 `BuildStats.visited_nodes <= 16`、`damage_rects == []` 时 `O(1)` 返回 `is_noop() == true`、仅移除墓碑时 `has_damage() && !has_ops()`。
- **资格化方式**：正反对照验证（关闭掩码剪枝则 `visited_nodes` 暴涨失败；漏压/漏弹祖先栈则 `validate_stack_balance` 或坐标对照失败）。
- **一次真实切片上的运行（立项 `d0` 基线切片）**：
  - 计数：全仓 7 包（`7 >= 5`）`188` 通过、`0` 失败、`0` 未知（其中 `src/display_list` `27/27`，耗时 `73 ms`）；
  - 证据位置：`evidence/d0/baseline-ci.log`、`evidence/d0/unit-cost-samples.log`；
  - 实测单位成本：同 C-01（单包中位 `68 ms`，全仓 CI `~1–5 s`）。
- **A/B 类验收命令与预期**：
  - `moon test --target native ./src/display_list && moon test --target js ./src/display_list && moon test --target wasm-gc ./src/display_list` -> 退出码 `0`，`failed: 0`；
  - `git diff 97697e997c1a66df702732f28ad4c38770529773 -- src/display_list/wire_types.mbt src/display_list/wire_encode.mbt src/display_list/wire_decode.mbt` -> 空输出；
  - `bash scripts/ci.sh` -> 退出码 `0`。

### 契约 C-03（对应核心目标 3：子树与平面作用域 `O(1)/O(K)` 精确命中、根门面/文档闭环与合入 `main`）

- **性质**：A 类（子树与平面命中语义、无墨水 `DismissScrim`、`O(1)/O(K)` 计数、根门面端到端三明治合成与 `README.mbt.md` doctest）+ B 类（全仓 `bash scripts/ci.sh`、`src/README.mbt.md` 一致性、远端双平台 GitHub Actions CI 与 `origin/main` 独立干净克隆复验）。
- **人口的权威来源**：`find ./src -name 'moon.pkg'` 全部 7 个包（含 `src/input`、`src/` 根门面与全仓测试）、`README.mbt.md` 与 `src/README.mbt.md`、远端 `origin/main` 与 GitHub Actions checks（`ubuntu-latest`、`macos-latest`）。
- **信任基**：同 C-01，加上 GitHub Actions 双平台 CI 流程。
- **未知即失败**：任一三后端测试失败、doctest 失败、`.mbti` 漂移、远端 check 缺失或失败、或 `origin/main` 克隆校验失败均判失败。
- **残余容忍**：`0`（与 Task「价值判断」一致）。
- **适用条件与探索边界**：覆盖有效/无效/分离 `subtree_root`、祖先链不可见/`PointerEvents::{None, BoxOnly, BoxNone, Auto}`/奇异矩阵/祖先圆角与路径裁剪、完整 `root->target` `HitTestResult.path`、圆角盒/矢量路径/文本/图像/无墨水透明 `DismissScrim`（`fill = Paint::None` 与 `opacity = 0.0`）命中与空白区穿透、`use_spatial_index = true` 跨平面与跨子树隔离、10,000 基底 + 5 浮层节点下 `visited` 计数 `O(1)/O(K)`、以及完整端到端三明治合成 + `dispose()` 双诊断归零。
- **资格化方式**：以全树 `hit_test` / `hit_test_all` 作为同场景语义对照，并检验空/无关子树 `visited` 计数与远端 `origin/main` 干净克隆独立重跑 `bash scripts/ci.sh`。
- **一次真实切片上的运行（立项 `d0` 基线切片）**：
  - 计数：全仓 7 包（`7 >= 5`）`188` 通过、`0` 失败、`0` 未知（其中 `src/input` `26/26` 耗时 `72 ms`，根包 `src` `26/26` 耗时 `68 ms`）；
  - 证据位置：`evidence/d0/baseline-ci.log`、`evidence/d0/unit-cost-samples.log`；
  - 实测单位成本：同 C-01（单包中位 `68 ms`，全仓 CI `~1–5 s`）。
- **A/B 类验收命令与预期**：
  - `bash scripts/ci.sh` -> 退出码 `0`（三后端全量通过 + `README.mbt.md` doctests 通过 + `.mbti` 零漂移 + `.deps/delta` 零改动）；
  - 终验（`M-04`）：`gh pr view <PR> --json state,mergeCommit` 为 `MERGED`、双平台 checks 全绿，且在远端 `origin/main` 独立干净临时克隆执行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh` 退出码 `0`。

## 6. 圈计划

| 里程碑 | 前置 | 覆盖要求 | 退休风险 | 进度量目标 | 估算圈数与依据 |
|---|---|---|---|---|---|
| `M-01`（竖切）：`@locus/scene` 可继承渲染平面、子树平面摘要与多平面隔离脏区追踪 | 无 | `REQ-01`, `REQ-02`, `REQ-03` | `R-01`, `R-02` | `requirements_verified`: `0 -> 3` | `1` 圈（参考前序任务 `locus-wire-view-and-ci-hardening` 单子包核心实现 `~8–10 min` + 验收 `~3–4 min`，1 圈一次闭环） |
| `M-02`：`@locus/display_list` 按平面过滤绘制流与祖先状态栈平衡 | `M-01` | `REQ-04`, `REQ-05` | `R-03` | `requirements_verified`: `3 -> 5` | `1` 圈（核心改面仅 `types.mbt` + `builder.mbt` + 单测，本地实现 `~5–8 min` + 验收 `~3–4 min`） |
| `M-03`：`@locus/input` 子树/平面 `O(1)/O(K)` 命中、根门面重导出、端到端测试与 `README.mbt.md` | `M-02` | `REQ-06`, `REQ-07`, `REQ-08` | `R-04` | `requirements_verified`: `5 -> 8` | `1` 圈（`hit_testing.mbt` + `facade.mbt` + 集成测试 + README doctest，本地实现 `~6–10 min` + 验收 `~3–4 min`） |
| `M-04`：合入 `main`、远端双平台 CI 全绿与 `origin/main` 独立终验 | `M-03` | `REQ-09` | 无新增 | `requirements_verified`: `8 -> 9` | `1` 圈（本地合并/推送/PR `~3 min` + 远端双平台 CI 排队等待 `~5–20 min` + 验收者 `origin/main` 独立克隆复验 `~4 min`） |

### 各里程碑可观察结果、验收命令、量反映不了的完成条件与初始步划分

- **`M-01`（状态：`已完成`）**
  - **可观察结果**：`@locus/scene` 支持 `BASE_PLANE = 0`、`set_plane`/`plane_override`/`effective_plane`/`bind_plane`/`unbind_plane`/`create_node(..., plane?)`、`subtree_may_contain_plane`/`has_dirty_plane`、按平面独立 `DamageTracker`、`mark_plane_full_viewport_dirty`、`flush_frame_by_plane`，既有 `flush_frame`/`mark_full_viewport_dirty`/`is_dirty`/`dispose` 100% 兼容且全仓门禁全绿。
  - **验收命令**：`bash scripts/ci.sh`（覆盖 `src/scene` 三后端全量单测、`.mbti` 与全仓零退化）。
  - **量反映不了的完成条件**：(1) 10,000 基底节点更新时静态浮层平面脏区严格为空；(2) 删除末个浮层节点、跨平面 `reparent`、帧内多次 `set_plane` 后移除均精确向旧 `committed_plane` 写入墓碑且不污染目标平面；(3) 跨平面容器 `opacity`/`clip`/`z_index` 变更精准覆盖受影响平面；(4) 空/刚清空平面 `mark_plane_full_viewport_dirty` 产出视口脏区并随后回收空追踪器；(5) `dispose()` 后 `RetainedDiagnostics` 与 `@delta.Runtime::diagnostics()` 严格归零。
  - **初始步划分**：`M-01 / Step 1`（实现 `src/scene/{types,scene_graph,kinematics,reactive}.mbt`、完善单测、`bash scripts/update-mbti.sh`、`bash scripts/ci.sh` 全绿并提交检查点）。

- **`M-02`（状态：`已完成`）**
  - **可观察结果**：`@locus/display_list` 支持 `DisplayListConfig::{new, with_plane, plane}`、`build_display_list_for_plane`、`build_display_list_with_stats_for_plane`，实现 `O(1)` 子树平面剪枝、跨平面祖先状态栈平衡与空分支回滚、线协议零改动，全仓门禁全绿。
  - **验收命令**：`bash scripts/ci.sh` 及 `git diff 97697e997c1a66df702732f28ad4c38770529773 -- src/display_list/wire_types.mbt src/display_list/wire_encode.mbt src/display_list/wire_decode.mbt` 为空。
  - **量反映不了的完成条件**：(1) 非目标平面祖先组合（旋转/平移 + 滚动 + 裁剪 + opacity/blend）下输出栈平衡且坐标/裁剪与单平面全树渲染一致；(2) 10,000 基底 + 5 浮层构建 `plane = 1` 时 `BuildStats.visited_nodes` 为 `O(K)`（`<= 16`）；(3) 空脏区 `O(1)` 返回 `is_noop() == true`；(4) 仅墓碑脏区返回 `has_damage() && !has_ops()` 且线编码/解码 roundtrip 通过。
  - **初始步划分**：`M-02 / Step 1`（实现 `src/display_list/{types,builder}.mbt`、完善单测、`bash scripts/update-mbti.sh`、`bash scripts/ci.sh` 全绿并提交检查点）。

- **`M-03`（状态：`已完成`）**
  - **可观察结果**：`@locus/input` 交付 `HitTestOptions::{new, with_plane, plane}`、`hit_test_subtree*`、`hit_test_plane*`；根门面 `src/facade.mbt` 完成全部重导出；`README.mbt.md`（同步 `src/README.mbt.md` 软链）含可运行 doctest；根包端到端三明治合成集成测试与 `bash scripts/ci.sh` 三后端全绿。
  - **验收命令**：`bash scripts/ci.sh`。
  - **量反映不了的完成条件**：(1) `O(depth)` 祖先门禁（存活/挂载/可见/`tests_children`/可逆矩阵/裁剪）准确生效且命中 `path` 完整贯通 `scene.root() -> target`；(2) 无墨水 `DismissScrim`（`Paint::None` 与 `opacity = 0.0`）精确命中、空白区返回 `None`；(3) 10,000 基底 + 5 浮层查询浮层子树/平面时 `visited` 为 `O(1)/O(K)`（空/无平面 `<= 1`，5 浮层 `<= 16`）；(4) `use_spatial_index = true` 与平面/子树组合不越界；(5) 端到端测试覆盖 530ms 基底光标高频更新下浮层 `is_noop`、末个浮层关闭擦除与 `dispose()` 双诊断归零。
  - **初始步划分**：`M-03 / Step 1`（实现 `src/input/hit_testing.mbt`、`src/facade.mbt`、单测与端到端集成测试、`README.mbt.md`、`bash scripts/update-mbti.sh`、`bash scripts/ci.sh` 全绿并提交检查点）。

- **`M-04`（状态：`已完成`）**
  - **可观察结果**：分支合并最新 `origin/main`、推送并通过 GitHub Actions `ubuntu-latest` + `macos-latest` 全绿后以 `--merge`（不删分支）合入 `main`，且在远端 `origin/main` 独立干净临时克隆上运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh` 全绿。
  - **验收命令**：远端 `origin/main` 独立临时克隆运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh`，并核验 `gh pr checks` 与 `gh pr view`。
  - **量反映不了的完成条件**：未使用 rebase、未传 `--delete-branch`、远端 `origin/main` HEAD 确含合入提交且本地 `.deps/delta` 零修改。
  - **初始步划分**：`M-04 / Step 1`（合入最新 `origin/main`、`bash scripts/ci.sh`、push、PR、`gh pr checks` 等待注册并 `--watch` 全绿、`gh pr merge --merge`）。

## 7. 估算与硬预算

- **预计总圈数 `C = 4`**（`M-01`–`M-04` 各 `1` 圈）。
- **单位成本依据**（取自本仓上一个已完成任务 `docs/locus-wire-view-and-ci-hardening/retro.md` 的实测总结 + 本任务 `d0` 实测）：
  - 工作者本地实现均耗：`~5.3 min / 步`（核心包首步 `~8–10 min`，合入里程碑本地 `~3 min` + GitHub Actions `macos-latest` 队列等待 `~5–20 min`）；
  - 验收者每圈均耗：`~3.3 min / 圈`；
  - `bash scripts/ci.sh` 全仓三后端门禁：`~1–5 s / 次`（单包 `native` 测试中位 `68 ms`）；
  - 历史运行期复评频率：`0/3 = 0.0`。
  - 假设：按单一强内聚子包推进（`M-01` → `M-02` → `M-03` → `M-04`），无跨里程碑接口返工；下次核对点为 `Cycle 1`（`M-01` 独立验收）结束后。
- **用户硬预算**：
  - 付费验证上限：**`0 美元`**（来源：Task「价值判断」；当前已用量：**`0 美元`**，后续不产生任何付费验证调用）。
  - 圈数与时间：用户未设硬性圈数/墙钟上限，按实测推进并记录墙钟。
