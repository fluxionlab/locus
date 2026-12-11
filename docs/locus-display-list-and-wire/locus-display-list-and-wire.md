```text
status: 已完成
design-round: 1/3
cycle: 3/3
current-milestone: M-03
milestones: 3/3
risks: 5/5
progress: requirements_verified(up): 0, 4, 7, 8
reentries: 0
next-step: 无（已完成）
```

# locus-display-list-and-wire 设计文档

## 1. 背景与基线

- **任务目标定位**：在独立子包 `src/display_list/`（包路径 `fluxionlab/locus/display_list`）构建 `fluxionlab/locus` 的平台无关 2D 渲染状态栈指令流构建器（按脏区域子树剪枝、静态帧 `O(1)` 零开销、双矩阵滚动分离、正向层叠序、`Double` 大坐标精度与可选高分屏累积边缘像素对齐）以及面向 Web（`--target js` / `wasm-gc` 零序列化结构化读取）与 Native Desktop/Mobile（`--target native` 单帧单次跨 C-FFI 提交）的双模输出与 8 字节自然对齐小端扁平二进制编解码协议。本任务在隔离 worktree 分支 `locus-display-list-and-wire` 上与 `Q-05`（`src/input/`）并行执行，最终经 PR + GitHub Actions CI 合入 `main`。
- **基线状态**（证据：`docs/locus-display-list-and-wire/evidence/d0/baseline-env-and-api-audit.txt`、`docs/locus-display-list-and-wire/evidence/d0/warm-ci.txt`、`docs/locus-display-list-and-wire/evidence/d0/clean-clone-ci.txt`）：
  - Git revision：`c74ef3ff3d756c0b06dd16f80d8f81534fd2f40f`（分支 `locus-display-list-and-wire`，从 `main` 切出；除新建 `docs/locus-display-list-and-wire/` 外工作树干净）。
  - 工具链：`moon 0.1.20261207 (454d7df 2026-12-07)`、`node v26.13.0`、`gh` 已认证；`.deps/delta -> /Users/draco/Work/fluxionlab/delta`（只读，`0` 脏文件）。
  - GitHub Actions：`.github/workflows/ci.yml` 已配置 `ubuntu-latest` 与 `macos-latest` 双平台 PR CI，执行 `bash scripts/ci.sh`。
  - 基线测试：`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 `102/102 passed, 0 failed`、零警告（工作树热运行 `3207 ms`；临时干净克隆透传 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta` 冷运行 `3196 ms`）。
  - 上游与标准库接口核实：`src/math/`、`src/primitive/`、`src/spatial/`、`src/scene/` 的全部所需公开访问器与构造器均已完备（包括 `SceneGraph::subtree_world_aabb`、`rendered_world_aabb`、`children_clip_world_aabb`、`world_self_transform`、`world_children_transform`、`children_in_paint_order`、`shaped_text`、`first_baseline`、`Rect::snap_to_pixel_grid`，以及全部材质/阴影/路径/文本/图像完整只读访问器与构造器）；MoonBit 核心标准库已核实提供 `@buffer.Buffer(capacity?)` / `reset` / `to_bytes` / `write_int_le` / `write_uint_le` / `write_double_le` 与 `Double::reinterpret_as_uint64` / `UInt64::reinterpret_as_double` / `Double::is_nan` / `Double::is_inf`，无需修改任何上游包。

## 2. 目标与完成定义

| 要求 | 承重核心目标 | 确立方式 |
|---|---|---|
| 核心目标 1：按脏区裁剪的平台无关 2D 状态栈指令流构建器 | 核心目标 1 | 验收契约 1（`src/display_list/builder_test.mbt` + 静态帧/剪枝计数/层叠序/双矩阵/大坐标/像素对齐/栈平衡断言 + `bash scripts/ci.sh` 三后端全绿） |
| 核心目标 2：双模输出与 8 字节自然对齐小端扁平二进制编解码协议 | 核心目标 2 | 验收契约 2（`src/display_list/wire_test.mbt` + 全变体无损往返/逐记录 8 字节偏移校验/复用缓冲/畸形流报错断言 + `bash scripts/ci.sh` 三后端全绿） |
| 核心目标 3：并行隔离交付、下游零修改消费与 `origin/main` 干净合入 | 核心目标 3 | 验收契约 3（diff 边界与零 `extern` 核查 + `src/display_list/downstream_test.mbt` + PR CI 全绿 + `gh pr merge --merge` + `origin/main` 干净克隆 `bash scripts/ci.sh` 三后端全绿） |
| `REQ-01` 子包独立与并行强隔离边界 | 核心目标 1、3 | 核查 `src/display_list/moon.pkg` 单向依赖、源码零 `extern`、`git diff` 仅含 `src/display_list/` 与 `docs/locus-display-list-and-wire/`、`.deps/delta` 零改动 |
| `REQ-02` 完备无 `NaN` 的 `RenderOp` 指令代数 | 核心目标 1 | 核查全部 17 项状态栈与核心图元指令定义、派生 `Eq`/`Debug` 且覆盖所有 `VisualKind` 与 `ClipShape` / `Paint` / `BoxShadow` / `StrokeStyle` / `VectorPath` / `ShapedTextId` / `ImageId` 字段 |
| `REQ-03` 脏区剪枝、静态帧零开销、正向层叠序、双矩阵分离与栈平衡 | 核心目标 1 | `builder_test.mbt` 覆盖静态帧 `0` 指令与 `0` 访问、大型场景单点脏区剪枝计数断言、`z_index` 升序稳定序、滚动分离（自身与裁剪不随滚动偏移）、隐藏/透明/空裁剪/奇异矩阵早退栈平衡断言 |
| `REQ-04` `Double` 大坐标精度与高分屏累积边缘像素对齐 | 核心目标 1 | `builder_test.mbt` 覆盖 `1e7 px` 虚拟滚动/平移缩放无精度退化、以及 `1x`/`2x` 下相邻 `50.5px` 兄弟节点累积边缘对齐零 `1px` 裂缝与零重叠 |
| `REQ-05` 双模访问、24 字节小端帧头、32 字节脏区与可复用 `WireEncoder` | 核心目标 2 | `wire_test.mbt` 覆盖 `DisplayFrame` 零序列化只读结构化访问、`WireEncoder` 跨帧 `reset` 复用无残留、24 字节帧头与 32 字节/条脏区精确字节布局校验 |
| `REQ-06` 全记录与全 64 位字段 8 字节自然对齐铁律 | 核心目标 2 | `wire_test.mbt` 与公开字节布局校验辅助逐条断言帧头（`24`）、每条脏区（`32`）、每条指令记录偏移 `offset % 8 == 0`、记录长度 `record_bytes % 8 == 0` 且总字节长 `% 8 == 0`、填充字节全 `0` |
| `REQ-07` 全变体无损解码往返与畸形流类型安全 `WireError` | 核心目标 2 | `wire_test.mbt` 覆盖全部 17 项 `RenderOp` 与嵌套材质/阴影/渐变/路径/文本/图像 100% 无损往返，以及魔数/版本/截断/未对齐/尾随字节/非法标签/负计数/非有限浮点/状态栈失衡全部返回 `Err(WireError)` |
| `REQ-08` 下游 `Q-07` 消费完备、`.mbti` 零漂移与 PR 合入 `main` 复验 | 核心目标 1、2、3 | `downstream_test.mbt` + `bash scripts/update-mbti.sh` 零漂移 + `git merge origin/main` + `gh pr create --fill` + `gh pr checks --watch` + `gh pr merge --merge` + `origin/main` 干净克隆 `bash scripts/ci.sh` 通过 |

**完成定义**：全部 3 份核心目标验收契约通过，全部风险（`R-01`..`R-05`）均已退休，全部里程碑（`M-01`、`M-02`、`M-03`）状态为 `已完成`，PR 已合入 `main` 且验收者在 `origin/main` 干净克隆上运行 `bash scripts/ci.sh` 三后端零警告全绿。

## 3. 决定登记

### D-01：子包单向依赖边界与文件组织
- **结论**：新建独立子包 `src/display_list/`（包路径 `fluxionlab/locus/display_list`），100% 纯 MoonBit（零 `extern "js"` / `extern "C"`）。`src/display_list/moon.pkg` 按实际消费导入单向内部依赖（遵守 `--deny-warn` 零未使用导入约束）：
  - 主包依赖：`"fluxionlab/locus/math" @math`、`"fluxionlab/locus/primitive" @primitive`、`"fluxionlab/locus/scene" @scene`，以及在 `M-02` 加入 `"moonbitlang/core/buffer" @buffer`（不导入未直接使用的 `@spatial` 于主包，测试按需导入 `"fluxionlab/delta" @delta` 与 `"fluxionlab/locus/spatial" @spatial` 以测试完整帧管线与 `DamageConfig` 联动）。
  - 源码拆分为：
    - `src/display_list/types.mbt`（`RenderOp`、`DisplayListConfig`、`DisplayFrame`、`BuildStats`、`StackBalanceError`、`validate_stack_balance`）；
    - `src/display_list/builder.mbt`（`build_display_list`、`build_display_list_with_stats`、脏区剪枝遍历、双矩阵/裁剪/合成层状态栈、像素对齐与图元发射）；
    - `src/display_list/wire.mbt`（协议常量、`WireError`、`WireHeader`、`WireRecordSpan`、`WireEncoder`、`encode_frame`、`decode_frame`、`inspect_wire_layout`；必要时拆分为 `wire_types.mbt`、`wire_encode.mbt`、`wire_decode.mbt`）；
    - 黑盒测试：`builder_test.mbt`、`wire_test.mbt`、`downstream_test.mbt`；
    - 接口文件：`src/display_list/pkg.generated.mbti`（统一由 `bash scripts/update-mbti.sh` 自动生成）。
  - 严禁修改 `src/math/`、`src/primitive/`、`src/spatial/`、`src/scene/`、`src/moon.pkg`、`src/locus.mbt`、`.deps/delta` 或任何仓库根级共享文件。
- **理由**：严格遵守 `Q-06` 并行 worktree 强隔离边界（与并行执行的 `Q-05` `src/input/` 零文件重叠）和 `--deny-warn` 零警告要求。
- **证据位置**：`docs/locus-display-list-and-wire/evidence/d0/baseline-env-and-api-audit.txt`、`prompt/locus.md` Q-06 正文。
- **被否替代方案**：在主包提前导入未使用的 `@spatial` 或 `@buffer`（触发 `moon check --deny-warn` 告警失败）；修改 `src/scene/` 增加专用遍历钩子（违反强隔离边界且会导致与 `Q-05` 潜在冲突）。
- **若错的返工后果**：引入未使用导入编译失败或破坏并行合并零冲突契约。

### D-02：`RenderOp` 只读指令代数、`DisplayListConfig`、`DisplayFrame`、`BuildStats` 与 LIFO 状态栈校验
- **结论**：
  - `RenderOp` 声明为包外只读枚举 **`pub enum RenderOp`**（`#derive(Eq, Debug)`；遵循 MoonBit 1.0 `pub enum` 语义，如标准库 `Json`/`List`：包外消费方与黑盒测试可直接对全部 17 个变体进行零开销 `match` 模式匹配，但仅允许通过包内公开智能构造器构造，从类型边界彻底杜绝外部注入 `NaN` / `±Infinity` / `-0.0` 或越界 `opacity`）。包含 17 个正交变体，覆盖全部状态栈与 `VisualKind` 图元且零信息丢失：
    - 变换栈：`PushTransform(@math.Transform2D)`、`PopTransform`；
    - 裁剪栈：`PushClipRect(@math.Rect)`、`PushClipRoundedRect(@math.RoundedRect)`、`PushClipPath(@primitive.VectorPath)`、`PopClip`；
    - 群组合成层栈：`PushOpacityLayer(opacity~ : Double, bounds~ : @math.Rect, blend_mode~ : @primitive.BlendMode)`、`PopOpacityLayer`；
    - 盒/阴影绘制：`DrawRectFill(@math.Rect, @primitive.Paint)`、`DrawRectStroke(@math.Rect, @primitive.StrokeStyle)`、`DrawRoundedRectFill(@math.RoundedRect, @primitive.Paint)`、`DrawRoundedRectStroke(@math.RoundedRect, @primitive.StrokeStyle)`、`DrawBoxShadow(@math.RoundedRect, @primitive.BoxShadow)`；
    - 矢量路径绘制：`DrawPathFill(@primitive.VectorPath, @primitive.Paint)`、`DrawPathStroke(@primitive.VectorPath, @primitive.StrokeStyle)`；
    - 外部塑形文本绘制：`DrawTextRun(shaped_text~ : @primitive.ShapedTextId, bounds~ : @math.Rect, baseline~ : Double?, style~ : @primitive.TextRunVisual)`；
    - 外部图像绘制：`DrawImage(image~ : @primitive.ImageId, dest_rect~ : @math.Rect, source_rect~ : @math.Rect?, fit~ : @primitive.ImageFit, radii~ : @math.CornerRadii)`。
  - **公开智能构造器与全量浮点入口净化**（消除全部同类 `NaN` / `±Infinity` / `-0.0` / 越界值污染）：
    - 为全部 17 个变体提供对应的 `RenderOp::*` 公开构造器（`push_transform`、`pop_transform`、`push_clip_rect`、`push_clip_rounded_rect`、`push_clip_path`、`pop_clip`、`push_opacity_layer(opacity, bounds, blend_mode?=Normal)`、`pop_opacity_layer`、`draw_rect_fill`、`draw_rect_stroke`、`draw_rounded_rect_fill`、`draw_rounded_rect_stroke`、`draw_box_shadow`、`draw_path_fill`、`draw_path_stroke`、`draw_text_run(shaped_text, bounds, baseline?=None, style)`、`draw_image(image, dest_rect, source_rect?=None, fit?=Fill, radii?=zero)`）；
    - `RenderOp::push_opacity_layer` 将 `opacity` 规范钳制至 `[0.0, 1.0]`（`NaN` / `-Inf` / `<= 0.0` 规范为 `0.0`，`+Inf` / `>= 1.0` 规范为 `1.0`，消除 `-0.0`）；
    - `RenderOp::draw_text_run` 将 `baseline : Double?` 净化为有限值（`Some(b)` 中若 `b.is_nan() || b.is_inf()` 规范为 `None`；`b == 0.0` 规范为 `Some(0.0)` 消除 `-0.0`，与 `SceneGraph::set_first_baseline` 完全一致）；
    - 其余嵌套字段（`Transform2D`、`Rect`、`RoundedRect`、`VectorPath`、`Paint`、`StrokeStyle`、`BoxShadow`、`TextRunVisual`、`CornerRadii`、`ShapedTextId`、`ImageId`）均由上游 `src/math` / `src/primitive` 构造边界保证零 `NaN` 与合法值域。由此任何内存中的 `RenderOp` 均按构造保证满足 `D-04`/`D-05` 合法域，不会由 `encode_frame` 写出 `decode_frame` 必拒的非法数值。
  - `DisplayListConfig`（`#derive(Eq, Debug)`，字段 `priv`）：
    - `pixel_snap_scale : Double?`（默认 `None`；当传入 `Some(scale)` 时校验有限且 `scale > 0.0`，非有限或 `<= 0.0` 规范为 `None` 以防 `NaN` 污染与除零）；提供 `DisplayListConfig::default()`、`DisplayListConfig::with_pixel_snap(scale : Double)` 及只读访问器 `pixel_snap_scale()`。
  - **纯可序列化帧模型 `DisplayFrame` 与独立遍历诊断 `BuildStats` 分离**（保证 `DisplayFrame` 与 24 字节固定帧头协议 1:1 同构）：
    - `DisplayFrame`（`#derive(Eq, Debug)`，字段 `priv`）**仅**存储与二进制协议一一对应的三项语义字段：规范非空 `damage_rects : Array[@math.Rect]`、`ops : Array[RenderOp]`、`pixel_snapped : Bool`；
    - 为 `--target js` / `wasm-gc` 提供零序列化只读结构化访问：`damage_rects()`、`damage_rect_count()`、`ops()`、`op_count()`、`is_empty()`、`is_pixel_snapped()`、`is_stack_balanced()`；
    - 公开构造入口：`DisplayFrame::empty()` 与 `DisplayFrame::from_parts(damage_rects, ops, pixel_snapped?=false)`——`from_parts` 自动过滤 `damage_rects` 中的空矩形（仅保留 `!r.is_empty()`）并拷贝数组（`ops` 元素已由 `pub enum RenderOp` 智能构造器保证零 `NaN`/全合法值域），因此任意栈平衡 `DisplayFrame`（无论来自 `build_display_list` 还是 `from_parts`）均严格满足 `decode_frame(encode_frame(frame)) == Ok(frame)`；
    - 遍历诊断统计独立定义为 `BuildStats`（`#derive(Eq, Debug)`，字段 `visited_nodes : Int32`、`culled_subtrees : Int32`，提供只读访问器 `visited_nodes()`、`culled_subtrees()`），由 `build_display_list_with_stats(scene, damage_rects, config?) -> (DisplayFrame, BuildStats)` 返回，同时保留常用快捷入口 `build_display_list(scene, damage_rects, config?) -> DisplayFrame`（等价于取 `.0`）。
  - **严格类型化 LIFO 状态栈校验**：`validate_stack_balance(ops : Array[RenderOp]) -> Result[Unit, StackBalanceError]` 使用显式栈 `Array[StackKind]`（`Transform` / `Clip` / `OpacityLayer`）同时检测下溢（多余 `Pop`）、交叉错配（如 `PushTransform` 后先 `PushClip` 再 `PopTransform`）与尾部未闭合 `Push`，由 `DisplayFrame::is_stack_balanced()` 与 `decode_frame` 共用作为单一权威逻辑。
- **理由**：将遍历统计 `BuildStats` 从 `DisplayFrame` 剥离使 `DisplayFrame` 与 `D-04` 24 字节帧头二进制协议严格同构，`#derive(Eq)` 保持可替换性且对 `build_display_list` 真实产出直接满足 `assert_eq(decode_frame(encode_frame(frame)), Ok(frame))`；`pub enum RenderOp` + 智能构造器既保障包外零拷贝模式匹配又在类型边界根除 `NaN`/越界值。
- **证据位置**：`src/primitive/pkg.generated.mbti`、`src/scene/scene_graph.mbt`（L614–L617）、`~/.moon/lib/core/json/pkg.generated.mbti`（`pub enum Json`）、`prompt/locus.md` Q-06 正文。
- **被否替代方案**：将 `visited_nodes`/`culled_subtrees` 存入 `DisplayFrame` 并派生 `Eq`（与 24 字节帧头不序列化统计字段冲突，导致往返 `Eq` 失败）；使用 `pub(all) enum RenderOp` 暴露裸 `Double`/`Double?` 构造器（允许外部注入 `NaN` 破坏 `Eq` 与编码安全性）；仅用三个独立整数计数做栈检查（无法拦截交叉嵌套）。
- **若错的返工后果**：在 `M-02` 往返验证或下游 `Q-07` 中被迫破坏 `M-01` 已冻结的 `DisplayFrame`/`RenderOp` `.mbti` 公共接口。

### D-03：脏区子树剪枝、双矩阵状态栈嵌套顺序与高分屏累积边缘像素对齐
- **结论**：
  - **静态帧 `O(1)` 零开销**：`build_display_list_with_stats(scene, damage_rects, config?)`（及 `build_display_list`）首先过滤掉 `damage_rects` 中的空矩形得到 `effective_damage`。当 `effective_damage.is_empty()` 时，**立即 `O(1)` 返回空帧与零统计**（`DisplayFrame::empty()` + `BuildStats { visited_nodes: 0, culled_subtrees: 0 }`），绝不访问 `SceneGraph` 节点。
  - **统一节点门控（含 `scene.root()`）与严格脏区剪枝**：
    - 从 `scene.root()` 开始深度优先遍历，**对包括 `scene.root()` 在内的全部节点施加完全统一的门控，无根节点豁免**：先查 `scene.visible(node).unwrap_or(false)` 与 `vis.is_transparent()`（`opacity <= 0.0`），任一不可见则立即早退剪枝（`culled_subtrees += 1`）；再查 `scene.subtree_world_aabb(node)`（`src/scene/kinematics.mbt` 已精确维护含 `root` 在内的全树 `subtree_world_aabb`），若为空或与全部 `effective_damage` 不相交则立即跳过整棵子树（`culled_subtrees += 1`；当整棵场景为空但存在删除墓碑脏矩形时，在 `root` 处 `O(1)` 剪枝输出 `0` 指令同时完整保留 `DisplayFrame.damage_rects` 供宿主擦除旧区）。
    - 通过可见性与脏区门控后 `visited_nodes += 1`；取 `w_self = scene.world_self_transform(node)`，若 `w_self` 不可逆（`w_self.inverse()` 为 `None`，奇异矩阵退化），立即安全早退跳过该节点及全部后代（`culled_subtrees += 1`），绝不产生 `NaN` 或失衡栈操作。
  - **双矩阵分裂律与严格配对状态栈嵌套顺序**：
    - 计算相对父级子空间的局部变换 `self_rel = Translate(rect.x, rect.y).mul(Transform2D::around_origin(origin, local_transform))`（保持全链路 `Double` 精度；当前矩阵栈顶与 `self_rel` 复合严格等于 `W_self(node)`）。
    - 记录 `ops_start = ops.length()`；进入节点时仅在 `!self_rel.is_identity()` 时压入 `PushTransform(self_rel)`；仅在 `vis.opacity() < 1.0 || vis.blend_mode() != BlendMode::Normal` 时压入 `PushOpacityLayer(opacity=vis.opacity(), bounds=local_layer_bounds, blend_mode=vis.blend_mode())`，其中 `local_layer_bounds = w_self_inv.transform_rect_aabb(subtree_world_aabb)`（位于 `W_self` 局部空间，保守包围节点及其全部后代墨水）。
    - **自身图元发射**（在 `W_self` 空间内、**位于自身 `self.clip` 之前且不叠加 `scroll_offset`**，与 `NodeVisual::local_ink_bounds` 与 `SceneGraph` `ancestor_clip_world_aabb` 语义严格一致）：
      - 仅当 `scene.rendered_world_aabb(node)` 非空且与 `effective_damage` 相交时发射自身绘制指令：
        - `Box(bv)`：按确定性画家序依次发射：① 可见外阴影（`!s.inset() && s.is_visible()`）`DrawBoxShadow` → ② 可见填充（`radii.is_zero()` 用 `DrawRectFill`，否则 `DrawRoundedRectFill`）→ ③ 可见内阴影（`s.inset() && s.is_visible()`）`DrawBoxShadow` → ④ 可见描边（`radii.is_zero()` 用 `DrawRectStroke`，否则 `DrawRoundedRectStroke`）；
        - `Path(pv)`：路径非空时先发射可见 `DrawPathFill`，再发射可见 `DrawPathStroke`；
        - `TextRun(tv)`：当 `tv.is_visible()`、`!local_box.is_empty()` 且 `scene.shaped_text(node)` 有效（`is_valid()`）时，读取 `scene.first_baseline(node)` 发射 `DrawTextRun`；
        - `Image(iv)`：当 `iv.is_visible()` 且 `!local_box.is_empty()` 时发射 `DrawImage`；
        - `Container`：无自身绘制指令。
    - **子节点裁剪与滚动分离**：
      - 当节点有子节点且 `scene.children_clip_world_aabb(node)` 不为 `Some(empty)` 时，记 `children_ops_start = ops.length()`：
        - 若 `!vis.clip().is_none()`，在 `W_self` 空间（未叠加滚动！）压入对应 `PushClipRect` / `PushClipRoundedRect` / `PushClipPath`；
        - 若 `!scroll.is_zero()`，压入 `PushTransform(Translate(-scroll.x, -scroll.y))`（使子级有效矩阵为 `W_children(node) = W_self(node) * Translate(-scroll.x, -scroll.y)`）；
        - 按 `scene.children_in_paint_order(node)`（`z_index` 升序、同 `z_index` 稳定插入序）递归遍历全部子节点；
        - 严格逆序弹出滚动 `PopTransform` 与自身 `PopClip`；若整个子节点区间内实际未产出任何绘制指令（如脏区恰好落在两兄弟之间的空隙），回滚至 `children_ops_start` 以消除空壳 `PushClip`/`PopClip` 冗余。
    - 节点退出时严格逆序弹出 `PopOpacityLayer` 与 `PopTransform`；若该节点整段（含自身与子节点）均未产出任何绘制指令，回滚至 `ops_start`，确保输出指令流紧凑且在任何早退/回滚路径下状态栈 100% 严格配对平衡。
  - **可选高分屏累积边缘像素对齐（`pixel_snap_scale = Some(scale)`）**：
    - 当 `w_self.is_translation_only()`（无旋转/错切/非单位缩放）时，将节点局部盒 `[0, 0, w, h]` 映射至世界坐标 `world_box = Rect::new(w_self.tx(), w_self.ty(), w, h)`，执行累积边缘像素对齐 `snapped_world = world_box.snap_to_pixel_grid(scale)`，再平移回局部空间 `snapped_local = Rect::new(snapped_world.x() - w_self.tx(), snapped_world.y() - w_self.ty(), snapped_world.width(), snapped_world.height())` 用于 `Box` / `TextRun` / `Image` 的目标矩形（`ClipShape::Rect` 与 `ClipShape::RoundedRect` 同理在世界空间对齐边缘后映射回局部空间）；当 `w_self` 含旋转/缩放/错切时保持精确未对齐几何。
    - 由此在 `1x`/`2x`/`3x` 缩放下，相邻 `50.5px` 兄弟节点（即使位于小数偏移父容器或 `1e7 px` 滚动视口内）共享完全相同的对齐边缘 `A.world_max_x == B.world_min_x`，零 `1px` 裂缝且零重叠，且不扰动 `W_children` 变换。
- **理由**：与 `src/scene/kinematics.mbt` 和 `src/primitive/visual.mbt` 逐行对齐，彻底解决外阴影被自身裁剪误截断、局部空间朴素对齐导致相邻半像素兄弟产生 `0.5px` 裂缝、以及空隙脏区输出无意义空壳状态栈等隐蔽缺陷。
- **证据位置**：`src/scene/kinematics.mbt`（L2–L23、L515–L547）、`src/primitive/visual.mbt`（L886–L919）、`src/math/rect.mbt`（`snap_to_pixel_grid`）。
- **被否替代方案**：先压 `self.clip` 再绘自身 `Box`（会错误裁掉容器自身外投影与外描边）；直接对局部 `[0, 0, w, h]` 调用 `snap_to_pixel_grid`（两个宽 `50.5px` 的相邻兄弟在 `1x` 下都会舍入为宽 `51px`，导致在 `x=50.5` 处错位重叠）；把世界绝对矩阵替代相对矩阵压栈（无法复用层次状态栈且偏离 2D 图形状态栈语义）。
- **若错的返工后果**：外阴影被自身圆角裁切、高分屏相邻网格控件出现 `1px` 缝隙或重叠、或奇异矩阵/早退分支导致状态栈不平衡。

### D-04：24 字节固定小端帧头、32 字节脏区与 8 字节自然对齐指令流二进制布局
- **结论**：
  - 协议常量（公开导出供宿主 FFI 与测试核验）：
    - `WIRE_MAGIC : UInt32 = 0x5344434CU`（ASCII `"LCDS"` 小端字节序：`0x4C, 0x43, 0x44, 0x53`）
    - `WIRE_VERSION : Int32 = 1`
    - `WIRE_HEADER_BYTES : Int32 = 24`
    - `WIRE_RECT_BYTES : Int32 = 32`
    - `WIRE_ALIGNMENT : Int32 = 8`
    - `WIRE_FLAG_PIXEL_SNAPPED : Int32 = 1`（其余保留位必须为 `0`）
  - **24 字节固定小端帧头（偏移 `0..24`，`24 % 8 == 0`）**：
    - `[0..4]` `magic : UInt32` LE
    - `[4..8]` `version : Int32` LE
    - `[8..12]` `damage_count : Int32` LE（`>= 0`）
    - `[12..16]` `command_count : Int32` LE（`>= 0`）
    - `[16..20]` `byte_length : Int32` LE（总字节长，`>= 24` 且 `% 8 == 0`）
    - `[20..24]` `flags : Int32` LE
  - **脏矩形区（偏移 `24 .. 24 + 32 * damage_count`）**：每条 `32 bytes`（`x, y, width, height : 4 × f64` LE），每个 `f64` 偏移均 `% 8 == 0`。
  - **指令流区（起始偏移 `24 + 32 * damage_count`，`% 8 == 0`）**：
    - 每条记录固定以 **8 字节记录头** 开头：`[+0..+4] opcode : Int32` LE（`1..17`）、`[+4..+8] record_bytes : Int32` LE（含本 8 字节头的总字节长，严格满足 `record_bytes >= 8 && record_bytes % 8 == 0`），使载荷起始偏移天然 `% 8 == 0`。
    - 全部嵌套子结构均严格 8 字节自然对齐且无损保真：
      - `Vec2` (`16 B`)、`Rect` (`32 B`)、`CornerRadii` (`64 B`)、`RoundedRect` (`96 B`)、`Transform2D` (`48 B`)、`Color` (`32 B`，`4 × f64` 保证 `Color::from_rgba` 100% 比特无损往返)、`GradientStop` (`40 B`：`offset: f64 + Color(32)`)；
      - `Paint`（`8 B` 头：`kind: i32, stop_count_or_zero: i32` + `None: 0 B` / `Solid: 32 B` / `LinearGradient: 32 B + 40*N B` / `RadialGradient: 24 B + 40*N B`，恒 `% 8 == 0`）；
      - `StrokeStyle`（`32 B` 固定头：`width: f64, miter_limit: f64, cap: i32, join: i32, alignment: i32, pad: i32(0)` + `Paint`）；
      - `BoxShadow`（`72 B`：`offset: 16 B, blur: f64, spread: f64, color: 32 B, inset: i32, pad: i32(0)`）；
      - `VectorPath`（`8 B` 头：`fill_rule: i32, cmd_count: i32` + 每条 `PathCommand` 均以 `8 B` 头 `cmd_tag: i32, pad: i32(0)` 起步后接 `0/16/32/48 B` `Vec2` 坐标，恒 `% 8 == 0`）。
    - 17 条指令精确字节布局（全部 `f64` 字段偏移 `% 8 == 0`，全部记录长度 `% 8 == 0`，全部填充位写 `0`）：
      - `1 PushTransform` (`56 B`)、`2 PopTransform` (`8 B`)、`3 PushClipRect` (`40 B`)、`4 PushClipRoundedRect` (`104 B`)、`5 PushClipPath` (`8 + VectorPath`)、`6 PopClip` (`8 B`)、`7 PushOpacityLayer` (`56 B`：`8 + opacity(8) + bounds(32) + blend_mode(4) + pad(4)`)、`8 PopOpacityLayer` (`8 B`)、`9 DrawRectFill` (`40 + Paint`)、`10 DrawRectStroke` (`40 + StrokeStyle`)、`11 DrawRoundedRectFill` (`104 + Paint`)、`12 DrawRoundedRectStroke` (`104 + StrokeStyle`)、`13 DrawBoxShadow` (`176 B`)、`14 DrawPathFill` (`8 + VectorPath + Paint`)、`15 DrawPathStroke` (`8 + VectorPath + StrokeStyle`)、`16 DrawTextRun` (`136 B`：`8 + raw(4) + has_bl(4) + bl(8) + bounds(32) + color(32) + deco(4) + has_dc(4) + dcolor(32) + dthick(8)`)、`17 DrawImage` (`152 B`：`8 + raw(4) + fit(4) + has_src(4) + pad(4) + dest(32) + src(32) + radii(64)`)。
- **理由**：在 ARM64 / x86_64 C/Rust/Swift 宿主中可直接按指针偏移强转读取每个 `double`（`f64`）与 64 位字段，零未对齐硬件陷阱；`Color` 保留 `4 × f64` 避免 8-bit 量化破坏 `Eq` 往返；`record_bytes` 让 FFI 与校验工具可 `O(1)` 跳读并逐条核验对齐。
- **证据位置**：`docs/l2-architecture-and-seam-contract.md` 第 3.4 节、`prompt/locus.md` Q-06 正文、`docs/locus-display-list-and-wire/evidence/d0/baseline-env-and-api-audit.txt`。
- **被否替代方案**：将 `Color` 压缩为 `RGBA8` `UInt32`（破坏 `Color::from_rgba` 浮点精度无损往返）；省去 `record_bytes` 或使用紧打包不对齐流（违反 8 字节自然对齐铁律且导致 ARM64 C 结构体直读崩溃）。
- **若错的返工后果**：C-FFI 未对齐崩溃或往返等价测试失败。

### D-05：可复用缓冲 `WireEncoder`、严格防御性解码器 `decode_frame` 与布局审计辅助
- **结论**：
  - **可复用编码器 `WireEncoder`**：内部持有 `@buffer.Buffer`（可指定初始 `capacity`），提供 `WireEncoder::new(capacity? : Int32)`、`encode(self, frame : DisplayFrame) -> Bytes`（先 `self.buf.reset()` 清空复用底层容量，写入完整帧与精确回填的 `byte_length` 後输出 `Bytes`）以及便捷顶层函数 `encode_frame(frame : DisplayFrame) -> Bytes`。由于 `byte_length` 位于帧头偏移 `16..20`、每条变长指令的 `record_bytes` 位于记录头偏移 `+4..+8`，采用“预计算精确字节长（纯 `O(ops)` 整数加法，零额外分配）”或两段式写入，确保单次线性写入 `@buffer.Buffer` 无需二次拷贝即可精确落盘，且每次写入结束后显式校验 `buf.length() == expected_total && buf.length() % 8 == 0`。
  - **防御性解码器 `decode_frame(bytes : Bytes) -> Result[DisplayFrame, WireError]`**：
    - `WireError`（`#derive(Eq, Debug)`）清晰区分：`TruncatedHeader`、`InvalidMagic(UInt32)`、`UnsupportedVersion(Int32)`、`InvalidFlags(Int32)`、`UnalignedLength(Int32)`、`LengthMismatch(expected~ : Int32, actual~ : Int32)`、`NegativeCount(Int32)`、`TruncatedPayload(offset~ : Int32)`、`UnalignedRecord(offset~ : Int32, record_bytes~ : Int32)`、`RecordLengthMismatch(offset~ : Int32, expected~ : Int32, actual~ : Int32)`、`NonZeroPadding(offset~ : Int32)`、`UnknownOpcode(offset~ : Int32, opcode~ : Int32)`、`InvalidEnumTag(offset~ : Int32, tag~ : Int32)`、`NonFiniteFloat(offset~ : Int32)`、`InvalidValue(offset~ : Int32)`、`TrailingBytes(offset~ : Int32)`、`UnbalancedStack(StackBalanceError)`。
    - 解码全部字段前执行显式安全边界检查（无整数溢出、无越界索引 panic）；校验所有 `f64` 有限（`!v.is_nan() && !v.is_inf()`）、所有布尔标记为 `0` 或 `1`、所有填充 `i32` 为 `0`、所有数值域合法（如 `opacity` 在 `[0.0, 1.0]`、`stroke.width >= 0.0`、`blur_radius >= 0.0`、`radial.radius >= 0.0`、`decoration_thickness >= 0.0`、`Color` 通道在 `[0.0, 1.0]`）、所有记录消耗字节数与 `record_bytes` 精确一致、总消耗字节数与 `byte_length == bytes.length()` 精确一致，并执行 `validate_stack_balance(ops)`。
  - **字节级对齐与布局审计接口**：提供 `inspect_wire_layout(bytes : Bytes) -> Result[(WireHeader, Array[WireRecordSpan]), WireError]`，返回解析出的帧头与每条记录的 `(opcode, byte_offset, record_bytes)` 列表，直接供测试与 L3 宿主做字节级 `offset % 8 == 0 && record_bytes % 8 == 0` 断言。
- **理由**：预计算字节长 + 单次 `@buffer.Buffer::reset()` 线性写入彻底消除逐帧大缓冲重分配；全防御性边界/对齐/填充/非有限浮点/栈平衡校验使解码器可安全面对任意不可信或损坏字节流而绝不崩溃。
- **证据位置**：`docs/locus-display-list-and-wire/evidence/d0/baseline-env-and-api-audit.txt`（`@buffer.Buffer::reset` / `write_double_le` / `UInt64::reinterpret_as_double`）、`prompt/locus.md` Q-06 正文。
- **被否替代方案**：每帧分配新 `Array[Byte]` 再拼接（每帧重复大数组分配）；解码时信任帧头 `count`/`record_bytes` 直接下标索引（面对截断或超大 `count` 时直接触发越界 panic）。
- **若错的返工后果**：畸形字节流测试触发 runtime panic 或跨帧复用编码器出现脏字节残留。

## 4. 风险清单

| 编号 | 不确定的量 | 依赖它的决定 | 消除方式与分支 | 状态 |
|---|---|---|---|---|
| `R-01` | 上游 `src/math`、`src/primitive`、`src/spatial`、`src/scene` 与 MoonBit 标准库 `core/buffer` / `builtin` 是否完备支撑 `src/display_list/` 零修改消费 | `D-01`–`D-05` | 立项期义务：逐符号审计 `src/{math,primitive,spatial,scene}/pkg.generated.mbti` 与 `~/.moon/lib/core/{buffer,builtin}/pkg.generated.mbti`。已确认全部构造器、访问器与 LE/IEEE-754 API 100% 就绪（证据 `evidence/d0/baseline-env-and-api-audit.txt`）。 | 已退休 |
| `R-02` | 当前 102 测基线在临时干净克隆目录运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 与 GitHub PR CI 环境是否就绪 | 验收契约 1–3 | 立项期义务：核查 `.github/workflows/ci.yml`、`gh auth status` 并在临时干净克隆实测冷运行。已三后端 `102/102` 全绿、零警告（冷运行 `3196 ms`，热运行 `3207 ms`；证据 `evidence/d0/clean-clone-ci.txt`、`evidence/d0/warm-ci.txt`）。 | 已退休 |
| `R-03` | 大型场景脏区剪枝、双矩阵滚动与自身裁剪分离、嵌套早退回滚栈平衡、以及 `1e7 px` 大坐标与 `1x`/`2x` 累积边缘像素对齐在三后端是否零误差成立 | `D-02`、`D-03` | 排入 `M-01`：已通过 `src/display_list/builder_test.mbt`（11 项全量黑盒测试）与 Cycle 1 干净克隆三后端门禁（`113/113` 全绿、零警告）及独立对抗探针（`13/13` 三后端全绿）验证退休（证据 `evidence/cycle-1/acceptance-clean-clone.txt`）。 | 已退休 |
| `R-04` | IEEE-754 `Double`（含极值、`1e7 px`、次正规/负零规范值）小端二进制编解码在 `native` / `js` / `wasm-gc` 三后端是否 100% 比特无损一致，且全部 17 项 `RenderOp` 与畸形流负例均安全通过 | `D-04`、`D-05` | 排入 `M-02`：已通过 `src/display_list/wire_test.mbt`（9 项全量黑盒测试）、Cycle 2 干净克隆三后端门禁（`124/124` 全绿、零警告）及 3 项独立对抗探针（`25/25` 三后端全绿，含 `Int32` 极值、`-0.0` 规范化、变长记录截断与 32 层深嵌套 IEEE-754 位校验）验证退休（证据 `evidence/cycle-2/acceptance-clean-clone.txt`）。 | 已退休 |
| `R-05` | `src/display_list/` 公开接口是否完整覆盖下游 `Q-07`（Desktop 120Hz VSync + Web/Mobile 嵌入式画布）零修改消费，且与并行分支 `Q-05` 合入 `main` 时零冲突通过双平台 GitHub Actions CI | `D-01`–`D-05` | 下游消费部分已在 `M-02` 通过 `downstream_test.mbt`（三后端全绿且 `scene`/`@delta` 诊断归零）核验；合入 `main` 与双平台 PR CI 部分已在 `M-03` 经 PR #3 双平台 CI（`ubuntu-latest` / `macos-latest`）全绿、`gh pr merge --merge` 合入 `origin/main`（`e925df3`）及 Cycle 3 验收者在 `origin/main` 干净克隆运行 `bash scripts/ci.sh` 三后端 `124/124` 零警告全绿最终退休（证据 `evidence/cycle-3/acceptance-origin-main.txt`）。 | 已退休 |

## 5. 验收契约

本任务全部为 **A 类**确定性契约；三份契约共享仓库权威三后端门禁 `bash scripts/ci.sh`（执行前设置 `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH"`，临时干净克隆透传 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）。

### 契约 1（对应核心目标 1：脏区裁剪状态栈显示列表构建器）
- **人口权威来源**：`src/display_list/pkg.generated.mbti` 全部显示列表与指令代数公开符号 + `src/display_list/builder_test.mbt` 全量测试集 + `scripts/ci.sh` 扫描的全部 `src/**/moon.pkg` 子包。
- **信任基**：MoonBit 1.0 编译器与 `native`/`js`/`wasm-gc` 三后端运行时、`scripts/ci.sh`、已验收合入 `main` 的 `src/{math,primitive,spatial,scene}` 与只读 `.deps/delta`。
- **未知即失败**：任一后端编译警告、`.mbti` 漂移、静态帧非零指令、剪枝未跳过无关子树、状态栈失衡、滚动导致自身阴影/裁剪错位或测试失败均判失败。
- **残余容忍**：`0`（抄自 Task「价值判断」）。
- **资格化方式**：
  - 正向：静态帧（空与仅含空矩形脏区）返回 `0` 指令与 `0` 访问；1,000+ 节点大型场景单点脏区剪枝仅访问路径上极少数节点；正向层叠序（含负/零/正 `z_index` 与同层稳定插入序）；双矩阵滚动容器自身背景/外阴影/自身裁剪不随 `scroll_offset` 偏移而子节点精确平移；`1e7 px` 大坐标矩阵复合无抖动；`1x`/`2x` 像素对齐下相邻 `50.5px` 兄弟边缘闭合零裂缝；全 `VisualKind` 与 `ClipShape` / `OpacityLayer` / `BlendMode` 正确发射。
  - 负向：不可见节点、`opacity == 0.0` 透明子树、空裁剪形状、奇异 `scale(0, 0)` 矩阵、无效 `ShapedTextId::none()` / `ImageId::none()`、脏区落在兄弟空隙等全早退路径下 `validate_stack_balance` 恒通过且无 `NaN`。
- **立项期真实切片运行**：
  - 切片：在基线 `c74ef3f` 的临时干净克隆运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 及工作树热运行（证据 `docs/locus-display-list-and-wire/evidence/d0/clean-clone-ci.txt`、`warm-ci.txt`）。
  - 计数：通过 `102/102`（`native`/`js`/`wasm-gc` 各 `102`），失败 `0`，未知 `0`（当前 `src/display_list/` 尚未创建，成员待 `M-01` 实现后纳入同一门禁人口）。
  - 单位成本：干净克隆冷运行 `3196 ms`；工作树热运行 `3207 ms`（实际处理成员 `102` 个测试 × 3 后端 = `306` 次测试执行）。

### 契约 2（对应核心目标 2：双模输出与 8 字节自然对齐小端二进制协议）
- **人口权威来源**：`src/display_list/pkg.generated.mbti` 全部编解码/帧头/错误/布局审计符号 + `src/display_list/wire_test.mbt` 全量测试集 + `scripts/ci.sh`。
- **信任基**：同契约 1。
- **未知即失败**：任一 `RenderOp` 变体或嵌套字段往返不等价、任一记录或 `f64` 偏移 `% 8 != 0`、填充字节非 `0`、跨帧复用缓冲残留污染、或任一畸形流未返回预期 `Err(WireError)` 甚至 panic，均判失败。
- **残余容忍**：`0`（抄自 Task「价值判断」）。
- **资格化方式**：
  - 正向：结构化零序列化读取与编码二进制帧内容一致；全部 17 项 `RenderOp`（含线性/径向多停靠点渐变、三种端点/连接/对齐描边、内外多层阴影、含 `MoveTo`/`LineTo`/`QuadTo`/`CubicTo`/`Close` 与 `NonZero`/`EvenOdd` 的复杂贝塞尔路径、带装饰与基线的文本、带源裁剪与圆角的图像、离屏透明/混合层）100% 无损往返；`inspect_wire_layout` 字节级断言帧头 `24 B`、每脏区 `32 B`、每条记录 `offset % 8 == 0 && record_bytes % 8 == 0`、总长度 `% 8 == 0`；`WireEncoder` 连续编码多帧（先大帧后小帧再静态空帧）零污染。
  - 负向：空字节/短帧头、错误魔数、不兼容版本、非零保留标志位、非 8 字节对齐总长、`byte_length` 与实际长度不符、负 `damage_count`/`command_count`/`stop_count`/`cmd_count`、载荷截断、非 8 字节对齐 `record_bytes`、记录内长度失配、非零填充字节、未知 `opcode`、非法枚举标签（`Paint`/`BlendMode`/`Cap`/`Join`/`Align`/`FillRule`/`PathCmd`/`TextDecoration`/`ImageFit`）、非法布尔标记、非有限浮点（`NaN`/`+Inf`/`-Inf`）、尾随多余字节、以及下溢/未闭合/交叉错配状态栈流均安全返回明确 `Err(WireError)`。
- **立项期真实切片运行**：共享契约 1 基线切片（`102/102` 通过，`0` 失败，`0` 未知；冷运行 `3196 ms`，证据：`docs/locus-display-list-and-wire/evidence/d0/clean-clone-ci.txt`）。

### 契约 3（对应核心目标 3：并行隔离交付、下游消费完备与 `origin/main` 干净合入）
- **人口权威来源**：`git diff <merge-base>..HEAD --name-only` 改动文件清单 + `src/display_list/moon.pkg` + `src/display_list/pkg.generated.mbti` + `src/display_list/downstream_test.mbt` + GitHub PR Checks（`ubuntu-latest` / `macos-latest`）+ `origin/main` 干净克隆全量 `bash scripts/ci.sh`。
- **信任基**：同契约 1，加 GitHub Actions `.github/workflows/ci.yml` 与 Git 历史完整性。
- **未知即失败**：改动越界、`.deps/delta` 脏状态、源码出现 `extern`、`.mbti` 漂移、PR Check 未绿或 `origin/main` 干净克隆门禁失败均判失败。
- **残余容忍**：`0`（抄自 Task「价值判断」）。
- **资格化方式**：
  - 边界检查：仅新建与修改 `src/display_list/` 与 `docs/locus-display-list-and-wire/`（合入最新 `origin/main` 带来的主干提交除外）；零 `extern`；`.deps/delta` 零改动。
  - 下游消费：`src/display_list/downstream_test.mbt` 端到端演练 `Q-07` 两大宿主链路（Desktop 120Hz VSync 4K 双角微脏区 + `RxList` + `ShapedTextId` 编码解码；Web/Mobile 嵌入式 `1e7 px` 自由画布 + 圆角裁剪 + 贝塞尔路径 + 大阴影位移零序列化读取）。
  - 合入验证：PR 合并至 `main` 后，验收者从 `origin/main` 建立干净克隆并执行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 三后端零警告全绿。
- **立项期真实切片运行**：共享契约 1 基线切片（`102/102` 通过，`0` 失败，`0` 未知；冷运行 `3196 ms`，证据：`docs/locus-display-list-and-wire/evidence/d0/clean-clone-ci.txt`）。

## 6. 圈计划

### `M-01`（竖切）：`src/display_list/` 子包初始化、`RenderOp` 代数与脏区裁剪状态栈构建器（状态：`已完成`）
- **可观察的结果**：建成仅依赖 `math`/`primitive`/`scene` 的独立子包 `src/display_list/`，交付包外只读 17 变体 `pub enum RenderOp` 及全量净化智能构造器、`DisplayListConfig`、纯可序列化 `DisplayFrame`、`BuildStats`、严格 LIFO `validate_stack_balance`、脏区裁剪状态栈构建器 `build_display_list` / `build_display_list_with_stats`（含静态帧 `O(1)` 零指令、含 `root` 统一门控的大型场景剪枝计数、正向层叠序、双矩阵滚动与自身裁剪分离、`1e7 px` `Double` 精度及可选高分屏累积边缘像素对齐）、全量黑盒测试 `builder_test.mbt` 与自动生成的 `src/display_list/pkg.generated.mbti`，`bash scripts/ci.sh` 三后端零警告全绿并推送检查点至 `origin locus-display-list-and-wire`。
- **覆盖的 Task 要求**：`REQ-01`、`REQ-02`、`REQ-03`、`REQ-04`。
- **前置里程碑**：无。
- **验收命令**：
  - `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（于最后提交的干净克隆上执行）
  - 静态核查 `src/display_list/moon.pkg` 单向依赖合规、源码零 `extern`、`git diff c74ef3f..HEAD --name-only` 仅含 `src/display_list/` 与 `docs/locus-display-list-and-wire/`、`.deps/delta` 零改动。
- **退休的风险**：`R-03`。
- **进度量**：`requirements_verified(up)`（范围 `0..8`，本里程碑目标 `0 -> 4`）。
- **估算圈数及依据**：`1` 圈（引用本仓前序任务 `docs/locus-scene-graph/retro.md` 实测单位成本：工作者完整步 `~6.5 min/步`、验收者 `~3.3 min/圈` 含干净克隆 `3.2 s` 冷运行 `ci.sh`）。
- **量反映不了的完成条件**：静态帧 `frame.ops().is_empty() && stats.visited_nodes() == 0`；1,000+ 节点树单点局部脏区剪枝仅访问极少路径节点（`< 20`）；`root` 设 `opacity = 0.0` 或脏区在整树外时 `O(1)` 剪枝输出 `0` 指令；相邻 `50.5px` 兄弟在 `1x`/`2x` 像素对齐下世界边缘严格闭合零裂缝；所有早退分支下 `validate_stack_balance` 返回 `Ok(())`；分支已推送至 `origin locus-display-list-and-wire`。
- **初始步划分**：
  - `M-01 / Step 1`：新建 `src/display_list/moon.pkg`、`src/display_list/types.mbt`、`src/display_list/builder.mbt`、`src/display_list/builder_test.mbt`，执行 `bash scripts/update-mbti.sh && bash scripts/ci.sh`，自查并推送检查点至 `origin locus-display-list-and-wire`，标 `M-01` 为 `待审`。

### `M-02`：8 字节自然对齐小端二进制编解码协议、复用缓冲与下游 `Q-07` 消费核验（状态：`已完成`）
- **可观察的结果**：在 `src/display_list/` 交付 24 字节小端帧头 + 32 字节脏区 + 全记录 8 字节自然对齐的 `WireEncoder`（可复用 `@buffer.Buffer`）、`encode_frame`、全防御性 `decode_frame(Bytes) -> Result[DisplayFrame, WireError]`、`inspect_wire_layout`、全变体往返与全类畸形流负向测试 `wire_test.mbt` 以及模拟 `Q-07` 跨宿主消费的 `downstream_test.mbt`，更新零漂移 `src/display_list/pkg.generated.mbti`，`bash scripts/ci.sh` 三后端零警告全绿并推送检查点至 `origin locus-display-list-and-wire`。
- **覆盖的 Task 要求**：`REQ-05`、`REQ-06`、`REQ-07`、`REQ-08`（下游消费与 `.mbti` 部分）。
- **前置里程碑**：`M-01`。
- **验收命令**：
  - `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（于最后提交的干净克隆上执行）
  - 静态核查隔离边界与零 `extern` 合规。
- **退休的风险**：`R-04`（`R-05` 下游消费部分在 `M-02` 验证，PR 合入零冲突部分在 `M-03` 退休）。
- **进度量**：沿用 `requirements_verified(up)`（本里程碑目标 `4 -> 7`）。
- **估算圈数及依据**：`1` 圈（同上实测单位成本：工作者 `~6.5 min/步`、验收者 `~3.3 min/圈`）。
- **量反映不了的完成条件**：全部 17 项 `RenderOp` 及嵌套材质/阴影/渐变/路径/文本/图像在 `native`/`js`/`wasm-gc` 三后端 100% 无损往返等价；`inspect_wire_layout` 字节级断言每条记录 `offset % 8 == 0 && record_bytes % 8 == 0`；`WireEncoder` 连续大→小→空多帧复用零残留；全部畸形/截断/未对齐/非有限浮点/栈失衡负例安全返回明确 `Err(WireError)` 零 panic；分支已推送至 `origin locus-display-list-and-wire`。
- **初始步划分**：
  - `M-02 / Step 1`：新增 `src/display_list/wire.mbt`（或拆分为 `wire_types.mbt`/`wire_encode.mbt`/`wire_decode.mbt`）、更新 `src/display_list/moon.pkg` 加入 `moonbitlang/core/buffer`、新增 `src/display_list/wire_test.mbt` 与 `src/display_list/downstream_test.mbt`，执行 `bash scripts/update-mbti.sh && bash scripts/ci.sh`，自查并推送检查点至 `origin locus-display-list-and-wire`，标 `M-02` 为 `待审`。

### `M-03`：合并 `origin/main`、PR + GitHub CI 全绿合入 `main` 与 `origin/main` 干净克隆终验（状态：`已完成`）
- **可观察的结果**：将最新 `origin/main` 合并进 `locus-display-list-and-wire`（`git merge origin/main`，不用 rebase；冲突按仓库规则解决，共享台账与清单取并集），本地 `bash scripts/ci.sh` 三后端全绿，执行 `git push -u origin locus-display-list-and-wire`、`gh pr create --fill`、`gh pr checks --watch` 全绿、`gh pr merge --merge`（不传 `--delete-branch`）合入 `main`，最终由验收者在 `origin/main` 的干净克隆上独立运行 `bash scripts/ci.sh` 核验全部核心目标与约束通过。
- **覆盖的 Task 要求**：`REQ-08`（合入 `main` 与 `origin/main` 干净克隆终验）。
- **前置里程碑**：`M-02`。
- **验收命令**：
  - `git fetch origin && git merge-base --is-ancestor <pr_head_commit> origin/main`
  - 于 `origin/main` 的临时干净克隆目录运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 三后端零警告全绿
  - 核查 PR 状态为 `MERGED`、所有 GitHub Actions CI Checks 通过、`.deps/delta` 零改动。
- **退休的风险**：`R-05`。
- **进度量**：沿用 `requirements_verified(up)`（本里程碑目标 `7 -> 8`）。
- **估算圈数及依据**：`1` 圈（合并/PR/等待双平台 GitHub Actions CI 约 `3–5 min`，验收者于 `origin/main` 干净克隆终验约 `2.5–3.5 min`）。
- **量反映不了的完成条件**：PR 在 GitHub 上状态为 `MERGED`；`origin/main` 干净克隆上 `bash scripts/ci.sh` 在 `native`/`js`/`wasm-gc` 三后端 100% 通过且零警告；本地 worktree 保持在 `locus-display-list-and-wire` 分支且工作树干净。
- **初始步划分**：
  - `M-03 / Step 1`：执行 `git fetch origin && git merge origin/main`、`bash scripts/ci.sh`、`git push -u origin locus-display-list-and-wire`、`gh pr create --fill`、`gh pr checks --watch`、`gh pr merge --merge`，采集 PR 与 CI 证据至 `evidence/cycle-<c+1>/`，标 `M-03` 为 `待审`。

## 7. 估算与硬预算

- **预计总圈数 `C = 3`**：
  - 实测单位成本参考（来自本仓上一个已完成任务 `docs/locus-scene-graph/retro.md` 终止总结与本任务 `d0` 基线实测）：
    - 干净克隆冷运行 `bash scripts/ci.sh`：`3.20 s`（工作树热运行 `3.21 s`，102 个测试 × 3 后端）。
    - 工作者实测单位成本：`~6.5 min / 完整功能步`（定向续修步 `~2.5 min / 步`）。
    - 验收者实测单位成本：`~3.3 min / 圈`（含干净克隆全量门禁与独立对抗性探针）。
    - 历史运行期复评频率：`0.0`（`0/3`）。
  - 假设与核对点：假设 `M-01`（构建器）、`M-02`（二进制协议 + 下游消费）、`M-03`（合入 `main` + PR CI）各需 `1` 圈，总计 `3` 圈（预计总活动墙钟约 `25–35 min`）；每圈验收结束时按实测耗时、缺陷卡片数与推进速度核对 `C = 3`。
- **用户硬预算**（与估算独立，不随估算上调）：
  - 付费验证上限：`0 美元`（来源：Task「价值判断」与 `prompt/locus.md`「各项共同约定」；当前已用量：`0 美元`）。
  - 圈数与时间硬上限：无硬性限制（超过 `C` 不触发停止）。
