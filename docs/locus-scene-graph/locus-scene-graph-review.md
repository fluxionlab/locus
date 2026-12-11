# 设计评审账本

跨轮追加，不覆盖。类别：blocking（阻塞）、note（注意事项）、out-of-scope（范围外）。状态：open、closed、rebutted、note。

| id | 轮次 | 类别 | 攻击对象 | 后果或内容 | 状态 | 处置说明 |
|---|---|---|---|---|---|---|
| L-01 | d0 | blocking | D-07 | DIRTY_VISUAL 原地视觉脏区规则仅在 old_aabb == new_aabb 且 new_aabb 非空时调用 damage.record_dirty_rect(new_aabb)，遗漏 opacity/blend_mode 等群组合成属性在 Container（NodeVisual::local_ink_bounds 恒为空）或带越界子节点的节点上变更时的 subtree_world_aabb 脏区上报。当 Container 修改 opacity（如 1.0->0.5->0.0）或 blend_mode 时，old_aabb 与 new_aabb 均为空，flush_frame 将输出空脏区导致下游 Q-06 PushOpacityLayer 不重绘、产生屏幕残影，直接违反核心目标 3、REQ-08 零幽灵像素与 REQ-10 下游零修改消费，并在 M-01 实现后触发脏位模型返工。同类范围：核对全部可影响子树合成视觉但未必改变自身 local_ink_bounds 的视觉/合成属性变更（opacity、blend_mode、z_index/order）。 | closed | d1: 已修订 D-07：新增 DIRTY_COMPOSITE 覆盖 opacity/blend_mode 及 DIRTY_ORDER 同类群组合成变更，在 flush_frame 前后分别提交锁存 old_subtree_world_aabb 与更新后 new_subtree_world_aabb（不因自身 local_ink_bounds 为空或新旧相等而短路），且不触发多余子节点矩阵重算。 |
| L-02 | d0 | blocking | D-05 | bind_children_list 的节点移除语义自相矛盾：第 1 条初始同步写为「卸载已不在列表中的原旧子项」、ReplaceAll 写为「仅卸载差集」，而 Splice 与 Clear 写为「拆卸」，与 D-02/D-03/D-06/D-07 全文约定（卸载=remove_node 销毁槽位，拆卸=remove_child 脱离父子关系）冲突。若列表移出调用 remove_node，将误销毁跨列表迁移或由外部 OwnerScope 托管的存活节点并误触发 ShapedTextId 退役，直接违反 REQ-05（增量维护父子挂载与层叠顺序）、REQ-06 及跨里程碑生命周期契约，导致 M-02 返工。须统一明确 bind_children_list 全部移出路径（初始同步与五类 ListPatch）仅执行父子拆卸 remove_child，并与 D-07 的 pending_detached 墓碑机制衔接。 | closed | d1: 已修订 D-05：统一明确 bind_children_list 初始同步与全部五类 ListPatch（Splice/SetAt/Reorder/ReplaceAll/Clear）的一切移出路径均仅执行父子拆卸 remove_child（绝不 remove_node 或误退役 ShapedTextId），与 D-07 pending_detached 机制衔接。 |
| L-03 | d0 | blocking | D-07 | subtree_world_aabb 自底向上更新仅描述沿变更节点当前祖先链传播，未登记 remove_child、remove_node 与 reparent 时对已脱离的 old_parent 祖先链执行收缩重算。当子节点被移除、拆卸或迁移到新父节点后，沿该节点当前祖先链回溯不会经过 old_parent，导致 old_parent 至 root 的 subtree_world_aabb 永久残留过期大包围盒，破坏 REQ-09 与 REQ-10 下游 Q-05/Q-06 空间剪枝精度，并在 old_parent 后续触发 DIRTY_ORDER 或群组 opacity 变更时发出幽灵脏矩形，造成 M-01 运动学/包围盒算法返工。同类范围：全部会缩减原父子树包围盒的拓扑写操作（remove_child、remove_node、reparent、跨父挂载的 append_child/insert_child）。 | closed | d1: 已修订 D-07：引入独立 dirty_subtree_bounds_ancestors 队列与 DIRTY_SUBTREE_BOUNDS 去重位，覆盖 remove_child、remove_node、reparent 及跨父 append_child/insert_child 全部拓扑写操作，在 flush_frame 中自底向上精确收缩重算 old_parent 至 root 的 subtree_world_aabb。 |
| L-04 | d0 | blocking | D-07 | 面向下游 Q-05/Q-06 暴露的只读裁剪访问器 effective_clip_world_aabb 存在跨包接口二义性：D-07 正文同时使用 ancestor_clip_world_aabb（裁剪节点自身墨水，不含 self.clip）与 child_clip_world_aabb（含 self.clip，向下传递给子节点），但对外仅列 effective_clip_world_aabb 与 self_clip_world_aabb 而未规定前者究竟对应 ancestor_clip 还是 child_clip。因 REQ-10 与并行 worktree 边界禁止 Q-05/Q-06 修改 src/scene/，该语义二义性将导致下游裁剪剪枝错判或跨里程碑接口返工。须明确定义各只读裁剪访问器的精确语义（例如显式区分 ancestor_clip_world_aabb 与 children_clip_world_aabb，或明确锁定 effective_clip_world_aabb 对应哪一者并说明是否同时提供另一者）。 | closed | d1: 已修订 D-07：移除二义性 effective_clip_world_aabb，显式拆分并定义三个只读世界裁剪访问器 ancestor_clip_world_aabb（不含 self.clip）、self_clip_world_aabb 与 children_clip_world_aabb（含 self.clip）。 |
| L-05 | d0 | note | M-01 进度量表述 | M-01 进度量行先写「本里程碑目标 0 -> 6」，同句末尾又写「计 5 项完全确立的 REQ：0 -> 5」（与 M-02 的 5 -> 10 一致），建议修正前者笔误为 0 -> 5。 | note | |
| L-06 | d0 | note | D-06 | set_first_baseline 或 apply_layout 修改 first_baseline 会影响下游 Q-06 文本绘制基线位置，建议在值变化时同样标记 DIRTY_VISUAL；另建议明确 apply_layout / apply_layout_by_user_tag 省略可选参数（content_size?、first_baseline?、shaped_text?）时保留节点原有字段不清空。 | note | |
| L-07 | d0 | note | D-03 | 经核查 .deps/delta/src/core/runtime.mbt 第 1631-1663 行，当调用方处于 rt.pause_collect_child() 期间时 rt.current_scope() 仍返回 Some(...) 而 rt.create_scope() 会创建无父节点的 detached scope；实现期可留意该边界，确保节点或绑定被 remove_node / unbind / SceneGraph::dispose 正确回收。 | note | |
| L-08 | d0 | note | D-01 | 若 src/scene/ 非测试源码仅直接引用 @delta_core/@delta_patch/@delta_list 而不引用根包 @delta，在 moon check --deny-warn 下可能触发未使用导入警告；实现期可按实际使用将 fluxionlab/delta 移至 test import 或省略。 | note | |
| L-09 | d1 | note | D-07 | 当节点 ClipShape 在两个具有相同 local_aabb 的形状之间切换（例如 ClipShape::Rect 与同外框的 ClipShape::RoundedRect 或 ClipShape::Path）时，self_clip_world_aabb 与子节点 rendered_world_aabb 可能均未变化，若仅依赖 record_transition 将触发同框短路而漏绘圆角/路径裁剪变化；实现期可在 set_visual 检测到 clip 变更时同步提交 old/new subtree_world_aabb（与 DIRTY_COMPOSITE 同路径）。 | note | |

## d0 独立评审结论（首次立项的评审）

- **结论**：**`需要修订`**（`design-round` 已推进至 `1/3`，`status` 保持 `立项中`）。
- **四项评审条件核验**：
  1. **无未反驳阻塞问题**：**未通过**。发现 4 项 `open` 阻塞问题（`L-01`–`L-04`），均直接影响核心目标 2/3、`REQ-05`/`REQ-08`/`REQ-09`/`REQ-10` 或跨里程碑/跨包接口契约：
     - `L-01`（`D-07`）：`DIRTY_VISUAL` 仅对非空 `new_aabb` 上报原地脏区，遗漏 `opacity`/`blend_mode` 等群组合成属性在 `Container`（`local_ink_bounds` 恒为空）或带越界子节点的节点上变更时的 `subtree_world_aabb` 脏区上报，将导致下游 Q-06 `PushOpacityLayer` 静默不重绘、产生屏幕残影。
     - `L-02`（`D-05`）：`bind_children_list` 初始同步与 `ReplaceAll` 写为「卸载（`remove_node` 语义）」，与 `Splice`/`Clear` 的「拆卸（`remove_child` 语义）」及全文术语冲突，若误调 `remove_node` 将销毁跨列表迁移或外部 `OwnerScope` 托管的存活节点并误退役 `ShapedTextId`。
     - `L-03`（`D-07`）：`subtree_world_aabb` 自底向上更新遗漏 `remove_child`/`remove_node`/`reparent` 后对已脱离的 `old_parent` 祖先链执行收缩重算，导致 `old_parent` 永久残留过期包围盒，破坏下游空间剪枝并在后续 `DIRTY_ORDER`/`opacity` 变更时发出幽灵脏区。
     - `L-04`（`D-07`）：对外只读裁剪访问器 `effective_clip_world_aabb` 未明确区分 `ancestor_clip_world_aabb`（不含 `self.clip`）与 `child_clip_world_aabb`（含 `self.clip`），在 Q-05/Q-06 禁止修改 `src/scene/` 的边界下构成跨包接口二义性。
  2. **验收契约与编号要求**：**通过**（3 份核心目标契约字段齐全、残余容忍 `0` 与 Task「价值判断」一致，`REQ-01`–`REQ-10` 均已映射并写明确立方式）。
  3. **真实切片运行、单位成本与估算/硬预算分离**：**通过**（已亲自复核 `evidence/d0/baseline-env-and-delta-audit.txt`、`evidence/d0/clean-clone-ci-slice.txt` 及前序任务 `locus-spatial-damage/retro.md`、`locus-visual-primitives/retro.md` 的实测单位成本，并在本仓实跑 `bash scripts/ci.sh` 验证 `native`/`js`/`wasm-gc` 三后端 `79/79 passed, 0 failed`、零警告且 `.deps/delta` 零改动；硬预算 `0 美元` 与估算 `C = 2` 明确分离）。
  4. **风险消除方式与首个里程碑竖切**：**通过**（已独立核查 `src/math`、`src/primitive`、`src/spatial` 及 `.deps/delta` `.mbti` 与 `runtime.mbt`/`scope.mbt`/`effect.mbt`/`channel.mbt`/`list.mbt` 源码，确认 `R-01`/`R-02` 在立项期退休成立，`R-03`–`R-05` 有明确消除方式与里程碑归属；`M-01` 为端到端可运行竖切片并优先消除 `R-03`）。
- **已验证但未阻塞的要点**：
  - `D-03` 双路径子作用域 + 令牌幂等清理方案经核查 `.deps/delta/src/core/runtime.mbt`（`dispose_scope` O(1) 父摘除与 `cleanups` 释放、`dispose_effect` 清零 `on_notify = None`）及 `channel.mbt`（`PatchSubscription` 独立子作用域释放）成立，无 Perceus 双向强引用泄漏。
  - `D-07` 双矩阵运动学公式 `W_self(N) = W_children(parent(N)) * Translate(rect.x, rect.y) * Transform2D::around_origin(origin, local_transform)` 与 `W_children(N) = W_self(N) * Translate(-scroll.x, -scroll.y)` 经核查 `src/math/transform.mbt` 列向量复合律与因子化 `around_origin` 完全精确；`ClipShape::local_aabb` 对空裁剪形状返回 `Some(Rect::empty())` 与 `src/primitive/visual.mbt` L74–L81 完全对齐。
  - `L-05`–`L-08` 为非阻塞注意事项，不阻塞通过。
- **下一步要求（主 agent d1 再设计）**：先执行 `node prompt/skill/cycle.mjs docs/locus-scene-graph snapshot design-d1`，逐项处理 `L-01`–`L-04` 并用 `ledger set` 登记处置，修订设计后重新派发首次立项独立评审。

## d1 独立评审结论（首次立项的评审）

- **结论**：**`通过`**（`status` 已切换为 `实现中`，`next-step` 已设为 `M-01 / Step 1`）。
- **上一轮阻塞项（`L-01`–`L-04`）经 `diff design-d1` 逐项复核**：
  1. **`L-01`（`D-07`）**：**已闭合**。`D-07` 明确将 `slot.subtree_world_aabb` 纳入帧锁存不变量，新增 `DIRTY_COMPOSITE`（覆盖 `opacity`/`blend_mode`）并与 `DIRTY_ORDER` 统一在 `flush_frame` 更新子树包围盒前后分别提交锁存 `old_subtree_world_aabb` 与更新后 `new_subtree_world_aabb`（不因自身 `local_ink_bounds` 为空或新旧相等而短路，且不触发多余子节点矩阵重算）。
  2. **`L-02`（`D-05`）**：**已闭合**。`D-05` 统一明确 `bind_children_list` 初始同步与全部五类 `ListPatch`（`Splice`/`SetAt`/`Reorder`/`ReplaceAll`/`Clear`）的一切移出路径均仅执行父子拆卸 `remove_child`（绝不调 `remove_node` 销毁槽位或误退役 `ShapedTextId`），与 `D-07` 的 `pending_detached` 机制完全一致。
  3. **`L-03`（`D-07`）**：**已闭合**。`D-07` 引入独立的 `dirty_subtree_bounds_ancestors` 队列与 `DIRTY_SUBTREE_BOUNDS` 去重位，显式覆盖 `remove_child`、`remove_node`、`reparent` 与跨父 `append_child`/`insert_child` 四类收缩拓扑操作，在 `flush_frame` 按深度降序自底向上精确收缩重算 `old_parent` 至 `root` 的 `subtree_world_aabb`。
  4. **`L-04`（`D-07`）**：**已闭合**。`D-07` 移除具二义性的 `effective_clip_world_aabb`，显式拆分并无二义性定义了三个只读世界裁剪访问器：`ancestor_clip_world_aabb`（不含 `self.clip`）、`self_clip_world_aabb` 与 `children_clip_world_aabb`（含 `self.clip`），全文引用一致。
- **四项评审条件终核**：
  1. **无未反驳阻塞问题**：**通过**（`L-01`–`L-04` 全部闭合；`d1` 改动未引入新阻塞项；新增非阻塞实现提示 `L-09` 为 `note`，不阻塞通过）。
  2. **验收契约与编号要求**：**通过**（3 份核心目标 A 类契约字段齐全，残余容忍 `0` 与 Task 一致，`REQ-01`–`REQ-10` 确立方式完备）。
  3. **真实切片运行、单位成本与估算/硬预算分离**：**通过**（基线 `056add67` 与干净克隆切片证据 `79/79 passed`、`3343 ms` 冷运行及 `.deps/delta` 零改动均复核成立，`C = 2` 与硬预算 `0 美元` 明确分离）。
  4. **风险消除方式与首个里程碑竖切**：**通过**（`R-01`/`R-02` 立项期义务已退休，`R-03`–`R-05` 消除方式与归属里程碑明确，`M-01` 为端到端竖切片并优先消除 `R-03`）。
- **下一步**：进入实现期，执行 `M-01 / Step 1`（验收记录 `docs/locus-scene-graph/locus-scene-graph-acceptance.md` 已写入「下一步要达成的结果」、预期与预计投入）。
