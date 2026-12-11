# locus 项目画像

## 1. 项目定位

`fluxionlab/locus` 是 FluxionLab 全栈跨端技术栈的 **L2 纯 MoonBit 保留模式（Retained-Mode）响应式 2D 矢量场景图代数内核**（原 TypeScript 2D 引擎 `axle` 的全新重构演进版），直接构建在 L0 无环响应式与集合代数底座 `fluxionlab/delta`（`@delta`）之上，并严格遵循跨仓规范 [`docs/l2-architecture-and-seam-contract.md`](l2-architecture-and-seam-contract.md)。

它在整个五端体系中承担 **「一核三用」** 的枢纽职责：
1. **在 L3 Desktop 桌面组（`macOS + Windows`）中**：作为**全屏 GPU 控件渲染与指针事件路由底座**——接收 `fluxionlab/layout` 增量产出的 `LayoutPatch`（布局框 `Rect`、溢出滚动域 `content_size` 与已塑形文本句柄 `shaped_text_id`），增量计算世界变换矩阵、脏矩形（`DamageRect`）与高密度桌面 Hover/点击命中栈，并向底层 Metal / Direct3D 12 / Direct2D 输出单帧扁平渲染指令缓冲；
2. **在 L3 Web 组（`fluxionlab/facet`）中**：作为嵌入语义化 DOM 树中的高性能 **`<LocusSurface>` 自由画布引擎**（输出结构化 `Array[RenderOp]` 与 `DamageRect` 直驱 Canvas2D / WebGPU，承载无限白板、节点编辑器与高频数据可视化）；
3. **在 L3 Mobile 移动组（`fluxionlab/basis`：`iOS + Android`）中**：作为嵌入原生视图树中的局部 **`<LocusView>` 高帧率图形画布节点**（单帧单次 C-FFI 提交扁平渲染指令流至 `CAMetalLayer` / `Vulkan`）。

核心架构方向：**100% 纯 MoonBit 三后端同构（本仓严禁耦合任何特定 GPU / OS / DOM FFI）、Arena 代数句柄（`#valtype` `SceneNodeId`）无环场景树、`@delta` 信号与 `RxList` 图层拓扑增量同步、R-Tree / 层次包围盒增量脏区域追踪（静态帧零 GPU 重绘），以及考虑逆变换与裁剪区的精确几何 Hit-Testing 与 Hover 状态机。**

---

## 2. 功能目标与核心概念

1. **Arena 无环保留场景树与 `@delta` 直驱绑定（`SceneGraph`）**：
   - 节点类型覆盖：容器组（`Group` / 滚动裁剪组 `ClipGroup`）、矩形与四角独立圆角矩形（含边框与内外阴影）、任意贝塞尔矢量路径（`Path`）、文本段落图元（`TextRun`，直接复用 `@layout` 测得的 `shaped_text_id : Int32` 避免二次塑形）与位图/纹理引用（`Image`）；
   - 支持 `@delta.Atom` 绑定任意视觉槽位（局部变换 `Transform2D`、填充 `Paint`、描边、不透明度、可见性）以及 `@delta.RxList` 驱动子图层 `ListPatch`（`Splice` / `Reorder` / `SetAt`）`O(|Δ|)` 增量增删改排；
   - 提供与 `@layout` 零阻抗对接的 `apply_layout_frame(node, x, y, width, height, content_w, content_h, shaped_text_id)` 快速通道；
   - 全部节点与响应式订阅自动挂靠活跃 `@delta.OwnerScope`，卸载后槽位与订阅严格归零。
2. **增量世界变换级联与空间脏区域合并（`Transform2D` & `DamageTracker`）**：
   - 父节点平移/缩放/旋转（如无限画布视口摄像机变换）或局部视觉属性变更时，仅沿脏子树重算世界仿射矩阵与合成不透明度；
   - 记录脏节点变更前后的世界空间轴对齐包围盒（`Old World AABB` 与 `New World AABB`），自动合并重叠/相邻脏矩形输出当帧最小重绘区域 `Array[Rect]`（若当帧无实质视觉变化则输出空切片，通知 L3/L4 跳过 GPU 光栅化）。
3. **几何指针命中测试与桌面级交互路由（`HitTester` & `PointerRouter`）**：
   - 输入视口逻辑坐标 `(x, y)`，结合空间索引加速、裁剪组边界拦截、逆仿射矩阵局域化、矢量几何包含判定与 `PointerEvents`（`Auto` / `None` / `BoxNone`）策略，精确返回命中路径；
   - 内置前后命中栈增量差分器：在指针移动或场景节点自身动画移出指针下方时，自动计算最小公共祖先并精确派发无闪烁的 `pointer_enter` / `pointer_leave`（Hover）、`pointer_down/move/up`、滚轮及 Pointer Capture 状态机。
4. **双模态渲染指令输出（结构化 `RenderOp` 切片 + 小端扁平二进制缓冲）**：
   - 按脏区域裁剪不可见子树后，生成平台无关的绘制指令序列（`PushClip`、`PopClip`、`PushOpacityLayer`、`PopLayer`、`DrawRect`、`DrawRoundedRect`、`DrawPath`、`DrawTextRun`、`DrawImage`）；
   - `--target js` / `wasm-gc` 下可直接零拷贝遍历 `Array[RenderOp]`；`--target native` 下通过小端二进制编码器序列化为无堆指针字节缓冲，供宿主单帧单次跨 C-FFI 读取。

### 明确的非目标

- 不在本仓内编写 Flexbox / CSS Grid 布局约束求解（职责归属 `fluxionlab/layout`）；
- 不直接链接 Metal、Direct3D 12、Vulkan、Skia、OpenGL 或浏览器 `<canvas>` DOM API（所有宿主光栅化驱动位于 L3/L4 消费本仓 `display_list` 输出）；
- 不内置业务级高阶无头投影如虚拟滚动列表或表单校验（职责归属 `fluxionlab/headless`）。

---

## 3. 技术目标与不变量

1. **Perceus 零内存泄漏**：场景树父子/兄弟与空间索引引用全部采用 `#valtype` `SceneNodeId` 整型句柄，严禁双向对象强引用；所有单测结尾必须同时断言 `scene.diagnostics().is_clean()` 与 `rt.diagnostics().is_clean()`。
2. **严格的 `O(|Δ_scene|)` 更新与局部脏区不变量**：在 10,000 节点场景中修改单个叶节点的颜色或局部坐标时，世界矩阵重算节点数必须与受影响子树成正比（单叶节点为 `O(1)`），且生成的 `DamageRect` 严格包围该节点新旧包围盒而非退化为全屏重绘。
3. **跨仓几何与文本句柄零偏差**：坐标与尺寸统一采用 `Double`（逻辑像素，左上角原点，`+X` 向右、`+Y` 向下，弧度顺时针），集合索引与句柄采用 `Int32`，文本图元原生接收 `shaped_text_id : Int32`，严格对齐 [`docs/l2-architecture-and-seam-contract.md`](l2-architecture-and-seam-contract.md)。
4. **三后端一等公民门禁**：`--target native`、`--target js`、`--target wasm-gc` 编译零警告、测试 100% 全绿。

---

## 4. 子包分层与代码职责

仓库按严格单向无环 DAG 划分为 6 个子包与 1 个根门面包：

- `src/math/`（`fluxionlab/locus/math`）：`SceneNodeId`、`Vec2`、`Rect`、`CornerRadii`、`RoundedRect`、`Transform2D`（仿射变换求逆、复合、点与 AABB 变换）及 `#valtype` `Color`。最底层包，不依赖仓库内其它子包。
- `src/primitive/`（`fluxionlab/locus/primitive`）：`Paint`、`StrokeStyle`、`BoxShadow`、`ClipShape`、`PathCommand`、`TextRunPrimitive`（含 `shaped_text_id : Int32`）、`PointerEvents` 与 `NodeVisual`。仅依赖 `src/math`。
- `src/scene/`（`fluxionlab/locus/scene`）：Arena 场景节点池、`@delta.OwnerScope` 自动卸载、`@delta.Atom` / `@delta.RxList` 响应式同步、`apply_layout_frame` 跨仓拼接通道、世界矩阵与世界 AABB 增量级联及 `RetainedDiagnostics`。依赖 `fluxionlab/delta`、`src/math`、`src/primitive`。
- `src/spatial/`（`fluxionlab/locus/spatial`）：层次包围盒 / 空间索引加速结构与 `DamageTracker` 新旧包围盒脏区域合并器。依赖 `src/math`、`src/scene`。
- `src/input/`（`fluxionlab/locus/input`）：考虑裁剪与逆矩阵的几何 `hit_test`、指针捕获（Pointer Capture）与前后命中栈差分 `PointerRouter`（精确派生 `enter`/`leave` Hover 与冒泡事件）。依赖 `src/math`、`src/primitive`、`src/scene`、`src/spatial`。
- `src/display_list/`（`fluxionlab/locus/display_list`）：基于脏矩形裁剪的 `RenderOp` 指令生成与面向 Native FFI 的小端扁平二进制编码器。依赖 `src/math`、`src/primitive`、`src/scene`、`src/spatial`。
- `src/`（根门面 `fluxionlab/locus`）：统一导出核心公开类型与构造器。

---

## 5. 推荐演进里程碑（供后续独立 Session 接力执行）

1. **M1 — 2D 数学底座、Arena 场景树与 `@delta` 响应式图层同步（`math` + `primitive` + `scene`）**：完成仿射变换矩阵与逆变换、圆角/路径/文本图元模型、Arena 生命周期与 `RxList` 子图层 `ListPatch` 增量同步及 `apply_layout_frame` 接口验证。
2. **M2 — 空间索引与增量脏矩形追踪（`spatial`）**：实现节点新旧世界 AABB 追踪、重叠/相邻脏区域合并与视口裁剪过滤，验证静态帧零脏区与局部变更 `O(1)` 脏区不变量。
3. **M3 — 精确几何 Hit-Testing 与桌面级指针/Hover 路由（`input`）**：实现含旋转缩放逆矩阵、圆角/裁剪组拦截与矢量路径命中的 `hit_test`，以及完备的 `pointer_enter`/`pointer_leave`/Capture/冒泡路由状态机。
4. **M4 — 双模态渲染指令生成与扁平二进制编码（`display_list` + `bench`）**：完成脏区裁剪 `RenderOp` 树遍历输出与小端字节缓冲序列化往返校验，建立万级图元增量更新与命中测试基准门禁。

---

## 6. 编码原则、上游入口与 CI 门禁

- **上游只读契约**：`../delta/src/pkg.generated.mbti`、`../delta/src/core/pkg.generated.mbti`、`../delta/src/list/pkg.generated.mbti`、`../delta/src/patch/pkg.generated.mbti`（严格只读）。
- **跨仓拼接铁律**：修改 `Rect`、`Transform2D`、`TextRunPrimitive`、`apply_layout_frame` 或 `display_list` 二进制头格式前，必须核对 [`docs/l2-architecture-and-seam-contract.md`](l2-architecture-and-seam-contract.md)。
- **统一本地门禁（A 类验收契约）**：
  ```bash
  bash scripts/ci.sh
  ```
