```text
status: 已完成
design-round: 0/3
cycle: 2/2
current-milestone: M-02
milestones: 2/2
risks: 5/5
progress: requirements_verified(up): 0, 3, 8
reentries: 0
next-step: 已完成
```

# locus-facade-and-parity 设计文档

## 1. 背景与基线

- **任务定位**：队列 `Q-07`（`fluxionlab/locus` 收官任务），在根包 `src/`（`fluxionlab/locus`）构建聚合六大子包的统一正交顶层门面（Facade）与可执行 `README.mbt.md` 文档，并建立覆盖三大 L3 宿主（Desktop / Web & Mobile）的端到端集成测试套件与三后端（含 `--release`）2,048 轮 Perceus 零泄漏压力门禁。
- **基线快照**（证据：`docs/locus-facade-and-parity/evidence/d0/baseline-env.txt`、`clean-clone-baseline-ci.txt`）：
  - Git revision：`c1691d308b774e5aab24d9ad166e8404782f855f`（`main...origin/main`，同步一致，无未提交产品代码改动）。
  - 工具链：`moon 0.1.20261207 (454d7df 2026-12-07)`、`node v26.13.0`、`gh` 已登录。
  - 上游只读依赖：`.deps/delta` 工作树干净（`## main...origin/main`）。
  - 全仓纯净性：`grep -rnE '\bextern\b' src/` 输出为空（`0` 处平台 FFI）。
  - 六大子包符号盘点：共 `66` 个公开类型/枚举（`math` 10、`primitive` 27、`spatial` 3、`scene` 3、`input` 13、`display_list` 10）、`12` 个顶层公开函数（`input` 6、`display_list` 6）与 `6` 个 Wire 协议常量（`display_list` 6），**跨包命名冲突为 `0`**，且全部结构体均封装私有字段或只读诊断计数，无内部私有槽位结构暴露。
  - 干净克隆基线门禁实测（`CLONE_HEAD=c1691d308b774e5aab24d9ad166e8404782f855f`）：
    - `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`：`native` / `js` / `wasm-gc` 三后端全部 `150/150 passed, 0 failed`，零警告，耗时 `3261 ms`。
    - 三后端全包 `--release --deny-warn`（显式枚举全部 7 个包 + `README.mbt.md`）：`native` `150/150`（`6756 ms`）、`js` `150/150`（`583 ms`）、`wasm-gc` `150/150`（`577 ms`），干净克隆全套合计 `11293 ms`。

## 2. 目标与完成定义

| Task 目标 / 要求 | 确立方式 | 覆盖里程碑 |
|---|---|---|
| 核心目标 1（统一根门面与可执行 `README.mbt.md`） | 契约 1（`bash scripts/ci.sh` + `src/pkg.generated.mbti` 符号全集与零私有槽位静态核验 + `src/locus_test.mbt` 全重导出黑盒测试） | `M-01` |
| 核心目标 2（跨三大 L3 宿主端到端集成验收） | 契约 2（`src/desktop_e2e_test.mbt` 链路 1 + `src/canvas_e2e_test.mbt` 链路 2 在三后端 debug 与 `--release --deny-warn` 全绿） | `M-02` |
| 核心目标 3（三后端 Perceus 零泄漏压力门禁与同步） | 契约 3（`src/parity_stress_test.mbt` 2,048 轮压力测试在三后端 debug 与 `--release --deny-warn` 全绿 + 零 `extern` + `.deps/delta` 零改动 + `HEAD == origin/main`） | `M-02` |
| `REQ-01`（承重：核心目标 1） | `src/facade.mbt` 重导出 66 类型/12 函数/6 常量 + 6 个顶层便捷入口 + 保留 `version()`，`src/locus_test.mbt` 仅导入 `@locus`/`@delta` 逐项覆盖 | `M-01` |
| `REQ-02`（承重：核心目标 1） | `bash scripts/update-mbti.sh` 生成 `src/pkg.generated.mbti` 零漂移，静态核验 0 私有槽位泄漏、6 子包 DAG 无环且原有 150 项单测零回归 | `M-01` |
| `REQ-03`（承重：核心目标 1） | `README.mbt.md` 4 组可执行 `mbt check` doctest 通过 `bash scripts/ci.sh` 三后端 `--deny-warn` | `M-01` |
| `REQ-04`（承重：核心目标 2） | `src/desktop_e2e_test.mbt` 仅通过 `@locus`/`@delta` 全量断言 Desktop 120Hz VSync 链路 1 及三重诊断归零 | `M-02` |
| `REQ-05`（承重：核心目标 2） | `src/canvas_e2e_test.mbt` 仅通过 `@locus`/`@delta` 全量断言 Web & Mobile 自由画布链路 2 及三重诊断归零 | `M-02` |
| `REQ-06`（承重：核心目标 3） | `src/parity_stress_test.mbt` 仅通过 `@locus`/`@delta` 运行 2,048 轮确定性随机压力测试并验证三重诊断严格归零 | `M-02` |
| `REQ-07`（承重：核心目标 1/2/3） | `git diff --name-only c1691d3..HEAD` 范围审计 + `grep -rnE '\bextern\b' src/` 为空 + `git -C .deps/delta diff --exit-code` | `M-01`、`M-02` |
| `REQ-08`（承重：核心目标 1/2/3） | 干净克隆运行 `bash scripts/ci.sh` 与三后端全包 `--release --deny-warn` 全绿，且 `git rev-parse HEAD == git rev-parse origin/main` | `M-01`、`M-02` |

**完成定义**：全部 3 份核心目标验收契约在干净克隆上通过、全部 5 条风险（`R-01`–`R-05`）状态为 `已退休`、全部 2 个里程碑（`M-01`、`M-02`）状态为 `已完成`、且终态代码已推送同步 `origin main`。

## 3. 决定登记

### D-01：根包 `src/moon.pkg` 依赖与文件布局
- **结论**：
  - `src/moon.pkg` 正式 `import` 六大内部子包（`fluxionlab/locus/{math,primitive,spatial,scene,input,display_list}`）与 `fluxionlab/delta/core`（仅为顶层便捷构造器 `scene_graph` / `pointer_router` 的 `@core.Runtime` 参数类型服务，不重导出 `@delta` 类型）；保留 `import { "fluxionlab/delta" } for "test"` 供黑盒测试与 `README.mbt.md` doctest 消费。
  - 源码与测试文件布局（所有生产文件名均不以 `_test.mbt` / `_wbtest.mbt` 结尾）：
    - `src/locus.mbt`：保留 `pub fn version() -> String`；
    - `src/facade.mbt`：六大子包 `pub using` 聚合重导出 + 6 个顶层便捷函数；
    - `src/locus_test.mbt`：根门面全符号覆盖与便捷入口黑盒单测；
    - `src/desktop_e2e_test.mbt`：链路 1（Desktop 120Hz VSync 全屏控件帧循环）端到端测试；
    - `src/canvas_e2e_test.mbt`：链路 2（Web & Mobile 自由矢量画布）端到端测试；
    - `src/parity_stress_test.mbt`：2,048 轮 Perceus 零泄漏三后端确定性压力测试。
- **理由**：与上游 `.deps/delta/src/facade.mbt` 惯例完全对齐；黑盒测试与 `README.mbt.md` 仅依赖 `@delta` 与 `@locus`，在编译期即强制验证单门面一站式完备性。
- **证据位置**：`.deps/delta/src/{moon.pkg,facade.mbt}`、`docs/locus-facade-and-parity/evidence/d0/baseline-env.txt`。
- **被否替代方案**：
  - 在 `src/facade.mbt` 中一并 `pub using` `@delta` 类型：否决，会与下游同时导入 `@delta` 产生 `RetainedDiagnostics` 语义混淆并扩大根包 API 耦合面。
  - 将全部端到端与压力测试堆入单一 `src/locus_test.mbt`：否决，不利于按三大验证维度清晰审查与定位回归。
- **若错了的返工后果**：需调整 `src/moon.pkg` 与重生成 `src/pkg.generated.mbti` 并重跑三后端测试（局限于 `src/`，不影响子包）。

### D-02：根门面全量 `pub using` 重导出清单与零私有槽位边界
- **结论**：在 `src/facade.mbt` 通过 `pub using` 完整重导出六大子包全部 `66` 个公开类型/枚举、`12` 个顶层公开函数与 `6` 个 Wire 协议常量：
  - `@math`（10 类型）：`Color`、`CornerRadii`、`Edges`、`GenArena`、`Rect`、`RoundedRect`、`SceneNodeId`、`Size`、`Transform2D`、`Vec2`；
  - `@primitive`（27 类型/枚举）：`BlendMode`、`BoxShadow`、`BoxVisual`、`ClipShape`、`FillRule`、`FlattenedSubpath`、`GradientStop`、`ImageFit`、`ImageId`、`ImageVisual`、`LinearGradient`、`NodeVisual`、`Paint`、`PathCommand`、`PathVisual`、`PointerEvents`、`RadialGradient`、`ShapedTextId`、`StrokeAlignment`、`StrokeCap`、`StrokeJoin`、`StrokeStyle`、`TextDecoration`、`TextRunVisual`、`VectorPath`、`VectorPathBuilder`、`VisualKind`；
  - `@spatial`（3 类型）：`DamageConfig`、`DamageTracker`、`SpatialIndex`；
  - `@scene`（3 类型）：`LayoutUpdate`、`RetainedDiagnostics`、`SceneGraph`；
  - `@input`（13 类型/枚举 + 6 函数）：`DispatchResult`、`HitTestEntry`、`HitTestOptions`、`HitTestResult`、`KeyModifiers`、`ListenerHandle`、`MouseButton`、`PointerEvent`、`PointerEventContext`、`PointerEventKind`、`PointerInput`、`PointerRouter`、`RouterDiagnostics`、`hit_test`、`hit_test_all`、`hit_test_with_stats`、`hit_test_xy`、`hit_test_xy_all`、`hit_test_xy_with_stats`；
  - `@display_list`（10 类型/枚举 + 6 函数 + 6 常量）：`BuildStats`、`DisplayFrame`、`DisplayListConfig`、`RenderOp`、`StackBalanceError`、`StackKind`、`WireEncoder`、`WireError`、`WireHeader`、`WireRecordSpan`、`build_display_list`、`build_display_list_with_stats`、`decode_frame`、`encode_frame`、`inspect_wire_layout`、`validate_stack_balance`、`WIRE_ALIGNMENT`、`WIRE_FLAG_PIXEL_SNAPPED`、`WIRE_HEADER_BYTES`、`WIRE_MAGIC`、`WIRE_RECT_BYTES`、`WIRE_VERSION`。
- **理由**：`d0` 全符号审计已证 0 命名冲突、0 内部私有槽位结构暴露；隔离实验 `pub-using-exp.txt` 已实测 MoonBit 1.0 `pub using` 对 `pub(all) enum`、`pub enum`（含模式匹配与智能构造）、`pub fn` 与 `pub const` 在三后端 `--deny-warn` 下完全生效且生成极简 `.mbti`。
- **证据位置**：`docs/locus-facade-and-parity/evidence/d0/baseline-env.txt`、`docs/locus-facade-and-parity/evidence/d0/pub-using-exp.txt`。
- **被否替代方案**：
  - 仅选择性重导出部分子包类型（如省略 `GenArena`、`SpatialIndex`、`DamageTracker` 或 `WIRE_*` 常量）：否决，下游自定义图元、高阶诊断或 Native C-FFI 解码校验被迫再额外导入子包，违背「仅导入 `fluxionlab/locus` 一站式完成」目标。
- **若错了的返工后果**：修改 `src/facade.mbt` 与 `src/pkg.generated.mbti` 并同步更新黑盒覆盖测试。

### D-03：精选顶层便捷入口与单帧管线函数
- **结论**：在 `src/facade.mbt` 中新增 6 个零逻辑拷贝、纯委托的顶层便捷函数（与 `version()` 共同构成 7 个根包自有值符号）：
  1. `pub fn scene_graph(rt : @core.Runtime, damage_config? : DamageConfig) -> SceneGraph`（委托 `SceneGraph::new(rt, damage_config?)`）
  2. `pub fn pointer_router(rt : @core.Runtime) -> PointerRouter`（委托 `PointerRouter::new(rt)`）
  3. `pub fn wire_encoder(capacity? : Int32) -> WireEncoder`（委托 `WireEncoder::new(capacity?)`）
  4. `pub fn render_frame(scene : SceneGraph, viewport? : Rect, config? : DisplayListConfig) -> DisplayFrame`（`let damage = scene.flush_frame(viewport?); build_display_list(scene, damage, config?)`）
  5. `pub fn render_frame_with_stats(scene : SceneGraph, viewport? : Rect, config? : DisplayListConfig) -> (DisplayFrame, BuildStats)`（`let damage = scene.flush_frame(viewport?); build_display_list_with_stats(scene, damage, config?)`）
  6. `pub fn render_frame_wire(scene : SceneGraph, viewport? : Rect, config? : DisplayListConfig, encoder? : WireEncoder) -> Bytes`（调用 `render_frame`，提供 `encoder` 时走 `enc.encode(frame)` 复用缓冲，否则走 `encode_frame(frame)`）
- **理由**：与 `@delta.atom`/`@delta.rx_list` 的顶层工厂人体工学一致，且为 Web/Desktop/Mobile 提供开箱即用的「刷清脏区 → 脏区裁剪显示列表 → 可复用编码器二进制编码」单帧管线；同时保持渲染管线与输入路由正交，不隐式触发 `PointerRouter::sync_hover` 回调。
- **证据位置**：`src/scene/pkg.generated.mbti`（L66、L75）、`src/input/pkg.generated.mbti`（L165）、`src/display_list/pkg.generated.mbti`（L24–L30、L127–L129）。
- **被否替代方案**：
  - 提供把 `SceneGraph` 与 `PointerRouter` 捆绑在一起的复合 `Engine` 包装结构体：否决，引入不必要的新状态容器，且无头场景渲染（纯画布导出/离线光栅化）不需要 `PointerRouter`。
- **若错了的返工后果**：调整 `src/facade.mbt` 函数签名、`src/pkg.generated.mbti` 与对应测试/README 示例。

### D-04：`README.mbt.md` 可执行文档规划
- **结论**：将 `README.mbt.md` 更新为面向 L3 宿主开发者的完整快速入门文档（含架构概览、开发门禁命令与 4 组仅导入 `@delta` 与 `@locus` 的可执行 `mbt check` doctest，每组均校验 `OwnerScope::dispose()` 后所有相关 `diagnostics().is_clean()`）：
  1. 响应式场景构建与 `@delta` 绑定（`version()`、`scene_graph`、`atom`/`computed`/`batch`、`bind_visual`/`bind_local_transform`）；
  2. 滚动裁剪容器、双矩阵分离与桌面 IME 光标 `local_to_world_rect` 查询；
  3. 脏区刷清、显示列表生成、`WireEncoder` 8 字节对齐二进制编解码往返与静态帧 0 指令验证；
  4. 精确几何指针命中（`hit_test`）与 `PointerRouter` 事件路由（Hover `Enter`/`Leave`、`set_pointer_capture` 与 `stop_propagation`）。
- **理由**：全面覆盖 `REQ-03` 指定的四大场景并由 `scripts/ci.sh` 在三后端 `--deny-warn` 自动校验，杜绝文档代码漂移。
- **证据位置**：`.deps/delta/README.mbt.md`、`scripts/ci.sh`（L39–L50）。
- **被否替代方案**：在 `README.mbt.md` 中使用非可执行 ` ```moonbit ` 静态代码块：否决，违背 `REQ-03` 将 doctest 纳入 `bash scripts/ci.sh` 全目标门禁的要求。
- **若错了的返工后果**：仅局部调整 `README.mbt.md` 并重跑 `bash scripts/ci.sh`。

### D-05：端到端验收测试与 2,048 轮 Perceus 压力测试架构
- **结论**：三套端到端与压力黑盒测试均严格只使用 `@locus` 与 `@delta`（禁止直接导入 6 个子包别名）：
  1. **`src/desktop_e2e_test.mbt`（链路 1）**：构建 4K（`3840 × 2160`）Desktop 120Hz VSync 全屏控件树，集成 `@delta.QueueScheduler`、派生 `Computed` 悬停/激活材质、`RxList` `Splice`/`Reorder`、模拟 `@layout` 64 位 `user_tag` 批量布局帧（含同帧卸载+新分配槽位复用后的过期 `user_tag` ABA 拦截验证与 `ShapedTextId` 替换/卸载退役排空精确校验）、滚动后 IME `local_to_world_rect` 校验、4K 双微脏区（`(10, 10, 2, 18)` + `(3800, 2130, 16, 16)`，断言严格 `2` 个独立脏矩形且总重绘面积 `< 1000.0`）、脏区裁剪 `DisplayFrame`（`culled_subtrees > 0`、`is_stack_balanced()`）经复用 `WireEncoder` 编码 + `inspect_wire_layout` 逐记录 `offset % 8 == 0` 校验 + `decode_frame` 无损等价往返、静态帧 0 指令断言、以及 `PointerRouter` 拖拽捕获（含跨界出裁剪区）/ LCA Hover `Enter`/`Leave` / `stop_propagation` 冒泡截断闭环；结束后断言三重 `diagnostics().is_clean()`。
  2. **`src/canvas_e2e_test.mbt`（链路 2）**：构建 Web & Mobile 自由矢量画布场景，分独立用例覆盖：(a) `1e7 px` 超大世界坐标平移+缩放往返精度（`< 1e-6`）、高分屏 `with_pixel_snap(2.0)` 相邻半像素兄弟闭合零裂缝与 Wire `f64` 无损往返；(b) 多层嵌套四角独立 `RoundedRect` 裁剪组 + 自交五角星（`EvenOdd` 中心空洞穿透）与同心圆环（`NonZero` 同向实心 vs 反向中空）的 `DisplayFrame` 指令输出（配对 `PushClipRoundedRect`/`PopClip`、`DrawPathFill`/`DrawPathStroke`）与精确 `hit_test` 轮廓/切角/空洞命中；(c) 带大模糊半径（`blur_radius = 24.0, spread_radius = 6.0`）外阴影节点同帧多变、高速跨屏位移、设 `visible = false`、直接 `remove_node` 四个阶段，逐帧断言上一帧完整 `rendered_world_aabb`（含阴影外扩）100% 落入当帧输出脏矩形覆盖范围（零幽灵像素）；(d) 静止指针下节点动画移走/隐藏/卸载后调用 `router.sync_hover(scene)` 精确派生 `Leave`→`Enter`（不冒泡）；每组用例结束断言三重 `diagnostics().is_clean()`。
  3. **`src/parity_stress_test.mbt`（Perceus 零泄漏三后端压力验证）**：使用固定确定性 32 位 Xorshift PRNG（确保 `native` / `js` / `wasm-gc` 执行完全同构的操作序列）运行 `2,048` 轮混合生命周期压力循环（动态父子嵌套 `OwnerScope` 创建与销毁、深层场景子树增删与 `reparent`/非法环路拦截、响应式闭包重复覆盖绑定、`@delta.batch` 与 `QueueScheduler` 驱动更新、`RxList` 批量 `Splice`/`Reorder`/`SetAt`/`Clear`、唯一递增 `ShapedTextId` 替换与随节点卸载并校验排空总量 `==` 分配总量、多指针 `0..3` 事件派发与带 `OwnerScope` 监听器注册、拖拽捕获中途卸载节点或销毁作用域、交替执行 `flush_frame` / `render_frame_wire` + `decode_frame` / `sync_hover` / `validate_spatial_invariants()`），每 256 轮附带阶段性作用域回收校验，第 2,048 轮全部回收后严格断言 `retired_shaped_count == allocated_shaped_count`、`scene.validate_spatial_invariants()`、`scene.diagnostics().is_clean()`、`router.diagnostics().is_clean()` 与 `rt.diagnostics().is_clean()`。
- **理由**：直击跨层拼接的全部高风险不变量，同时确定性 PRNG 保障三后端结果 100% 可复现、无偶发抖动，且控制压力循环单轮对象规模在有界常量级，使 2,048 轮在三后端 debug 与 `--release` 下均可在数秒内完成。
- **证据位置**：`docs/l2-architecture-and-seam-contract.md`（第 2–3 节）、`prompt/locus.md`（Q-07 正文）。
- **被否替代方案**：使用系统时间随机种子或无界增长节点池：否决，前者破坏确定性复现，后者会导致 `O(N^2)` 超时或掩盖中途销毁泄漏。
- **若错了的返工后果**：若端到端测试暴露子包跨层缺陷，按根因在对应子包最小修复并保留先红后绿回归测试。

### D-06：三后端 `--release --deny-warn` 全包权威门禁命令
- **结论**：以与 `scripts/ci.sh` 完全同构的包枚举命令作为本任务三后端 `--release` 权威验收命令：
  ```bash
  PKGS=(); while IFS= read -r f; do PKGS+=("$(dirname "$f")"); done < <(find ./src -name "moon.pkg" | sort)
  moon test --deny-warn --target native --release "${PKGS[@]}" README.mbt.md
  moon test --deny-warn --target js --release "${PKGS[@]}" README.mbt.md
  moon test --deny-warn --target wasm-gc --release "${PKGS[@]}" README.mbt.md
  ```
- **理由**：`d0` 实测（`evidence/d0/pub-using-exp.txt`、`clean-clone-baseline-ci.txt`）已证实 `moon 0.1.20261207` 拒绝 `./src/...` 路径（退出 255），而显式枚举全部 7 个仓库包 + `README.mbt.md` 能 100% 覆盖本仓全部测试且不误跑 `.deps/delta`，并严格开启 `--deny-warn`。
- **证据位置**：`docs/locus-facade-and-parity/evidence/d0/pub-using-exp.txt`、`docs/locus-facade-and-parity/evidence/d0/clean-clone-baseline-ci.txt`。
- **被否替代方案**：无参数运行 `moon test --target <t> --release`：否决，会把只读上游 `.deps/delta` 706 项测试（含 139 项 unsupported）混入结果并放大耗时 4 倍。
- **若错了的返工后果**：无（已于立项期实验证实）。

## 4. 风险清单

| 编号 | 状态 | 不确定的量 | 依赖它的决定 | 消除方式与分支 |
|---|---|---|---|---|
| `R-01` | `已退休` | 六大子包符号重导出是否存在命名冲突、私有槽位暴露，或 `pub using` 对 `pub const`/`pub enum` 在三后端不兼容 | `D-01`、`D-02` | **立项期义务已通过实验退休**：`d0` 全符号审计确认 66 类型 + 12 函数 + 6 常量零冲突、零私有槽位暴露；`evidence/d0/pub-using-exp.txt` 在三后端 `--deny-warn` 全绿证实 `pub using` 兼容。 |
| `R-02` | `已退休` | `moon test --release ./src/...` 路径语法及干净克隆三后端基线耗时 | `D-06`、估算 | **立项期义务已通过实验退休**：`evidence/d0/pub-using-exp.txt` 证实 `./src/...` 报错，`clean-clone-baseline-ci.txt` 证实显式 `PKGS` + `README.mbt.md` 三后端全绿且总耗时 `11.3 s`。 |
| `R-03` | `已退休` | `src/facade.mbt` 全量重导出 + 6 个便捷入口后，`src/pkg.generated.mbti` 是否产生未使用导入警告、冗余类型暴露或 `README.mbt.md` doctest 跨后端编译差异 | `D-01`–`D-04` | **已在 `Cycle 1` 经干净克隆独立验收退休**：`src/pkg.generated.mbti` 91/91 公开符号 0 私有槽位泄漏，`src/README.mbt.md -> ../README.mbt.md` 软链使 4 组 doctest 在三后端 debug 与 `--release --deny-warn` 全绿（`158/158`，零警告；证据：`evidence/cycle-1/acceptance-verification.txt`）。 |
| `R-04` | `已退休` | 链路 1（Desktop 4K/QueueScheduler/RxList/ABA/ShapedTextId/Wire/PointerRouter）与链路 2（`1e7 px`/多层圆角裁剪/贝塞尔路径/大模糊阴影零残影/`sync_hover`）端到端串联是否暴露既有子包跨层边界缺陷 | `D-05` | **已在 `Cycle 2` 经干净克隆独立验收退休**：`src/desktop_e2e_test.mbt`（2 项）与 `src/canvas_e2e_test.mbt`（4 项，含 `L-01` 显式 `QuadTo`/`CubicTo`）仅通过 `@locus`/`@delta` 一次全绿贯通，未暴露任何子包跨层缺陷，且独立负向探针（ABA/阴影残影/`EvenOdd`）均在运行时精准捕获回归（证据：`evidence/cycle-2/acceptance-verification.txt`）。 |
| `R-05` | `已退休` | 2,048 轮随机生命周期压力测试在 `native`/`js`/`wasm-gc` 的 debug 与 `--release`（尤其 `native --release` Perceus RC 优化路径）下是否存在隐藏引用环、`ShapedTextId` 漏退役或超时风险 | `D-05`、`D-06` | **已在 `Cycle 2` 经干净克隆独立验收退休**：`src/parity_stress_test.mbt` 2,048 轮确定性压力测试在三后端 debug 与 `--release --deny-warn` 全绿（干净克隆全套 `13 s`），三重诊断归零，且独立预清理探针证实 `OwnerScope::dispose()` 在 `scene.dispose()`/`router.dispose()` 之前即 100% 释放全部节点、绑定与监听（证据：`evidence/cycle-2/acceptance-verification.txt`）。 |

## 5. 验收契约

### 契约 1（对应核心目标 1：`REQ-01`、`REQ-02`、`REQ-03`、`REQ-07`、`REQ-08`）
- **类别**：A 类（确定性可执行门禁）
- **人口权威来源**：仓库内全部 7 个 `moon.pkg` 包（`find ./src -name "moon.pkg" | sort`）、`src/*/pkg.generated.mbti` 全部 84 个公开符号（66 类型 + 12 函数 + 6 常量）、`src/pkg.generated.mbti`、`README.mbt.md` 与 `src/` 全部源码文件。
- **信任基**：MoonBit `0.1.20261207` 编译器与三后端测试运行器（`native` / `js` / `wasm-gc`）、仓库既定门禁脚本 `scripts/ci.sh` 与 `git`。
- **未知即失败**：任何命令非零退出、任何编译警告、任何 `.mbti` 漂移/漏导符号/私有槽位暴露、任何 `extern` 出现或 `.deps/delta` 改动均判失败。
- **残余容忍**：`0`（抄录自 Task「价值判断」）。
- **资格化方式**：正向全量门禁 + 负向自查（例如临时移除某个 `pub using` 符号或破坏 `README.mbt.md` 断言时 `scripts/ci.sh` 立即变红，还原后全绿）。
- **命令清单与预期结果**：
  1. `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` → 退出 0，三后端零警告 100% 通过，`README.mbt.md` doctest 全部通过，`.mbti` 零漂移，`.deps/delta` 零改动。
  2. `src/pkg.generated.mbti` 符号完整性脚本核验 → 全部 66 个子包类型、12 个顶层函数、6 个 Wire 常量、7 个根包自有值符号（`version` + 6 个便捷入口）全部在列，0 缺失，0 内部私有槽位暴露。
  3. `grep -rnE '\bextern\b' src/` → 无输出（`0` 处）。
  4. `git rev-parse HEAD` 与 `git rev-parse origin/main` 相等（`M-01` 收口及终态同步）。
- **立项真实切片运行**（`evidence/d0/clean-clone-baseline-ci.txt`、`baseline-env.txt`、`pub-using-exp.txt`）：
  - 基线干净克隆 `bash scripts/ci.sh`：`150` passed / `0` failed / `0` unknown（`native`/`js`/`wasm-gc` 三后端均 `150/150`），实测耗时 `3261 ms`。
  - 符号审计实查全部 6 个子包（`6` 个样本，满足 `>= 5`）：`84` 公开符号、`0` 冲突、`0` 私有槽位；`pub using` 隔离实验三后端 `1/1` 通过。

### 契约 2（对应核心目标 2：`REQ-04`、`REQ-05`、`REQ-07`、`REQ-08`）
- **类别**：A 类（确定性可执行门禁）
- **人口权威来源**：`src/desktop_e2e_test.mbt`（链路 1 全量场景断言）与 `src/canvas_e2e_test.mbt`（链路 2 全量场景断言），以及 `src/` 全部既有 150 项单测。
- **信任基**：MoonBit `0.1.20261207` 编译器与三后端测试运行器、`scripts/ci.sh` 与 `git`。
- **未知即失败**：任一端到端断言失败、任一场景结束时三重 `diagnostics().is_clean()` 非 `true`、任一直接导入子包别名绕过 `@locus` 门面、或任一后端出现编译警告即失败。
- **残余容忍**：`0`（抄录自 Task「价值判断」）。
- **资格化方式**：正向三后端 debug + `--release --deny-warn` 全量通过 + 负向变异自查（例如在链路 1/2 中注入过期 `user_tag` 未拦截、阴影旧区漏报或 Wire 字节篡改，验证测试立即捕获失败，还原后全绿）。
- **命令清单与预期结果**：
  1. `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` → 三后端零警告 100% 通过。
  2. 三后端全包 `--release --deny-warn` 命令（`D-06`）→ `native` / `js` / `wasm-gc` 100% 通过、0 警告、0 失败。
  3. 静态检查 `src/{locus,desktop_e2e,canvas_e2e,parity_stress}_test.mbt` 不含 `@math.`/`@primitive.`/`@spatial.`/`@scene.`/`@input.`/`@display_list.` 直接子包引用（全部经 `@locus.` 与 `@delta.` 访问）。
- **立项真实切片运行**（`evidence/d0/clean-clone-baseline-ci.txt`）：
  - 基线干净克隆三后端 `--release --deny-warn` 全包实测：`native` `150/150`（`6756 ms`）、`js` `150/150`（`583 ms`）、`wasm-gc` `150/150`（`577 ms`），`0` failed / `0` unknown，干净克隆全套合计 `11293 ms`。

### 契约 3（对应核心目标 3：`REQ-06`、`REQ-07`、`REQ-08`）
- **类别**：A 类（确定性可执行门禁）
- **人口权威来源**：`src/parity_stress_test.mbt`（`>= 2,048` 轮混合操作与阶段性/终态三重诊断归零断言）、全仓 `src/` 全部 7 个包与 `README.mbt.md`、`git` 远端 `origin/main` 与 `.deps/delta`。
- **信任基**：MoonBit `0.1.20261207` 编译器与三后端（含 `--release`）运行器、`scripts/ci.sh` 与 `git`。
- **未知即失败**：任一后端 debug 或 `--release` 下压力轮次不足 `2,000`、任一 `ShapedTextId` 泄漏/重复退役、任一空间索引不变量违背、任一项诊断（`scene`/`router`/`rt`）非 `is_clean()`、存在 `extern`、`.deps/delta` 有 diff、或 `HEAD != origin/main` 均判失败。
- **残余容忍**：`0`（抄录自 Task「价值判断」）。
- **资格化方式**：正向干净克隆三后端 debug + `--release --deny-warn` 全量通过 + 负向自查（例如临时注释某个 `scope.dispose()` 或 `router.dispose()`，验证 `diagnostics().is_clean()` 断言立即失败，还原后全绿）。
- **命令清单与预期结果**：
  1. 干净克隆运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` → 退出 0，三后端 100% 通过、0 警告。
  2. 干净克隆运行 `D-06` 三后端全包 `--release --deny-warn` → `native` / `js` / `wasm-gc` 100% 通过、0 警告。
  3. 静态边界与远端核验：`grep -rnE '\bextern\b' src/` 为空、`git -C .deps/delta diff --exit-code` 退出 0、`git diff --name-only c1691d3..HEAD` 严格在允许边界内、`git rev-parse HEAD == git rev-parse origin/main`。
- **立项真实切片运行**（`evidence/d0/clean-clone-baseline-ci.txt`、`baseline-env.txt`）：
  - 基线干净克隆三后端 debug + `--release --deny-warn` 全部 `150/150` passed、`0` failed、`0` unknown，耗时 `11293 ms`；`0` 处 `extern`；`.deps/delta` 干净；`HEAD == origin/main == c1691d3`。

## 6. 圈计划

统一进度量：`requirements_verified(up)`（已由独立验收者验证闭合的编号要求数，范围 `0..8`，与前序 `Q-01`–`Q-06` 口径一致）。

### M-01（状态：`已完成`）— 统一根门面（Facade）+ 可执行 `README.mbt.md`（竖切片）
- **可观察结果**：`src/moon.pkg`、`src/facade.mbt`、`src/pkg.generated.mbti`、`src/locus_test.mbt` 与 `README.mbt.md` 就绪；下游仅导入 `@locus` 与 `@delta` 即可调用六大子包全部 84 个公开符号与 6 个顶层便捷入口，且 4 组 `README.mbt.md` `mbt check` doctest 在三后端零警告通过。
- **覆盖要求**：`REQ-01`、`REQ-02`、`REQ-03`（以及 `REQ-07`、`REQ-08` 在本里程碑的增量成立）。
- **前置里程碑**：无。
- **验收命令**：契约 1 全部命令 + `D-06` 三后端 `--release --deny-warn` + `git push origin main`。
- **退休的风险**：`R-03`。
- **进度量**：`requirements_verified(up)`（预期由 `0` 推进至 `3`）。
- **估算圈数及依据**：`1` 圈（参照本仓 `Q-04` / `Q-05` 终止总结实测单位成本：纯编码功能步 `~5.5–6.5 min`，干净克隆验收 `~3.25–3.5 min`）。
- **量反映不了的完成条件**：`src/pkg.generated.mbti` 清晰正交、0 内部私有槽位泄漏；`src/locus_test.mbt` 与 `README.mbt.md` 零直接子包导入；检查点与文档均已推送同步 `origin main`。
- **初始步划分**：
  - `M-01 / Step 1`：更新 `src/moon.pkg`、编写 `src/facade.mbt`、扩展 `src/locus_test.mbt`、重写 `README.mbt.md`（4 组可执行 doctest）、运行 `bash scripts/update-mbti.sh`、完成负向自查与全量门禁（`bash scripts/ci.sh` + 三后端 `--release --deny-warn`）、提交并推送 `origin main`，标 `M-01` 为 `待审`。

### M-02（状态：`已完成`）— 三大 L3 宿主端到端集成验收 + 2,048 轮 Perceus 零泄漏三后端压力门禁 + 全量同步终验
- **可观察结果**：`src/desktop_e2e_test.mbt`（链路 1）、`src/canvas_e2e_test.mbt`（链路 2）与 `src/parity_stress_test.mbt`（2,048 轮压力测试）全部仅通过 `@locus` 与 `@delta` 运行，在干净克隆的 `native` / `js` / `wasm-gc` 三后端 debug 与 `--release --deny-warn` 下 100% 零警告通过，所有用例结束时三重诊断严格归零，且 `HEAD == origin/main`。
- **覆盖要求**：`REQ-04`、`REQ-05`、`REQ-06`、`REQ-07`、`REQ-08`。
- **前置里程碑**：`M-01`。
- **验收命令**：契约 1、2、3 全部命令（干净克隆上运行 `bash scripts/ci.sh` + `D-06` 三后端 `--release --deny-warn` + 静态边界/零 `extern`/`.deps/delta`/远端同步核验）。
- **退休的风险**：`R-04`、`R-05`。
- **进度量**：`requirements_verified(up)`（预期由 `3` 推进至 `8`）。
- **估算圈数及依据**：`1` 圈（参照 `Q-04` `M-02` 实测工作者 `~7 min`、验收者 `~3.5 min`；若端到端暴露跨层子包缺陷则由同一步续用定向闭合，耗时约 `+3 min`）。
- **量反映不了的完成条件**：三套端到端/压力测试文件零子包直连导入；2,048 轮压力测试在三后端 debug 与 `--release` 下均确定性通过且无超时；若对子包做过最小根因修复，所有子包单向无环 DAG 与既有 150 项单测零回归；终态提交同步 `origin main`。
- **初始步划分**：
  - `M-02 / Step 1`：实现 `src/desktop_e2e_test.mbt`、`src/canvas_e2e_test.mbt`、`src/parity_stress_test.mbt`（及如暴露跨层根因缺陷时的最小子包修复与 `.mbti` 同步），完成负向自查与全量门禁（`bash scripts/ci.sh` + 三后端 `--release --deny-warn`），提交并推送 `origin main`，标 `M-02` 为 `待审`。

## 7. 估算与硬预算

- **预计总圈数**：`C = 2`（`M-01` 1 圈 + `M-02` 1 圈）。
- **实测单位成本参考**（取自本仓上一主干任务 `docs/locus-scene-graph/retro.md` 与 `docs/locus-hit-test-and-input/retro.md` 终止总结，及本任务 `d0` 干净克隆实测）：
  - 工作者纯编码功能步：`~6.0–7.0 min / 步`（定向续修步：`~2.5–3.0 min / 步`）；
  - 独立验收者每圈（含干净克隆全量门禁 + 对抗探针）：`~3.0–4.0 min / 圈`（其中干净克隆 `bash scripts/ci.sh` + 三后端 `--release --deny-warn` 实测 `11.3 s`）；
  - 运行期复评频率：参考前序任务 `0.0–0.2` 次/圈。
- **假设与下一次核对点**：假设 `M-01` 与 `M-02` 均在首轮或最多 1 次同一步续用内闭合且未暴露需重设计的子包结构性缺陷；下一次核对点为 `Cycle 1`（`M-01` 验收后）。
- **硬预算**（与估算独立列明，不得随估算上调）：
  - 付费验证上限：`0 美元`（来源：Task「价值判断」 / `prompt/locus.md`「各项共同约定」）；已用量：`0 美元`。
  - 时间与圈数硬上限：无硬限额（超过 `C = 2` 不触发停止）。
