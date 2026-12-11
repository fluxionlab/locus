# locus 项目画像

## 1. 项目定位

`fluxionlab/locus` 是 FluxionLab 全栈跨端软件栈的 **L2 纯 MoonBit 保留模式（Retained-Mode）响应式 2D 矢量场景图代数内核**（原 TypeScript 2D 引擎 `axle` 的全新重构版），直接建立在 L0 增量响应式与集合代数底座 `fluxionlab/delta`（`@delta`）之上，并遵循跨仓接缝规范 [`docs/l2-architecture-and-seam-contract.md`](l2-architecture-and-seam-contract.md)。

它在五端架构中承担三大渲染与几何交互职责：作为 L3 Desktop 桌面组（`macOS + Windows`）的全屏 GPU 控件场景树与指针命中底座；作为 L3 Web 组（`fluxionlab/facet`）嵌入 DOM 的高性能自由画布内核；以及作为 L3 Mobile 移动组（`fluxionlab/basis`）嵌入原生视图树的局部高帧率图形画布内核。

本仓库的权威工程规则为 `docs/agent-project-profile.md`（本文件）、跨仓契约 `docs/l2-architecture-and-seam-contract.md` 与门禁脚本 `scripts/ci.sh`。

## 2. 功能目标

### 长期产品目标与核心概念

1. **无环保留场景树与 `@delta` 响应式绑定**：基于 Arena 代数句柄维护 2D 场景节点树（容器/滚动裁剪组、圆角与边框阴影盒、矢量路径、复用外部已塑形句柄的文本图元、图像引用），支持将视觉材质、仿射变换、滚动偏移与子图层列表直接绑定到 `@delta` 响应式读取源及 `RxList` `ListPatch`，并挂靠 `@delta.OwnerScope` 自动清理。
2. **世界变换级联与有界多矩形脏区追踪（Damage Tracking）**：
   - 严格区分节点自身视觉/裁剪框变换与仅作用于子节点的滚动平移，增量更新受影响子树的世界仿射矩阵与局部/世界坐标换算（支撑桌面输入法光标与无障碍窗口坐标查询）；
   - 准确追踪含描边与阴影外扩在内的节点变更前后及卸载前的世界包围盒，输出有界多矩形最小重绘区域（避免屏幕远端微小并发更新退化为全屏重绘，静态帧零重绘开销）。
3. **几何指针命中测试与交互事件路由（Hit-Testing & Pointer Routing）**：综合可见性、穿透策略、裁剪区形状、逆仿射变换、绘制层叠序与精确几何轮廓执行命中判定，并在指针移动或场景动态变化时增量维护命中路径差分，准确派生 Hover（`enter` / `leave`）、按下/抬起/滚轮/取消及指针捕获（Pointer Capture）与冒泡路由。
4. **平台无关渲染指令流输出**：按脏区域裁剪生成平台无关的 2D 绘制与状态栈指令，同时提供面向 `--target js` / `wasm-gc` 的零序列化结构化读取与面向 `--target native` 单帧单次跨 C-FFI 的连续扁平二进制编码。

### 明确的非目标（首期边界）

- 不在本仓内实现 Flexbox / CSS Grid 约束布局求解（归属 `fluxionlab/layout`，本仓通过跨仓几何接缝接收外部布局结果或直接运行自由画布变换）；
- 不在核心包内直接调用 Metal、Direct3D、Vulkan、OpenGL、Skia 或浏览器 `<canvas>` DOM FFI（宿主光栅化驱动位于 L3/L4 消费本仓输出的绘制指令与脏区域）；
- 不包含虚拟滚动列表窗口计算或撤销历史栈等业务级无头数据投影（归属 `fluxionlab/headless`）。

## 3. 技术目标

1. **Perceus 零泄漏保证**：严禁在场景节点、空间索引或事件监听器之间建立双向对象强引用环；所有生命周期单测须同时验证本库 `RetainedDiagnostics` 与 `@delta.Runtime::diagnostics()` 严格归零。
2. **严格的增量复杂度与零幽灵像素不变量**：局部节点属性变更或卸载时，矩阵级联与空间索引更新须与受影响子树规模 `O(|Δ_scene|)` 成正比；节点位移或销毁必须完整覆盖旧渲染区域（零屏幕残影），静态帧必须零绘制指令输出。
3. **跨仓度量衡与接缝一致**：严格遵守 [`docs/l2-architecture-and-seam-contract.md`](l2-architecture-and-seam-contract.md) 规定的坐标系、`Double` 逻辑像素精度、自身与子级滚动变换分离语义及自然字节对齐要求。
4. **三后端一等公民全绿**：全部源码与测试必须在 `--target native`、`--target js`、`--target wasm-gc` 三个后端下编译零警告且测试 100% 通过。
5. **演进阶段态度**：全新构建期无历史兼容负担，优先保证代数模型正交性、几何精确度与代码精简度。

## 4. 代码职责

为支持多模块并行演进且避免包级 `moon.pkg` 与 `pkg.generated.mbti` 冲突，源码在 `src/` 下按单向无环子包分层组织（具体内部数据结构在各实施任务方案中演进，严禁反向跨层依赖）：

- 2D 几何与线性代数底座（代数句柄、点、空安全矩形、圆角矩形、仿射矩阵及求逆、颜色）；
- 视觉图元与材质描述层（填充、描边、阴影、裁剪形状、路径命令与指针穿透属性）；
- Arena 保留场景树、响应式同步与帧级世界包围盒状态管理层；
- 空间加速索引与多矩形脏区域合并层；
- 几何指针命中测试与 Hover/Capture/冒泡事件路由层；
- 平台无关渲染指令生成与扁平二进制序列化层；
- `src/`（根包 `fluxionlab/locus`）：轻量统一门面（Facade）。

## 5. 编码与修改原则

1. **根因修复原则**：遇到坐标偏移、裁剪漏判、阴影拖影残影或命中错位时，必须在仿射变换复合律与帧包围盒生命周期层面定位根因，严禁用“强制全屏重绘”绕过脏区域缺陷。
2. **生成文件纪律**：所有 `pkg.generated.mbti` 由 `bash scripts/update-mbti.sh` 自动生成并纳入 Git 跟踪，严禁手工编辑，亦严禁不带路径裸跑 `moon info` 触碰 `.deps/delta`。
3. **MoonBit 类型与内存铁律**：公开函数写明完整类型签名；内部句柄使用 `#valtype` 代数整型且禁止伪造裸下标；奇异矩阵求逆等边界必须通过类型安全返回值（如 `Option`）显式处理，严禁产出 `NaN` / `Infinity` 污染场景坐标。
4. **外部仓库只读纪律**：上游 `fluxionlab/delta`（工作区软链 `.deps/delta`）对本仓库严格只读，严禁修改本仓库之外的任何文件。

## 6. 调研入口

- **本仓与跨仓权威规范**：`docs/agent-project-profile.md`、`docs/l2-architecture-and-seam-contract.md`、`AGENTS.md`、`scripts/ci.sh`。
- **上游 `@delta` 接口契约（严格只读）**：`.deps/delta/src/pkg.generated.mbti` 及 `.deps/delta/src/{core,patch,list}/pkg.generated.mbti`（运行 `bash scripts/ensure-deps.sh` 后自动就绪；留意环境 `OwnerScope` 生命周期、`RxList::on_change` 的 `ListPatch` 语义及 `Atom`/`Computed` 类型分离特性）。

## 7. 测试与运行环境

- **标准门禁命令（A 类可执行验收契约）**：
  ```bash
  bash scripts/ci.sh
  ```
  依次强制检查：`.deps/delta` 工作区链接、`moon fmt --check`、全子包 `.mbti` 接口零漂移且无未跟踪残留、三后端（`native` / `js` / `wasm-gc`）`moon check --deny-warn` 与 `moon test` 全量通过，以及上游 `.deps/delta` 零改动。
- **外部资源与并发说明**：全部核心测试均为纯内存几何与渲染指令断言，无需 GPU 上下文或浏览器进程，支持多个 Git worktree 完全并行独立执行 `bash scripts/ci.sh`。
