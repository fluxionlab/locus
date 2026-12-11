# locus 项目画像

## 1. 项目定位

`fluxionlab/locus` 是 FluxionLab 全栈跨端技术栈的 **L2 纯 MoonBit 保留模式（Retained-Mode）响应式 2D 矢量场景图代数内核**（原 TypeScript 2D 引擎 `axle` 的全新重构演进版），直接构建在 L0 无环响应式与集合代数底座 `fluxionlab/delta`（`@delta`）之上，并严格遵循跨仓规范 [`docs/l2-architecture-and-seam-contract.md`](l2-architecture-and-seam-contract.md)。

它在整个五端体系中承担 **「一核三用」** 的枢纽职责：
1. **L3 Desktop 桌面组（`macOS + Windows`）的全屏 GPU 控件渲染与指针路由底座**：通过 `SceneNodeId::from_u64(user_tag)` 与 `apply_layout_scalars` 零转换接收 `fluxionlab/layout` 的增量 `LayoutPatch`，增量维护世界矩阵、新旧包围盒多矩形脏区列表（`Array[Rect]`）与高精度几何命中/Hover 栈，并为系统输入法（IME）与无障碍树提供 `local_to_world_rect` / `ancestors` 查询，单帧一次 C-FFI 输出 8 字节对齐扁平渲染指令流；
2. **L3 Web 组（`fluxionlab/facet`）的嵌入式 `<LocusSurface>` 自由画布引擎**：零序列化遍历结构化 `Array[RenderOp]` 与 `damage_rects` 直驱 Canvas2D / WebGPU；
3. **L3 Mobile 移动组（`fluxionlab/basis`：`iOS + Android`）的嵌入式 `<LocusView>` 画布节点**：单帧一次 C-FFI 提交扁平渲染指令流至 `CAMetalLayer` / `Vulkan`。

---

## 2. 功能目标与核心架构不变量

1. **Arena 无环场景树、双矩阵运动学分裂律（`W_self` vs `W_children`）与唯一文本句柄事实源**：
   - 节点句柄 `SceneNodeId` 严禁暴露裸下标 `new(index, gen)`，仅提供 `none()` 与 64 位 `to_u64()` / `from_u64()`（携带 32 位代数防 ABA）；
   - **运动学唯一标准**：节点自身图元与 `ClipShape` 定义在局部盒 `[0, 0, w, h]` 内；`W_self(N)` 复合父级 `W_children`、布局位移 `(rect.x, rect.y)` 与绕 `transform_origin` 的 `local_transform`；**唯有子节点**通过 `W_children(N) = W_self(N) * Translate(-scroll.x, -scroll.y)` 继承滚动偏移，确保滚动容器自身的背景、阴影与裁剪框绝不随内容滚走；
   - **消除 `shaped_text_id` 双源分裂**：`shaped_text_id : Int32` 与 `first_baseline : Double` 唯一存于 `SceneSlot` 几何槽位（由 `apply_layout_scalars` 或 `set_shaped_text` 更新），`NodeVisual`（`VisualKind::Text`）仅承载颜色/装饰材质；
   - **响应式闭包绑定与幂等销毁**：`bind_visual`、`bind_transform`、`bind_scroll_offset` 统一接收可追踪读取闭包 `() -> T`（支持 `Atom`、`Computed` 与派生表达式），槽位自有 `EffectHandle?` 确保早期 `remove_node`、重复绑定或环境 `OwnerScope` 销毁均零残留释放。
2. **帧锁存 `rendered_world_aabb`、卸载墓碑脏区与有界多矩形合并（`DamageTracker`）**：
   - **根除幽灵像素（Ghost Pixels）**：`SceneSlot` 锁存上一已提交帧的含描边/阴影外扩（`NodeVisual::visual_outset`）世界包围盒 `rendered_world_aabb : Rect?`；帧内任何属性变更或响应式 flush 仅置脏标记而绝不覆盖 `rendered_world_aabb`；当节点通过 `remove_node` 或 `OwnerScope::dispose()` 卸载时，自动将其 `rendered_world_aabb` 推入 `removed_world_aabbs` 墓碑队列；
   - **拒绝全屏退化合并**：`DamageTracker::sync_and_flush` 输出 `Array[Rect]`（仅在两脏区合并面积不显著大于各自面积之和时合并），确保 4K 桌面上左上角 `2×18` 闪烁光标与右下角 `16×16` 状态指示器保持为两个独立微小脏矩形，静态帧返回空数组跳过 GPU 提交。
3. **几何指针命中、圆角/裁剪拦截与桌面级事件路由（`HitTest` & `PointerRouter`）**：
   - 严格区分 `PointerEvents`（`Auto`、`None`、`BoxNone` 容器透传、`BoxOnly`），先在 `W_self` 下校验 `visible`、奇异矩阵求逆与 `ClipShape`（含四角独立 `RoundedRect`），再在 `W_children` 下按逆绘制序（`z_index` 降序）递归命中子节点；
   - `PointerEvent` 完整携带 `pointer_id`、`MouseButton`（左/右/中键）、`KeyModifiers`（Shift/Ctrl/Alt/Meta）、`click_count`（双击/三击）及 `Cancel`（拖拽中途卸载或窗口失焦保护），并返回完整命中祖先路径以支撑 LCA `Enter`/`Leave` Hover 与事件冒泡。
4. **完备状态栈 `RenderOp` 与 24 字节 8 字节对齐二进制协议（`display_list`）**：
   - `RenderOp` 支持变换栈（`PushTransform` / `PopTransform`）、任意形状裁剪栈（`PushClip(ClipShape)` / `PopClip`）、群组不透明度离屏合成层（`PushOpacityLayer` / `PopLayer`）以及矩形/四角圆角矩形/阴影/路径/文本/图像绘制；
   - 二进制协议采用 **24 字节（8 字节对齐）帧头**，显式携带 `damage_count` 与 `command_count`，大坐标世界矩阵在 MoonBit 侧先以 `f64` 复合抵消后再输出。

---

## 3. 子包分层与单向依赖 DAG

- `src/math/`（`fluxionlab/locus/math`）：`SceneNodeId`（`none()` / `to_u64()` / `from_u64()`）、`Vec2`、`Edges`、`Rect`（空矩形安全 `union`/`intersection`/半开 `contains`/`inflate`）、`CornerRadii`、`RoundedRect`（精确圆角几何命中）、`Transform2D`（复合、旋转、奇异安全 `inverse() -> Transform2D?`、AABB 变换）及 `Color`。零内部依赖。
- `src/primitive/`（`fluxionlab/locus/primitive`）：`Paint`、`StrokeStyle`、`BoxShadow`、`ClipShape`、`PathCommand`、`PointerEvents`、`VisualKind` 与 `NodeVisual`（含 `visual_outset()` 墨水外扩计算）。仅依赖 `src/math`。
- `src/scene/`（`fluxionlab/locus/scene`）：Arena 场景树拓扑（父子/`z_index`/祖先链）、环境与显式 `OwnerScope` 托管、槽位自有 `EffectHandle` 响应式绑定、`W_self`/`W_children` 世界矩阵求值、`local_to_world_rect`（服务 OS IME / 无障碍）、`rendered_world_aabb` 帧锁存与 `removed_world_aabbs` 卸载脏区队列、`apply_layout_scalars` 跨仓通道及 `RetainedDiagnostics`。依赖 `fluxionlab/delta`、`src/math`、`src/primitive`。
- `src/spatial/`（`fluxionlab/locus/spatial`）：空间索引与有界多矩形 `DamageTracker`（消费 `scene` 脏通道输出 `Array[Rect]`）。依赖 `src/math`、`src/scene`。
- `src/input/`（`fluxionlab/locus/input`）：`MouseButton`、`KeyModifiers`、`PointerEventKind`、`PointerEvent`、`HitTestEntry`、精确几何 `hit_test` 与 `PointerRouter`（Hover / Capture / 冒泡）。依赖 `src/math`、`src/primitive`、`src/scene`。
- `src/display_list/`（`fluxionlab/locus/display_list`）：脏区裁剪 `RenderOp` 显示列表构建器与 24 字节头 8 字节对齐小端二进制编码器。依赖 `src/math`、`src/primitive`、`src/scene`、`src/spatial`。
- `src/`（根门面 `fluxionlab/locus`）：统一重导出全部公开类型、枚举与入口函数。

---

## 4. 演进里程碑（供后续独立 Session 接力执行）

1. **M1 — 完整场景树拓扑、`RxList` 子图层同步与 `W_self`/`W_children` 级联缓存（`math` + `primitive` + `scene`）**：补齐 `bind_children_list`（处理 `Splice`/`Reorder` 重叠脏区）、渐变/路径图元及深层矩阵级联白盒测试。
2. **M2 — R-Tree / BVH 空间加速索引与多矩形 `DamageTracker` 调优（`spatial`）**：实现万级节点局部查询加速与视口裁剪多脏区合并启发式。
3. **M3 — 矢量路径命中与有状态 `PointerRouter`（`input`）**：完成 Pointer Capture、LCA `Enter`/`Leave` Hover 差分（含节点动画移出静止指针下方的重判定）与冒泡拦截单测。
4. **M4 — 完整状态栈裁剪 `display_list` 与 8 字节对齐二进制编解码器（`display_list` + `bench`）**：完成圆角/离屏透明层/路径二进制序列化往返测试与万级图元帧生成基准测试。

---

## 5. 开发纪律与门禁命令

- 接口更新：`bash scripts/update-mbti.sh`（严禁裸跑 `moon info`）。
- 标准验收门禁：`bash scripts/ci.sh`（三后端零警告编译与测试全绿）。
