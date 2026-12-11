# 设计评审账本

跨轮追加，不覆盖。类别：blocking（阻塞）、note（注意事项）、out-of-scope（范围外）。状态：open、closed、rebutted、note。

| id | 轮次 | 类别 | 攻击对象 | 后果或内容 | 状态 | 处置说明 |
|---|---|---|---|---|---|---|
| L-01 | d0 | blocking | D-02 / D-04 / D-05（DisplayFrame 派生 Eq 与 24 字节帧头编解码往返） | D-02 将遍历诊断字段 visited_nodes 与 culled_subtrees 存于 DisplayFrame 并派生 #derive(Eq, Debug)，但 D-04 24 字节固定帧头（magic/version/damage_count/command_count/byte_length/flags）不序列化这两个字段。导致 build_display_list 产出的真实 DisplayFrame（visited_nodes > 0）经 encode_frame -> decode_frame 后 visited_nodes/culled_subtrees 恒为 0，assert_eq(decoded, frame) 必然失败，迫使在 M-02 或下游 Q-07 返工修改 M-01 已冻结的 DisplayFrame 类型结构或 Eq 契约（违反返工检验并阻塞核心目标 2 / REQ-05 / REQ-07）。同类检查范围：DisplayFrame 所有未入 24 字节帧头的字段与 Eq / 往返接口。 | closed | d1: 修：修订 D-01/D-02/D-03/M-01，将遍历诊断 visited_nodes/culled_subtrees 剥离至独立类型 BuildStats（由 build_display_list_with_stats 返回），DisplayFrame 仅保留与 24 字节协议 1:1 同构的 (damage_rects, ops, pixel_snapped) 并保持 #derive(Eq, Debug)，使 build_display_list 真实产出经 decode_frame(encode_frame(frame)) == Ok(frame) 严格成立。 |
| L-02 | d0 | blocking | D-02 / D-05（RenderOp 可见性、DrawTextRun 裸 Double? 与 DisplayFrame::from_parts 规范化） | D-02 未明确 RenderOp 是只读 pub enum 还是 pub(all) enum，仅提到 RenderOp::push_opacity_layer 钳制 opacity，完全遗漏 DrawTextRun(baseline~ : Double?) 的 NaN/Infinity/-0.0 规范化，也未规定 DisplayFrame::from_parts 对空 damage_rects 与非法 RenderOp 的清洗规则。若 M-01 以 pub(all) enum 暴露裸 Double/Double?，外部可直接构造含 NaN/Infinity 或越界 opacity 的 RenderOp，既违反 REQ-02（无 NaN 污染）与跨仓契约 docs/l2-architecture-and-seam-contract.md §2.2（实现 Eq 的类型禁存 NaN），又使无错签名的 encode_frame -> Bytes 写出 decode_frame 必拒（NonFiniteFloat / InvalidValue）的损坏字节流，迫使在 M-02 返工改动 M-01 已冻结的 .mbti 公共接口。同类检查范围：src/display_list 所有派生 Eq 的公开类型中携带裸 Double / Double? / Array[Rect] 的变体与构造入口。 | closed | d1: 修：修订 D-02，明确 RenderOp 为包外只读 pub enum（如标准库 Json/List，包外可直接 match 但仅能经包内智能构造器构造），为全部 17 个变体提供智能构造器并统一净化全部浮点入口（push_opacity_layer 钳制 [0.0,1.0] 除 NaN/-0.0，draw_text_run 净化 baseline 为有限值且除 -0.0），且明确 DisplayFrame::from_parts 过滤空 damage_rects，保证内存中任意 DisplayFrame 均满足零 NaN 与编解码值域一致。 |
| L-03 | d0 | blocking | D-03 第 2 段（scene.root() 豁免可见性、全透明与子树包围盒剪枝） | D-03 规定仅对非根节点检查 visible、vis.is_transparent() 与 subtree_world_aabb。但源码 src/scene/scene_graph.mbt 允许对 root 调用 set_visual/set_visible，且 src/scene/kinematics.mbt 不将 opacity <= 0.0 传播至子节点 rendered_world_aabb，豁免 root 的 vis.is_transparent() 会导致 root 全透明（opacity == 0.0）时误发射 PushOpacityLayer(opacity=0.0) 与全部子节点绘制指令（直接与 REQ-03 全透明早退冲突）；同时 src/scene/kinematics.mbt（L741-801）及 kinematics_test.mbt（L435、L759）已证实 root 的 subtree_world_aabb 由 flush_frame 精确维护，豁免 root 会在脏区落于整树之外时退化为扫描并拷贝排序全部 root 直接子节点而非 O(1) 整树剪枝。同类检查范围：build_display_list 对 root 与普通节点的门控与早退路径。 | closed | d1: 修：修订 D-03 与 M-01，移除 scene.root() 的豁免，对包括 root 在内的全部节点施加统一 visible、vis.is_transparent() 与 subtree_world_aabb 脏区门控；root 全透明或脏区落在整树外（含清空后删除墓碑帧）均在 root 处 O(1) 剪枝返回 0 指令且保留 damage_rects。 |
| L-04 | d0 | note | D-03（可选高分屏像素对齐分支） | ClipShape::Rect(r) 与 ClipShape::RoundedRect(rr) 的局部原点 (r.x(), r.y()) 未必为 (0, 0)，映射到世界空间对齐时须加 r.x()/r.y() 后再减 w_self.tx()/w_self.ty()；另宽或高 < 0.5/scale 的极细图元经 snap_to_pixel_grid 可能坍缩为 Rect::empty()，实现时宜跳过空图元绘制以免产出空壳绘制指令。 | note | |
| L-05 | d0 | note | D-05（decode_frame 数值域校验清单） | 与 src/math/ 及 src/primitive/ 构造不变量保持一致，decode_frame 宜同步校验 Rect 宽高非负且 x+width/y+height 有限（且脏矩形严格 width > 0 && height > 0）、CornerRadii 各分量 >= 0.0、StrokeStyle::miter_limit >= 1.0、GradientStop::offset 在 [0.0, 1.0]、ShapedTextId/ImageId raw >= 0，以及 Paint::None/Paint::Solid 头部第二个 i32（stop_count_or_zero）严格为 0。 | note | |


## 评审结论（d0 — 首次立项的评审）

- **结论**：`需要修订`（`design-round` 已推进至 `1/3`）
- **四项评审条件核验**：
  1. **无未反驳阻塞问题**：未满足 — 存在 `3` 项开放阻塞问题（`L-01`、`L-02`、`L-03`），涉及跨里程碑接口 `DisplayFrame` `Eq` 与 24 字节帧头往返冲突、`RenderOp` 无 `NaN` 污染/可见性与 `baseline`/`from_parts` 清洗缺口，以及 `scene.root()` 豁免全透明与整树剪枝与 `REQ-03` 冲突。另有 `2` 项非阻塞注意事项（`L-04`、`L-05`）。
  2. **验收契约字段与编号要求确立方式**：满足 — 3 条核心目标的 A 类契约字段齐全，残余容忍为 `0` 与 Task 一致；`REQ-01`–`REQ-08` 均有明确确立方式；经逐字节手工核算，`D-04` 24 字节帧头、32 字节脏区、全部嵌套子结构与 17 条指令记录的 8 字节自然对齐与各 `f64` 偏移均精确成立。
  3. **真实切片运行、单位成本与估算**：满足 — 已独立核验基线 `c74ef3f`、`.deps/delta` 零改动、`bash scripts/ci.sh` 三后端 `102/102` 零警告通过，并核实 `docs/locus-scene-graph/retro.md` 的实测单位成本引用准确；`C = 3` 假设清晰且与 `$0` 硬预算分开。
  4. **风险清单与竖切**：满足 — `R-01`、`R-02` 两项立项期义务已通过源码/标准库审计与干净克隆冷运行退休；`R-03`–`R-05` 消除方式与分支清晰；`M-01` 为真实竖切片。
- **要求修订项**：请主 agent 在 `d1` 先存快照 `snapshot design-d1`，逐项闭合或有据驳回 `L-01`、`L-02`、`L-03`（不将 `L-04`/`L-05` 注意事项写入设计，只作为实现参考保留在账本）后再次发起独立评审。


## 评审结论（d1 — 首次立项的评审）

- **结论**：`通过`（`status` 已置为 `实现中`，`next-step` 已置为 `M-01 / Step 1`）
- **上一轮开放阻塞项核验（经 `diff design-d1` 与源码复核）**：
  - `L-01`（`closed` → 核验成立）：`D-01`、`D-02`、`D-03` 与 `M-01` 已将遍历统计 `visited_nodes` / `culled_subtrees` 剥离至独立类型 `BuildStats`（由 `build_display_list_with_stats` 返回，`build_display_list` 作为返回 `.0` 的便捷入口），`DisplayFrame` 仅保留与 24 字节固定帧头 + 脏区 + 指令流 1:1 同构的 `(damage_rects, ops, pixel_snapped)` 并保持 `#derive(Eq, Debug)`，彻底消除跨里程碑 `Eq`/往返冲突。
  - `L-02`（`closed` → 核验成立）：`D-02` 已明确 `RenderOp` 为包外只读 `pub enum RenderOp`（与 MoonBit 1.0 标准库 `core/json` `pub enum Json` / `core/list` `pub enum List` 一致，支持包外零开销模式匹配且强制经 17 个包内公开智能构造器构造），覆盖 `push_opacity_layer`（钳制 `[0.0, 1.0]` 除 `NaN`/±Inf/`-0.0`）与 `draw_text_run`（`baseline` 净化非有限值与 `-0.0`）全部裸浮点入口，经核实 `src/math/` 与 `src/primitive/` 上游构造边界已保证其余嵌套字段无 `NaN` 且值域合法；`DisplayFrame::from_parts` 自动过滤空脏矩形，保障内存合法帧与编解码值域一致。
  - `L-03`（`closed` → 核验成立）：`D-03` 与 `M-01` 已移除 `scene.root()` 门控豁免，对含 `root` 在内的全树施加统一 `visible`、`vis.is_transparent()` 与 `subtree_world_aabb` 脏区剪枝（已对照 `src/scene/kinematics.mbt` L678–801 复核 `root` 参与完整运动学与 `subtree_world_aabb` 维护）。
  - 非阻塞注意事项 `L-04`、`L-05` 未写入设计文档，仍保留于本账本供实现参考；`d1` 修订未引入新的阻塞问题。
- **四项评审条件核验**：
  1. **无未反驳阻塞问题**：满足 — 全部 `3` 项阻塞问题（`L-01`、`L-02`、`L-03`）均已闭合且经独立核验成立，无新增阻塞项。
  2. **验收契约字段与编号要求确立方式**：满足 — 3 条核心目标的 A 类契约字段齐全，残余容忍为 `0` 与 Task 一致，`REQ-01`–`REQ-08` 确立方式完整。
  3. **真实切片运行、单位成本与估算**：满足 — `d0` 基线干净克隆与工作树切片证据完整（`102/102` 三后端通过、`3196 ms` 冷运行），`C = 3` 估算引用 `docs/locus-scene-graph/retro.md` 实测单位成本并与 `$0` 硬预算分开。
  4. **风险清单与竖切**：满足 — `R-01`、`R-02` 已退休，`R-03`–`R-05` 消除方式与里程碑清晰，`M-01` 为真实竖切片。
- **下一步**：进入实现期，执行 `M-01 / Step 1`（预期与完成条件已写入 `docs/locus-display-list-and-wire/locus-display-list-and-wire-acceptance.md`）。
