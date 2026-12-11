```text
status: 已完成
design-round: 1/3
cycle: 5/4
current-milestone: M-03
milestones: 3/3
risks: 5/5
progress: requirements_verified(up): 0, 3, 4, 7, 8
reentries: 0
next-step: 无（全部里程碑已完成、全部风险已退休，任务终态已完成）
```

# locus-hit-test-and-input 设计文档

## 1. 背景与基线

- **任务目标定位**：构建 `fluxionlab/locus` 的精确几何指针命中测试与有状态交互事件路由子包 `src/input/`（包路径 `fluxionlab/locus/input`），严格建立在已合入 `main` 的 `src/math/`（Q-01）、`src/primitive/`（Q-02）、`src/spatial/`（Q-03）、`src/scene/`（Q-04）与只读上游 `fluxionlab/delta` 之上，在隔离 worktree 分支 `locus-hit-test-and-input` 上与 `Q-06`（`src/display_list/`）并行推进，为下游 `Q-07` 根门面与五端宿主提供几何精确、零悬垂、Perceus 零泄漏的输入引擎。
- **基线状态**（证据：`docs/locus-hit-test-and-input/evidence/d0/baseline-env.txt`、`docs/locus-hit-test-and-input/evidence/d0/warm-ci.txt`、`docs/locus-hit-test-and-input/evidence/d0/clean-clone-ci.txt`）：
  - Git revision：`72289161e79072245405275792cb39c12201a26f`（分支 `locus-hit-test-and-input`，从 `main` 切出；基线工作树除新建的 `docs/locus-hit-test-and-input/` 外干净）。
  - 工具链：`moon 0.1.20261207 (454d7df 2026-12-07)`、`node v26.13.0`、`gh` 已认证（`sskyy`，`repo` scope）；`.deps/delta -> /Users/draco/Work/fluxionlab/delta`（只读且工作树干净）。
  - GitHub Actions：`.github/workflows/ci.yml` 配置 `ubuntu-latest` 与 `macos-latest` 双平台 PR CI，执行 `bash scripts/ci.sh`。
  - 基线测试：`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 **`102/102 passed, 0 failed`**、零警告（worktree 首次运行 `4407 ms`，临时干净克隆透传 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta` 冷运行 `3226 ms`）。
  - 上游只读契约核实（逐符号审阅 `src/scene/pkg.generated.mbti`、`src/primitive/pkg.generated.mbti`、`src/math/pkg.generated.mbti`、`.deps/delta/src/core/pkg.generated.mbti` 及 `src/primitive/visual.mbt`、`src/scene/kinematics.mbt`）：
    - `SceneGraph` 已完备导出：`root`、`contains`、`visible`、`is_effectively_visible`、`visual`、`size`、`rect`、`children_in_paint_order`、`ancestors`、`path_from_root`、`world_self_transform`、`world_children_transform`、`world_to_local_point`、`local_to_world_point`、`is_dirty`、`query_point`、`query_point_each`、`runtime`。
    - `NodeVisual` / `ClipShape` / `PointerEvents` / `BoxVisual` / `PathVisual` / `ImageVisual` / `TextRunVisual` 已完备导出 `clip().contains_local_point`、`pointer_events().tests_self()` / `tests_children()`、`BoxVisual::contains_local_point`（含四角独立圆角切角与 `Center`/`Outside` 描边外扩，忽略外投影）、`PathVisual::contains_local_point`（含 `NonZero`/`EvenOdd` 填充与描边轮廓）与 `ImageVisual::contains_local_point`；且 `src/primitive/visual.mbt`（L815、L890）与 `src/scene/kinematics.mbt`（L541–L546）明确约定 `node.visual.clip()` 裁剪**后代节点**（在 `node` 的 `W_self` 局部空间求值），而节点自身命中轮廓由 `visual.kind()` 与祖先裁剪共同决定。
    - `@delta/core` 已完备导出 `Runtime::current_scope`、`create_scope`、`with_scope`、`dispose_scope`、`OwnerScope::is_alive`、`on_cleanup`、`diagnostics().is_clean()`。

## 2. 目标与完成定义

| 要求 | 承重核心目标 | 确立方式 |
|---|---|---|
| 核心目标 1：精确几何指针命中测试引擎 `hit_test` | 核心目标 1 | 验收契约 1（`src/input/hit_test_test.mbt` 全量几何与边界断言 + `bash scripts/ci.sh` 三后端零警告全绿） |
| 核心目标 2：有状态多指针事件路由器 `PointerRouter` | 核心目标 2 | 验收契约 2（`src/input/router_test.mbt` 全量状态机与双重 `diagnostics().is_clean()` 断言 + `bash scripts/ci.sh` 三后端零警告全绿） |
| 核心目标 3：并行隔离交付与 `origin/main` 干净合入 | 核心目标 3 | 验收契约 3（diff 边界与零 `extern` 核查 + `src/input/downstream_test.mbt` + PR CI 双平台全绿 + `gh pr merge --merge` + `origin/main` 干净克隆 `bash scripts/ci.sh` 全绿） |
| `REQ-01` 独立子包、单向依赖与并行 worktree 强隔离 | 核心目标 1、3 | 核查 `src/input/moon.pkg` 仅导入允许上游集合中实际消费的包、零 `extern`、所有 `Eq` 结构零 `NaN`、改动仅限 `src/input/` 与 `docs/locus-hit-test-and-input/`、`.mbti` 零漂移 |
| `REQ-02` 双矩阵、`W_self` 裁剪门控、逆绘制序与奇异/不可见跳过 | 核心目标 1 | 单测覆盖原始非有限坐标（`hit_test_xy` 传入 `NaN`/`±Infinity` 返回 `None`）、`visible == false`、奇异 `W_self`（`scale(0, 0)` 等）安全跳过、四角独立 `RoundedRect` 与 `VectorPath` 裁剪门控（滚出子节点零误命中）、正负 `z_index` 与同 `z_index` 子列表逆序命中、可选空间索引剪枝与全树遍历 100% 等价（含 `allowed_children` 剪枝复杂度）及脏帧自动回退 |
| `REQ-03` 四种 `PointerEvents`、精确窄相轮廓与 `Array[HitTestEntry]` 路径 | 核心目标 1 | 单测覆盖 `Auto`/`None`/`BoxNone`/`BoxOnly`、`Container` 透传、`Box` 圆角切角与 `Center`/`Outside` 描边外扩（外投影不扩大命中区）、`Path` `NonZero`/`EvenOdd` 中空圆环穿透与描边轮廓命中、`TextRun`/`Image` 命中，以及根到目标 `HitTestEntry` 局部坐标精确性 |
| `REQ-04` 桌面与多点触控级多指针事件模型 | 核心目标 2 | 单测覆盖多 `pointer_id` 并发隔离、`MouseButton`（`None`/`Left`/`Right`/`Middle`/`Back`/`Forward`）、`KeyModifiers`、`click_count`、`Wheel(delta_x, delta_y)`、7 类 `PointerEventKind` 及非有限/负值参数规范化 |
| `REQ-05` Pointer Capture 跨界拖拽与中途卸载自愈 | 核心目标 2 | 单测覆盖 `set_pointer_capture` / `release_pointer_capture`、`Up`/`Cancel` 自动释放、跨几何与裁剪区边界 `Move`/`Up` 定向派发与实时 `world_to_local_point`，以及拖拽中途 `remove_node` / `OwnerScope::dispose()` 自动发出 `Cancel`、清理捕获与死节点监听器并重算当前位置 Hover |
| `REQ-06` 基于 LCA 的增量 Hover 差分与静止指针 `sync_hover` | 核心目标 2 | 单测覆盖指针移动及静止指针下场景发生滚动、动画位移、显隐切换、`z_index` 变更、节点卸载后调用 `sync_hover(SceneGraph)` 产生的精确 LCA `Leave`（自底向上、不冒泡）与 `Enter`（自顶向下、不冒泡）序列 |
| `REQ-07` 无环监听器表、`@delta.OwnerScope` 清理与冒泡路由 | 核心目标 2 | 单测覆盖显式 `scope?` 与环境 `rt.current_scope()` 自动挂靠、拒绝已销毁作用域、手动解绑与 `OwnerScope::dispose()` 与节点移除清理、重入修改监听器安全、`Down`/`Up`/`Move`/`Wheel` 自底向上冒泡与 `stop_propagation()` 截断、双重 `router.diagnostics().is_clean() && rt.diagnostics().is_clean()` |
| `REQ-08` 下游消费核验与 PR+CI 合入 `main` 干净克隆终验 | 核心目标 3 | `src/input/downstream_test.mbt` + `git merge origin/main` + `bash scripts/ci.sh` + `gh pr create --fill` + `gh pr checks --watch` + `gh pr merge --merge` + `origin/main` 干净克隆 `bash scripts/ci.sh` 三后端零警告全绿 |

**完成定义**：全部 3 份核心目标验收契约通过，全部风险（`R-01`..`R-05`）均已退休，全部里程碑（`M-01`、`M-02`、`M-03`）状态为 `已完成`，PR 已合入 `main` 且验收者在 `origin/main` 干净克隆上运行 `bash scripts/ci.sh` 三后端零警告全绿。

## 3. 决定登记

### D-01：子包文件布局、最小单向依赖与并行 worktree 强隔离边界
- **结论**：新建独立子包 `src/input/`（包路径 `fluxionlab/locus/input`）：
  - `src/input/moon.pkg` 在生产 `import` 中仅导入实际消费的上游包 `"fluxionlab/delta/core" @delta_core`、`"fluxionlab/locus/math"`、`"fluxionlab/locus/primitive"`、`"fluxionlab/locus/scene"`（在 `M-01` 尚未实现 `PointerRouter` 前可仅导入实际使用的 `math`/`primitive`/`scene`，避免 `--deny-warn` 对未使用包告警，待 `M-02` 加入 `delta/core`；`for "test"` 按需导入 `"fluxionlab/delta"` 等）。由于 `SceneGraph::query_point` 已封装对 `SpatialIndex` 的委托调用，生产代码无需重复导入 `@spatial` 符号，严格处于 `{fluxionlab/delta, math, primitive, spatial, scene}` 单向无环边界之内。
  - 源码按职责拆分为：
    - `src/input/hit_testing.mbt`（原规划 `src/input/hit_test.mbt`；`c1` 运行期复评修订：MoonBit 编译器将所有后缀为 `*_test.mbt` 的文件无条件识别为黑盒测试文件，导致 `moon info` 导出 `.mbti` 为空且触发 `Error [0029] Unused package`；仅将内部生产文件名改为 `hit_testing.mbt`，`D-02` 全部公开类型与函数名保持 100% 不变：`HitTestEntry`、`HitTestResult`、`HitTestOptions`、`hit_test`、`hit_test_xy`、`hit_test_with_stats`、`hit_test_xy_with_stats`、`hit_test_all`、`hit_test_xy_all`；经同类检查其余生产文件 `events.mbt`、`router.mbt` 均不触发 `*_test.mbt`/`*_wbtest.mbt` 后缀规则）；
    - `src/input/events.mbt`（`MouseButton`、`KeyModifiers`、`PointerEventKind`、`PointerInput`、`PointerEvent`、`PointerEventContext`、`DispatchResult`、`ListenerHandle`、`RouterDiagnostics`）；
    - `src/input/router.mbt`（`PointerRouter` 多指针状态、指针捕获、LCA Hover 差分与 `sync_hover`、无环监听器表与冒泡路由）；
    - `src/input/hit_test_test.mbt`、`src/input/router_test.mbt`、`src/input/downstream_test.mbt`（黑盒测试）；
    - `src/input/pkg.generated.mbti`（仅由 `bash scripts/update-mbti.sh` 自动生成）。
  - 严禁修改 `src/math/`、`src/primitive/`、`src/spatial/`、`src/scene/`、`src/moon.pkg`、`src/locus.mbt`、`.deps/delta` 或仓库根级共享文件。
- **理由**：遵守 `Q-05` 并行 worktree 强隔离约束与 `--deny-warn` 纪律，确保与并行运行的 `Q-06`（`src/display_list/`）合入 `main` 零冲突。
- **证据位置**：`prompt/locus.md` Q-05 正文、`docs/locus-hit-test-and-input/evidence/d0/baseline-env.txt`、`src/scene/moon.pkg`。
- **被否替代方案**：在 `src/input/moon.pkg` 预先导入未使用的 `fluxionlab/locus/spatial` 或 `fluxionlab/delta/list`（在 `--deny-warn` 下会编译失败）；或在 `src/locus.mbt` 提前 re-export（直接违反并行边界并与 `Q-06` 冲突）。
- **若错的返工后果**：触碰非归属包或根包会违反隔离边界并在 PR 合入 `main` 时引发与 `Q-06` 的合并冲突。

### D-02：`hit_test` 双矩阵求值、`W_self` 局部裁剪门控、逆绘制层叠序与窄相轮廓判定
- **结论**：
  - 公开类型与入口：
    - `HitTestEntry`（`#derive(Eq, Debug)`）：持有 `node : @math.SceneNodeId` 与 `local_pos : @math.Vec2`（该节点 `W_self` 局部空间坐标），提供 `node()`、`local_pos()`。
    - `HitTestResult`（`#derive(Eq, Debug)`）：持有 `target : @math.SceneNodeId`、`local_pos : @math.Vec2`、`world_pos : @math.Vec2` 与根到目标路径 `path : Array[HitTestEntry]`（含 `root` 至 `target` 完整祖先链，与 `SceneGraph::path_from_root` 顺序一致），提供 `target()`、`local_pos()`、`world_pos()`、`path()`（防御性拷贝）、`node_path() -> Array[@math.SceneNodeId]`、`depth() -> Int32`。
    - `HitTestOptions`（`#derive(Eq, Debug)`）：持有 `tolerance : Double?`（可选曲线展平容差，`None` 沿用 `src/primitive` 默认值；`Some(t)` 若非有限或 `<= 0.0` 规范为 `None`）与 `use_spatial_index : Bool`（默认 `false`），提供 `default()`、`spatial_pruned()`、`with_tolerance(...)`、`with_spatial_index(...)`。
    - `@math.Vec2` 坐标入口：`hit_test(scene : @scene.SceneGraph, world_pos : @math.Vec2, options? : HitTestOptions) -> HitTestResult?`、`hit_test_with_stats(...) -> (HitTestResult?, Int32)`（额外返回本次实际进入遍历的节点计数）与 `hit_test_all(...) -> Array[HitTestResult]`（返回全部命中节点，按逆绘制前到后序排列）。说明：`@math.Vec2` 在 `src/math/primitives.mbt` 中已由构造器保证坐标恒为有限值。
    - 原始 `Double` 坐标入口（可黑盒触发非有限坐标拒绝）：`hit_test_xy(scene, x : Double, y : Double, options? : HitTestOptions) -> HitTestResult?`、`hit_test_xy_with_stats(scene, x : Double, y : Double, options? : HitTestOptions) -> (HitTestResult?, Int32)` 与 `hit_test_xy_all(scene, x : Double, y : Double, options? : HitTestOptions) -> Array[HitTestResult]`。三入口均先经 `@math.Vec2::try_new(x, y)` 校验，若任一分量为 `NaN` / `±Infinity`（返回 `None`），立即短路返回 `None` / `(None, 0)` / `[]`，绝不落到 `(0.0, 0.0)` 误命中原点图元；校验通过后委托至对应的 `hit_test*` 实现。
  - **严格门控与遍历顺序**（直接消费 `SceneGraph::world_to_local_point` 作为 `W_self` 逆变换单一事实源，零公式漂移）：
    1. 检查 `scene.visible(node) == Some(true)`，不可见节点跳过整棵子树。
    2. 检查 `pe = vis.pointer_events()`；若 `!pe.tests_self() && !pe.tests_children()`（`PointerEvents::None`），跳过整棵子树。
    3. 计算 `local_pt = scene.world_to_local_point(node, world_pos)`（基于 `W_self(node).inverse()`）；返回 `None`（奇异/不可逆矩阵）或非有限点时，安全跳过本节点及整棵子树（不产出 `NaN`）。
    4. 将 `HitTestEntry(node, local_pt)` 压入当前路径栈。
    5. **在 `W_self` 局部空间执行后代裁剪门控**：计算 `clip_ok = vis.clip().contains_local_point(local_pt, tolerance?)`（精确覆盖 `ClipShape::None`、`Rect`、四角独立 `RoundedRect` 切角与任意 `VectorPath`）。仅当 `pe.tests_children() && clip_ok` 时，按**逆绘制层叠序**（`z_index` 降序、同 `z_index` 按子列表逆序）探测受 `W_children = W_self * Translate(-scroll.x, -scroll.y)` 支配的子节点；全树模式下取 `scene.children_in_paint_order(node)` 并从 `len - 1` 递减至 `0`，剪枝模式下按下方 `allowed_children` 局部排序访问；`hit_test` 首个命中的子节点立即返回，`hit_test_all` 收集全部命中后继续。
    6. **自身窄相轮廓判定**（`hit_test` 无子节点命中或 `hit_test_all` 探测完子节点后，且 `pe.tests_self()` 为真）：
       - `VisualKind::Container` → `false`；
       - `VisualKind::Box(bv)` → `bv.contains_local_point(size, local_pt)`（严格遵守四角独立圆角切角与 `Center`/`Outside` 描边外扩，忽略外投影）；
       - `VisualKind::Path(pv)` → `pv.contains_local_point(local_pt, tolerance?)`（严格遵守 `NonZero`/`EvenOdd` 填充规则与描边宽度/端点/连接/斜接上限/对齐）；
       - `VisualKind::TextRun(tv)` → `tv.is_visible() && Rect::from_origin_size(Vec2::zero(), size).contains_point(local_pt)`；
       - `VisualKind::Image(iv)` → `iv.contains_local_point(size, local_pt)`（校验 `ImageId::is_valid()` 与圆角切角）。
       说明：`self.clip` 按 `src/primitive/visual.mbt`（L815、L890）与 `src/scene/kinematics.mbt`（L541–L546）的统一定义仅裁剪后代节点（不裁断自身外描边 `Outside` 命中；对自身带相同圆角的滚动容器，其 `BoxVisual::contains_local_point` 同样拒绝圆角切角外点击）。
  - **可选空间索引剪枝路径（`use_spatial_index = true`，统一覆盖 `hit_test*` / `hit_test_with_stats*` / `hit_test_all*`）**：
    - 当 `!scene.is_dirty()` 时，先调用 `scene.query_point(world_pos)` 在 `O(log N + k)` 内取得 `rendered_world_aabb` 包含 `world_pos` 的候选叶节点列表（若为空立即返回 `None` / `(None, 0)` / `[]`）。
    - 基于候选节点的 `scene.path_from_root(cid)` 在 `O(k * depth)` 内构建按父节点索引的紧凑邻接表 `allowed_children : Map[@math.SceneNodeId, Array[@math.SceneNodeId]]`（配合去重集合确保每个子边只入表一次）。
    - 剪枝遍历至节点 `node` 时直接读取 `kids = allowed_children.get(node)`（规模 `m <= k`），**绝不无条件调用 `scene.children_in_paint_order(node)` 拷贝或排序全部 `N` 个直接子节点**：
      - `m == 0`：无待访子节点（`O(1)`）；
      - `m == 1`：直接 `O(1)` 下潜 `kids[0]`（完全不访问 `scene.children`）；
      - `m > 1`：先读取这 `m` 个候选子节点的 `z_index` 并按 `z_index` 降序排序（`O(m log m)`）；若 `m` 个候选子节点的 `z_index` 互不相同则直接按该顺序遍历（零全量扫描）；仅当存在至少两个候选子节点共享同一 `z_index` 时，读取一次 `scene.children(node)` 为并列 `z_index` 子集按逆插入序决胜，既保持 100% 精确逆绘制序，又在平坦千节点画布（单点命中 `k = 1` 或不同 `z_index` 重叠）上达成真实 `O(log N + k * depth)`。
    - 当 `scene.is_dirty()` 为 `true`（帧尚未 `flush_frame`）时，自动透明回退到全树精确遍历（且访问计数如实反映全树遍历节点数），杜绝使用旧帧锁存 `SpatialIndex` 产生陈旧误判。
    - 默认 `use_spatial_index = false` 保证对 `opacity == 0.0` 或 `BoxVisual(fill=None)` 等无墨水透明命中热区 100% 精确命中。
- **理由**：同时补齐原始 `Double` 非有限坐标可黑盒验证拒绝入口与 `allowed_children` 紧凑剪枝邻接表，避免 `children_in_paint_order` 在平坦千节点树上退化为 `O(N)`/`O(N log N)`，并保持与 `src/primitive` 和 `src/scene` 单一事实源一致。
- **证据位置**：`src/math/primitives.mbt`（L49–L62、`Vec2::try_new`）、`src/primitive/visual.mbt`（L54–L65、L508–L531、L656–L668、L815、L890）、`src/scene/kinematics.mbt`（L287–L300、L541–L546）、`src/scene/scene_graph.mbt`（L499–L546）、`src/scene/downstream_test.mbt`（L4–L59）。
- **被否替代方案**：仅提供 `@math.Vec2` 入口并依赖死代码 `world_pos.is_finite()`（非有限原始坐标会在构造 `Vec2::new` 时被静默归零至 `(0,0)`）；或剪枝遍历仍调用 `scene.children_in_paint_order(node)`（在平坦千节点树上产生 `O(N)` 拷贝与排序退化）；或无条件用 `SpatialIndex` 剪枝（脏帧错位且透明热区失灵）。
- **若错的返工后果**：非有限坐标误命中原点、千节点平坦画布剪枝退化为 `O(N)`，或裁剪门控顺序错误导致滚出子节点误命中。

### D-03：多指针事件代数与零 `NaN` 值模型（`events.mbt`）
- **结论**：
  - `MouseButton`（`#derive(Eq, Hash, Debug)`）：`None`、`Left`、`Right`、`Middle`、`Back`、`Forward`（覆盖无按键/左/右/中/侧键）。
  - `KeyModifiers`（`#derive(Eq, Hash, Debug)`）：私有布尔字段 `shift`、`ctrl`、`alt`、`meta`，提供 `none()`、`new(shift?, ctrl?, alt?, meta?)` 与只读访问器 `shift()`、`ctrl()`、`alt()`、`meta()`、`is_empty()`。
  - `PointerEventKind`（`#derive(Eq, Hash, Debug)`）：`Down`、`Move`、`Up`、`Wheel`、`Cancel`、`Enter`、`Leave`，提供 `bubbles(Self) -> Bool`（`Down`/`Up`/`Move`/`Wheel` 返回 `true`，`Cancel`/`Enter`/`Leave` 返回 `false`）。
  - `PointerInput`（`#derive(Eq, Debug)`）：规范化输入事件值（`pointer_id : Int32`、`kind : PointerEventKind`、`world_pos : @math.Vec2` 依托 `Vec2` 构造器保证有限性、`button : MouseButton`、`modifiers : KeyModifiers`、`click_count : Int32` 钳制 `>= 0`、`delta_x : Double` / `delta_y : Double` 非有限及 `-0.0` 规范化为 `0.0`），提供语义化构造器 `down`、`move_to`、`up`、`wheel`、`cancel` 与只读访问器（需要拒绝原始非有限宿主坐标时调用方应先经 `@math.Vec2::try_new(x, y)` 过滤）。
  - `PointerEvent`（`#derive(Eq, Debug)`）：派发事件不可变快照，含 `pointer_id`、`kind`、`target`、`current_target`、`world_pos`、`local_pos`（`current_target` 的 `W_self` 局部坐标）、`target_local_pos`（`target` 的 `W_self` 局部坐标）、`button`、`modifiers`、`click_count`、`delta_x`、`delta_y`、`is_captured : Bool`。
  - `PointerEventContext`：传入回调 `(PointerEventContext) -> Unit` 的单次派发上下文，提供 `event()`、`stop_propagation()`、`is_propagation_stopped()`、`stop_immediate_propagation()`、`is_immediate_propagation_stopped()`。
  - `DispatchResult`（`#derive(Eq, Debug)`）：返回本次 `dispatch` / `sync_hover` 实际派发的有序 `events() -> Array[PointerEvent]`（防御性拷贝）、`target() -> @math.SceneNodeId?`（主输入事件目标）与 `propagation_stopped() -> Bool`。
  - `ListenerHandle`（`#valtype`，`#derive(Eq, Hash, Debug)`）：不透明监听器句柄，提供 `none()`、`is_valid()`、`is_none()`（不暴露裸构造器）。
  - `RouterDiagnostics`（`#derive(Eq, Debug)`）：公开字段 `active_listeners : Int32`、`active_listener_scopes : Int32`、`active_pointers : Int32`、`active_captures : Int32`；方法 `is_clean(Self) -> Bool` 定义为 `self.active_listeners == 0 && self.active_listener_scopes == 0`（确保 `OwnerScope::dispose()` 在有过历史指针移动的场景下同样精确判定监听器与 `@delta` 作用域零残留；`PointerRouter::dispose()` 额外清空全部指针与捕获表使四项计数全部归零）。
- **理由**：`PointerEventKind` 保持纯无载荷枚举后可直接作为监听器注册键与事件分类键；所有 `Eq` 结构构造边界杜绝 `NaN` 与 `-0.0`；`PointerEvent` 同时携带 `local_pos`（当前冒泡层局部坐标）与 `target_local_pos`（目标局部坐标），满足冒泡容器与目标控件的双重坐标需求。
- **证据位置**：`docs/l2-architecture-and-seam-contract.md` 第 2 节、`prompt/locus.md` Q-05 正文。
- **被否替代方案**：把 `Wheel(Double, Double)` 载荷塞进 `PointerEventKind`（会导致按事件类别注册监听器时不得不新增第二套 `PointerEventType` 枚举并造成概念重复）；让 `RouterDiagnostics::is_clean()` 要求 `active_pointers == 0`（会导致仅销毁 `OwnerScope` 而未销毁整个路由器时 `is_clean()` 误报失败）。
- **若错的返工后果**：事件模型存在 `NaN` 会破坏 `Eq` 契约；`is_clean()` 误判会破坏 `Q-05` 与 `Q-07` 的双重诊断归零契约。

### D-04：`PointerRouter` 指针捕获、LCA Hover 差分、静止 `sync_hover` 与卸载自愈语义
- **结论**：
  - `PointerRouter::new(rt : @delta_core.Runtime)` 仅持有 `@delta_core.Runtime` 引用，**不持有 `SceneGraph` 强引用**，彻底杜绝 `SceneGraph <-> PointerRouter` Perceus 循环引用；所有场景交互方法按调用接收 `scene : @scene.SceneGraph`。
  - **多指针并发状态（`Map[Int32, PointerState]`）**：每个 `pointer_id` 独立保存 `last_world_pos : @math.Vec2`、`has_position : Bool`、`hover_path : Array[@math.SceneNodeId]`（根到目标序）、`captured_node : @math.SceneNodeId?`、`captured_last_local_pos : @math.Vec2`、`last_modifiers : KeyModifiers`。
  - **指针捕获控制接口**：`set_pointer_capture(self, pointer_id : Int32, node_id : @math.SceneNodeId) -> Bool`（无效句柄返回 `false`）、`release_pointer_capture(self, pointer_id : Int32) -> Bool`、`captured_node(self, pointer_id : Int32) -> @math.SceneNodeId?`。
  - **LCA Hover 差分原语 `reconcile_hover(scene, state, world_pos, modifiers, hit_opt, out_events)`**：
    - 给定 `old_path = state.hover_path` 与 `new_path = hit_opt.map(h => h.node_path()).unwrap_or([])`：求最长公共前缀长度 `lca`（因 `new_path` 全部来自存活 `hit_test`，公共前缀天然仅含存活节点）。
    - **Leave 阶段**（严格自底向上、不冒泡）：`i` 从 `old_path.length() - 1` 递减至 `lca`，逐个向 `old_path[i]` 派发 `Leave`（`local_pos = scene.world_to_local_point(n, world_pos).unwrap_or(Vec2::zero())`）；**派发完该节点的 `Leave` 之后**，若 `!scene.contains(n)` 则立即清理该死节点桶内监听器（确保死节点上未随作用域销毁的 `Leave` 监听器先有序触发再清空桶）。
    - 更新 `state.hover_path = new_path`。
    - **Enter 阶段**（严格自顶向下、不冒泡）：`j` 从 `lca` 递增至 `new_path.length() - 1`，逐个向 `new_path[j]` 派发 `Enter`（`local_pos` 取自对应 `HitTestEntry`）。
  - **完整状态转移矩阵（7 种 `PointerEventKind` × `{存活捕获, 死捕获自愈, 无捕获}`）**：
    - **`Enter` / `Leave` 直接作为 `PointerInput` 传入**：统一拒绝/无操作（返回空 `DispatchResult`），`Enter`/`Leave` 仅由路由器经 LCA 派生。
    - **场景 A：无捕获（`captured_node == None`）**：
      - `Move` / `Down` / `Up` / `Wheel`：统一更新 `last_world_pos = input.world_pos`、`has_position = true`、`last_modifiers = input.modifiers`；运行 `hit = hit_test(scene, input.world_pos, options)` 并执行 `reconcile_hover`（支持无前置 `Move` 的触控首触 `Down`、直接 `Up` 或滚轮 `Wheel` 精确更新位置与 Hover）；若 `Some(h) = hit`，沿 `[h.target()] + scene.ancestors(h.target())` 自底向上冒泡派发该事件（`is_captured = false`；`Down` 回调内可重入调用 `set_pointer_capture`）。
      - `Cancel`：更新 `last_modifiers`；若 `hover_path` 非空则向 `hover_path[last]` 派发一次非冒泡 `Cancel`（不提前清桶），随后执行 `reconcile_hover(..., hit_opt=None)` 将 `hover_path` 清空至 `[]`（自底向上派发 `Leave` 并清理死节点桶，不触发 `hit_test` 或 `Enter`）。
    - **场景 B：存活捕获（`captured_node == Some(cap_id)` 且 `scene.contains(cap_id) == true`）**：
      - `Move` / `Down` / `Wheel`：更新 `last_world_pos`、`has_position = true`、`last_modifiers`；实时计算 `target_local = scene.world_to_local_point(cap_id, world_pos).unwrap_or(Vec2::zero())` 并存入 `captured_last_local_pos`；捕获期间保持 Hover 锁定（不向光标下其他节点切换 Hover）；即使坐标移出节点几何边界或祖先裁剪区，仍沿 `[cap_id] + scene.ancestors(cap_id)` 冒泡派发（`is_captured = true`）。
      - `Up`：更新 `last_world_pos`、`has_position = true`、`last_modifiers`；实时计算 `target_local` 并沿 `[cap_id] + scene.ancestors(cap_id)` 冒泡派发 `Up`（`is_captured = true`）；若捕获仍指向 `cap_id` 则自动释放 `captured_node = None`；随后立即运行 `hit = hit_test(scene, world_pos, options)` 与 `reconcile_hover` 使 Hover 与松手位置一致。
      - `Cancel`：清空 `captured_node = None`；向 `cap_id` 派发一次非冒泡 `Cancel`（`is_captured = true`）；随后执行 `reconcile_hover(..., hit_opt=None)` 自底向上发出 `Leave` 清空 `hover_path`（不调用 `hit_test`，不向任何节点派发 `Enter`）。
    - **场景 C：死捕获自愈（`captured_node == Some(cap_id)` 且 `!scene.contains(cap_id)`）**：
      - **`Cancel` 输入**：清空 `captured_node = None`；向 `cap_id` 派发**唯一一次**非冒泡 `Cancel`（使用 `last_world_pos` 与 `captured_last_local_pos`，`is_captured = true`，此时**不提前清理 `cap_id` 桶**）；随后执行 `reconcile_hover(..., hit_opt=None)` 按自底向上对 `old_path`（含处于 `old_path` 中的 `cap_id`）派发 `Leave` 并在派发后清理死节点桶（绝不调用 `hit_test`，绝不向无关新节点误发 `Enter` 或重复 `Cancel`）；最后若 `cap_id` 不在 `old_path` 中则补清 `cap_id` 死节点桶。
      - **`Move` / `Down` / `Wheel` 输入**：更新 `last_world_pos`、`has_position = true`、`last_modifiers`；清空 `captured_node = None`；向 `cap_id` 派发非冒泡 `Cancel`（不提前清 `cap_id` 桶）；运行 `hit = hit_test(scene, world_pos, options)` 与 `reconcile_hover`（使 `old_path` 中的 `cap_id` 先有序触发 `Leave` 再随死桶清理，再对新路径自顶向下派发 `Enter`）；若 `cap_id` 不在 `old_path` 中则补清 `cap_id` 死节点桶；最后若 `Some(h) = hit`，按无捕获语义将当次 `Move`/`Down`/`Wheel` 冒泡派发至 `h.target()`（`is_captured = false`）。
      - **`Up` 输入**：同上先执行死捕获自愈（清捕获 → 非冒泡 `Cancel` → `hit_test` + `reconcile_hover` → 补清 `cap_id` 死桶），因该拖拽已因节点卸载被取消，本次 `Up` **不再**向底下新露出的无关节点误派发 `Up`。
  - **静止指针重判定 `sync_hover(self, scene : @scene.SceneGraph, options? : HitTestOptions) -> DispatchResult`**：
    - 按 `pointer_id` 升序遍历所有活跃指针（保证三后端完全确定性）：
      - 存活捕获：保持 Hover 锁定，无操作；
      - 死捕获：清空 `captured_node = None`，向 `cap_id` 派发非冒泡 `Cancel`（使用 `last_world_pos` 与 `captured_last_local_pos`，不提前清桶），若 `has_position == true` 则以 `last_world_pos` 运行 `hit_test` + `reconcile_hover`，否则以 `hit_opt = None` 清空 `hover_path`，最后补清不在 `old_path` 中的 `cap_id` 死节点桶；
      - 无捕获且 `has_position == true`：以 `last_world_pos` 运行 `hit_test` + `reconcile_hover`，精准响应场景动画位移、滚动、显隐切换、`z_index` 变更与节点卸载。
    - 另提供 `sync_hover_for_pointer(scene, pointer_id, options?)`、`pointer_leave_viewport(scene, pointer_id)`（光标离窗经 `reconcile_hover(..., hit_opt=None)` 自底向上发出 `Leave`）、`hover_path(pointer_id)`、`hover_target(pointer_id)`。
- **理由**：完整闭环全部 7 × 3 状态转移，统一「死节点先有序派发 `Cancel` / `Leave`、再立即清空死桶」的单一顺序，根除死捕获遇 `Cancel` 时误发 `Enter`/重复 `Cancel` 以及无前置 `Move` 触控事件漏同步 Hover 的状态模型缺口。
- **证据位置**：`prompt/locus.md` Q-05 正文、`src/scene/downstream_test.mbt`（L63–L87）、`docs/locus-hit-test-and-input/locus-hit-test-and-input-review.md`（`L-02`）。
- **被否替代方案**：自愈时在 `reconcile_hover` 前清空 `cap_id` 桶（抹除 `cap_id` 存活 `Leave` 回调）；死捕获遇 `Cancel` 先重算 Hover 再走 `Cancel`（向无关节点误发 `Enter` 与重复 `Cancel`）；非捕获 `Down`/`Up`/`Wheel` 跳过位置与 Hover 更新（触控与滚轮场景下 `sync_hover` 丢失指针位置）。
- **若错的返工后果**：Hover 状态撕裂、`Cancel`/`Leave` 漏发或重复触发、捕获节点卸载悬垂将直接违反核心目标 2。

### D-05：无环监听器表、`@delta.OwnerScope` 幂等清理与重入安全冒泡路由
- **结论**：
  - **存储结构**：平铺表 `listeners : Map[Int32, ListenerEntry]`（键为单调递增 `listener_id : Int32`）+ 节点索引 `node_listeners : Map[@math.SceneNodeId, Array[Int32]]`（保持同节点监听器注册顺序，空桶即时删除防止长期内存驻留）。`ListenerEntry` 仅存储值类型 `node : @math.SceneNodeId`、`kind : PointerEventKind`、`callback : (PointerEventContext) -> Unit` 与 `scope_id : @delta_core.ScopeId?`（不持有 `OwnerScope` 强对象，零循环引用）。
  - **作用域挂靠与幂等释放**（与 `SceneGraph::create_node` / `bind_value` 保持完全一致的双路径约定）：
    - `on(self, node : @math.SceneNodeId, kind : PointerEventKind, handler : (PointerEventContext) -> Unit, scope? : @delta_core.OwnerScope) -> ListenerHandle`：
      - 无效 `node` 返回 `ListenerHandle::none()`；
      - 显式 `scope = Some(s)` 且 `!s.is_alive()` 时直接拒绝并返回 `ListenerHandle::none()`（零计数污染）；
      - 有效显式 `scope` 通过 `self.rt.with_scope(s, () => self.rt.create_scope())` 创建轻量级子作用域；缺省 `scope` 时检测 `self.rt.current_scope()`，存在则 `self.rt.create_scope()`，否则无作用域挂载；
      - 子作用域挂靠 `on_cleanup(() => ignore(self.remove_listener_internal(id, true)))`，`active_listener_scopes += 1`。
    - **幂等双路径销毁**：
      - 手动 `off(handle)` / `remove_node_listeners(node)` / `prune_dead_nodes(scene)` / `dispose()`：先从 `listeners` 与 `node_listeners` 移除条目、递减 `active_listener_scopes` 并置空 `scope_id`，再调用 `self.rt.dispose_scope(sid)`；回调重入时条目已不存在，直接 `O(1)` 幂等返回；
      - 外层 `OwnerScope::dispose()`：`Runtime` 自动触发 `on_cleanup`，`remove_listener_internal(id, true)` 移除条目并递减 `active_listener_scopes`（不重复调用 `dispose_scope`）。
  - **冒泡与重入安全**：
    - `Down` / `Up` / `Move` / `Wheel` 派发前一次性快照冒泡链 `[target] + scene.ancestors(target)`；逐层以 `scene.world_to_local_point(cur, world_pos).unwrap_or(Vec2::zero())` 构造该层 `PointerEvent` 与 `PointerEventContext`。
    - 在每层调用监听器前，快照该节点匹配 `kind` 的 `listener_id` 列表；逐个回调前再次查表确认 `listeners.contains(lid)`（防止前序回调注销后续监听器仍被误调），支持回调内安全重入调用 `on`/`off`/`set_pointer_capture`/`release_pointer_capture`；尊重 `stop_immediate_propagation()`（立即终止本节点剩余监听器与冒泡）与 `stop_propagation()`（执行完本节点当前监听器后截断向上冒泡）。
- **理由**：与 `src/scene/` 经过三后端与对抗探针验证的作用域管理范式同源，彻底根除 Perceus 强引用环、作用域残留及派发期重入修改集合崩溃。
- **证据位置**：`src/scene/scene_graph.mbt`（L139–L176、L206–L254）、`src/scene/reactive.mbt`（L170–L187）、`.deps/delta/src/core/pkg.generated.mbti`。
- **被否替代方案**：在 `PointerRouter` 中直接持有 `OwnerScope` 强对象或将清理闭包直接挂在外层父作用域而不建子作用域（提前手动 `off` 时外层长寿命作用域会无限堆积陈旧闭包，造成内存与诊断计数泄漏）；冒泡时直接原地遍历可变 `Array`（回调内增删监听器会造成跳项或越界）。
- **若错的返工后果**：监听器残留或 `@delta` 作用域泄漏会直接导致 `router.diagnostics().is_clean() && rt.diagnostics().is_clean()` 门禁失败。

### D-06：里程碑收口与 `origin/main` PR+CI 合入策略
- **结论**：按 `M-01`（`hit_test` 竖切）→ `M-02`（`PointerRouter` + 下游消费集成测试）→ `M-03`（合并 `origin/main` + PR + GitHub Actions 双平台 CI + `gh pr merge --merge` + `origin/main` 干净克隆终验）三里程碑推进。每个工作步结束前运行 `bash scripts/update-mbti.sh && bash scripts/ci.sh` 并将检查点推送至 `origin locus-hit-test-and-input`；`M-03` 不使用 rebase 且 `gh pr merge --merge` 不传 `--delete-branch`。
- **理由**：严格履行队列 worktree 隔离与 `origin/main` 干净克隆核验要求，确保与并行任务 `Q-06` 无冲突合入 `main`。
- **证据位置**：`prompt/locus.md` 第 6 条约定、`docs/locus-spatial-damage/locus-spatial-damage.md` `M-03` 实测先例。
- **被否替代方案**：在 `locus-hit-test-and-input` 分支上直接 `rebase` 或传 `--delete-branch`（worktree 环境下会与远端检查点冲突或因无法切回 `main` 报错）。
- **若错的返工后果**：破坏 worktree 分支状态或阻塞队列自动收尾。

## 4. 风险清单

| 编号 | 不确定的量 | 依赖它的决定 | 消除方式与分支 | 状态 |
|---|---|---|---|---|
| `R-01` | `src/math/`、`src/primitive/`、`src/scene/` 与 `@delta/core` 现有公开接口是否完整覆盖 `src/input/` 全部只读几何、裁剪、绘制序、空间查询与作用域生命周期需求而无需修改任何上游包 | `D-01`、`D-02`、`D-04`、`D-05` | 立项期义务：逐符号审计 `src/{math,primitive,spatial,scene}/pkg.generated.mbti`、`.deps/delta/src/core/pkg.generated.mbti` 与 `src/scene/downstream_test.mbt`。已确认全部所需符号与语义完备，零上游改动（证据：`evidence/d0/baseline-env.txt` 与源码审阅）。 | 已退休 |
| `R-02` | 当前 worktree 与临时干净克隆上的 `bash scripts/ci.sh` 及 GitHub PR CI 认证是否就绪 | 验收契约 1–3 | 立项期义务：核查 `.github/workflows/ci.yml`、`gh auth status` 与 `.deps/delta` 状态，并在临时干净克隆运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`。已三后端 `102/102` 零警告全绿（冷运行 `3226 ms`；证据：`evidence/d0/baseline-env.txt`、`evidence/d0/clean-clone-ci.txt`）。 | 已退休 |
| `R-03` | `hit_test` 在深层嵌套旋转/缩放/滚动 + 四角独立 `RoundedRect` / 任意 `VectorPath` 裁剪 + 描边外扩 + 奇异变换 + 1,000+ 节点空间索引剪枝路径上是否存在边界漏判、浮点误差或脏帧失真 | `D-02` | 排入 `M-01`：已通过 `src/input/hit_test_test.mbt` 全量 12 组几何边界、1,200 节点平坦画布空间索引剪枝（`visited == 2`）与脏帧回退断言，以及 Cycle 2 独立验收者干净克隆 `bash scripts/ci.sh`（三后端 `114/114` 零警告）与额外 13 组对抗探针（旋转 45° 裁剪、镜像反射、根节点裁剪与滚动、部分 `z_index` 平局重排、响应式滚动脏帧回退、空裁剪盒、负 `z_index` 子节点、封闭路径填充+外描边）全量复验退休（证据：`evidence/cycle-2/acceptance-clean-clone.txt`）。 | 已退休 |
| `R-04` | `PointerRouter` 在多指针并发捕获、跨界/裁剪区外拖拽、拖拽中途 `remove_node` / `OwnerScope::dispose()`、静止指针 `sync_hover`、冒泡 `stop_propagation()` 与回调重入增删监听器等交错场景下是否存在 Hover 状态撕裂、悬垂引用或 `@delta` 作用域泄漏 | `D-03`、`D-04`、`D-05` | 排入 `M-02`：Cycle 3 独立对抗探针暴露多指针死节点监听器桶过早清理缺陷 `DEF-01`；Cycle 4 已通过单一权威引用保活门控 `is_node_referenced_by_any_pointer` + `cleanup_dead_node_if_unreferenced` 结构性闭合全部 5 处自动清理路径，补齐 5 类多指针交错回归测试，经独立验收者在提交 `b2de3a6` 干净克隆实跑 `bash scripts/ci.sh`（三后端 `128/128` 零警告、`3202 ms`）及新增 7 组深度对抗探针（`A-PROBE-1`–`A-PROBE-7`，含 3 指针交错、共享死子树部分清理、无位置捕获离窗、回调重入跨指针同步/派发与 `NaN`/`-0.0` `Eq` 校验，三后端 `33/33` 全绿）及双重 `diagnostics().is_clean()` 复验退休（证据：`evidence/cycle-4/acceptance-clean-clone.txt`）。 | 已退休 |
| `R-05` | `src/input/` 与并行推进的 `Q-06`（`src/display_list/`）合并至最新 `origin/main` 及 GitHub Actions 双平台（`ubuntu-latest` / `macos-latest`）PR CI 时是否存在合并冲突、平台差异或门禁失败 | `D-01`、`D-06` | 排入 `M-03`：已通过零冲突非 rebase 合并最新 `origin/main`（含 `Q-06` `src/display_list/`，提交 `8be6414`）、PR #4（`https://github.com/fluxionlab/locus/pull/4`）GitHub Actions 双平台（`ubuntu-latest` `32s` / `macos-latest` `46s`）全绿、`gh pr merge 4 --merge` 合入 `main`（`e3b1cc2`），以及 Cycle 5 独立验收者直接从远程 `origin/main` 建立临时干净克隆实跑 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（耗时 `3267 ms`，`native`/`js`/`wasm-gc` 三后端全部 `150/150 passed, 0 failed`、其中 `src/input` `26/26`、零警告、`.mbti` 零漂移、`0` 处 `extern`、`.deps/delta` 零改动）核验退休（证据：`evidence/cycle-5/acceptance-origin-main-clean-clone.txt`）。 | 已退休 |

## 5. 验收契约

本任务全部为 **A 类**确定性契约；三份契约共享仓库权威三后端门禁 `bash scripts/ci.sh`（执行前设置 `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH"`，临时干净克隆透传 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）。

### 契约 1（对应核心目标 1：精确几何指针命中测试引擎 `hit_test`）
- **人口权威来源**：`src/input/pkg.generated.mbti` 中全部命中测试公开符号 + `src/input/hit_test_test.mbt` 全量测试集 + `scripts/ci.sh` 扫描的全部 `src/**/moon.pkg` 子包。
- **信任基**：MoonBit 1.0 编译器与 `native`/`js`/`wasm-gc` 三后端运行时、`scripts/ci.sh` 门禁脚本、已验收合入 `main` 的 `src/{math,primitive,spatial,scene}/` 子包。
- **未知即失败**：任一后端编译警告、未跟踪或漂移的 `.mbti`、任一几何或剪枝断言失败均直接判失败。
- **残余容忍**：`0`（与 Task 价值判断一致）。
- **资格化方式**：
  - 正向：黑盒测试覆盖滚动容器 `W_self` / `W_children` 分离、四角独立 `RoundedRect` 切角裁剪与任意 `VectorPath` 裁剪、正负 `z_index` 交错与同 `z_index` 子列表逆序、`Auto`/`None`/`BoxNone`/`BoxOnly`、`Box` 圆角切角与 `Center`/`Outside` 描边外扩、`Path` `NonZero`/`EvenOdd` 中空圆环穿透与描边轮廓、`TextRun` 与 `Image` 命中、完整根到目标 `Array[HitTestEntry]` 局部坐标，以及 1,000+ 节点干净帧空间索引剪枝与全树遍历 100% 等价且访问节点数远小于 `N`。
  - 负向：通过 `hit_test_xy` / `hit_test_xy_with_stats` / `hit_test_xy_all` 传入原始 `NaN`/`±Infinity` 坐标（即使原点 `(0,0)` 存在可见图元）直接返回 `None` / `(None, 0)` / `[]`、`visible == false` 子树跳过、奇异矩阵（`scale(0, 0)` 等）安全跳过且零 `NaN`、滚出裁剪区或落于圆角切角外的子节点零误命中、外投影不扩大 `Box` 命中区、脏帧启用空间索引选项自动回退不返回陈旧命中。
- **立项期真实切片运行**：
  - 切片：在基线 `7228916` 的临时干净克隆与当前 worktree 上运行 `bash scripts/ci.sh`（证据：`docs/locus-hit-test-and-input/evidence/d0/clean-clone-ci.txt`、`docs/locus-hit-test-and-input/evidence/d0/warm-ci.txt`）。
  - 计数：通过 `102/102`（`native`/`js`/`wasm-gc` 各 `102`），失败 `0`，未知 `0`（`src/input/` 尚未创建，成员将于 `M-01` 纳入同一门禁人口）。
  - 单位成本：干净克隆冷运行 `3226 ms`，worktree 首次运行 `4407 ms`（实际处理 `102` 测试 × 3 后端 = `306` 次测试执行）。

### 契约 2（对应核心目标 2：有状态多指针事件路由器 `PointerRouter`）
- **人口权威来源**：`src/input/pkg.generated.mbti` 中全部事件与路由器公开符号 + `src/input/router_test.mbt` 全量测试集 + `scripts/ci.sh` 三后端门禁。
- **信任基**：同契约 1，加只读上游 `fluxionlab/delta`（`OwnerScope` 与 `Runtime::diagnostics()`）。
- **未知即失败**：同契约 1。
- **残余容忍**：`0`（与 Task 价值判断一致）。
- **资格化方式**：
  - 正向：黑盒测试覆盖多指针并发独立跟踪、`MouseButton`/`KeyModifiers`/`click_count`/`Wheel(delta_x, delta_y)`、7 类 `PointerEventKind`、Pointer Capture 跨几何与裁剪区边界拖拽实时 `world_to_local_point`、`Up`/`Cancel` 自动释放捕获与释放后 Hover 重算、拖拽中途 `remove_node` / `OwnerScope::dispose()` 自动 `Cancel`+清理+重算 Hover、指针移动与静止指针下场景滚动/位移/显隐/卸载后 `sync_hover` 精确 LCA `Leave`（自底向上、不冒泡）/`Enter`（自顶向下、不冒泡）序列、`Down`/`Up`/`Move`/`Wheel` 自底向上冒泡与 `stop_propagation()` 截断、重入增删监听器安全，以及显式/环境 `OwnerScope::dispose()`、手动 `off` 与 `prune_dead_nodes` / `dispose` 后 `router.diagnostics().is_clean() && rt.diagnostics().is_clean()`。
  - 负向：无效节点句柄与已销毁 `!scope.is_alive()` 作用域被安全拒绝且零计数污染、直接传入 `Enter`/`Leave` 为输入事件无副作用、非有限滚轮增量与负 `click_count` 规范化、捕获节点变为奇异矩阵不产出 `NaN`、重复解绑与重复释放捕获幂等安全。
- **立项期真实切片运行**：共享契约 1 实测切片（`102/102` 通过，`0` 失败，`0` 未知；冷运行 `3226 ms`；证据：`docs/locus-hit-test-and-input/evidence/d0/clean-clone-ci.txt`）。

### 契约 3（对应核心目标 3：并行隔离边界、下游消费完备与 `origin/main` 干净合入）
- **人口权威来源**：`git diff <merge-base>..HEAD --name-only` 全部改动文件 + `src/input/moon.pkg` + `src/input/pkg.generated.mbti` + `src/input/downstream_test.mbt` + GitHub PR Checks（`ubuntu-latest` / `macos-latest`）+ `origin/main` 干净克隆全量 `bash scripts/ci.sh`。
- **信任基**：同契约 1，加 GitHub Actions `.github/workflows/ci.yml` 与 Git 历史完整性。
- **未知即失败**：改动越界、源码含 `extern`、`.deps/delta` 脏状态、`.mbti` 漂移、PR Check 未绿或 `origin/main` 干净克隆门禁失败均判失败。
- **残余容忍**：`0`（与 Task 价值判断一致）。
- **资格化方式**：
  - 边界检查：分支自身提交仅修改 `src/input/` 与 `docs/locus-hit-test-and-input/`（合并最新 `origin/main` 引入的主干提交除外）；`src/input/moon.pkg` 仅依赖允许上游集合中实际使用的包；源码零 `extern`。
  - 下游消费：`src/input/downstream_test.mbt` 端到端演练桌面/画布完整交互流程（`SceneGraph` 响应式绑定变更 + `flush_frame` + `hit_test` + `PointerRouter` 拖拽/滚轮/静止悬停/作用域卸载归零），支撑 `Q-07` 根门面零修改消费。
  - 合入验证：PR 合并至 `main` 后，验收者从 `origin/main` 建立干净克隆并运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 三后端零警告全绿。
- **立项期真实切片运行**：共享契约 1 实测切片（`102/102` 通过，`0` 失败，`0` 未知；冷运行 `3226 ms`；证据：`docs/locus-hit-test-and-input/evidence/d0/clean-clone-ci.txt`）。

## 6. 圈计划

### `M-01`（竖切）：`src/input/` 子包初始化与 `hit_test` 精确几何指针命中测试引擎（状态：`已完成`）
- **可观察的结果**：建成独立子包 `src/input/`，交付 `src/input/hit_testing.mbt`（原规划 `src/input/hit_test.mbt`，`c1` 复评因 MoonBit `*_test.mbt` 测试后缀硬约束更名；公开符号不变：`HitTestEntry`、`HitTestResult`、`HitTestOptions`、`hit_test`、`hit_test_xy`、`hit_test_with_stats`、`hit_test_xy_with_stats`、`hit_test_all`、`hit_test_xy_all`）、全量黑盒单测 `src/input/hit_test_test.mbt` 与自动生成的 `src/input/pkg.generated.mbti`，`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端零警告全绿，并推送检查点至 `origin locus-hit-test-and-input`。
- **覆盖的 Task 要求**：`REQ-01`、`REQ-02`、`REQ-03`。
- **前置里程碑**：无。
- **验收命令**：
  - `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（于最后提交的干净克隆上执行）
  - 静态核查 `src/input/moon.pkg` 依赖合规、源码 `0` 处 `extern`、`git diff 7228916..HEAD --name-only` 仅含 `src/input/` 与 `docs/locus-hit-test-and-input/`、`.deps/delta` 零改动。
- **退休的风险**：`R-03`。
- **进度量**：`requirements_verified(up)`（`0 -> 3`）。
- **估算圈数及依据**：`1` 圈（引用 `Q-04` 终止总结实测单位成本：完整功能步工作者 `~6.5 min / 步`、验收者 `~3.3 min / 圈`，含干净克隆 `3.2 s` 冷运行 `ci.sh`）。
- **量反映不了的完成条件**：圆角滚动容器内滚出裁剪区与圆角切角外子节点零误命中；正负 `z_index` 交错逆绘制序命中；`BoxNone` 遮罩与 `VectorPath` 中空圆环穿透；`Outside` 描边外扩命中；奇异矩阵零 `NaN` 跳过；1,000+ 节点干净帧空间索引剪枝与全树结果 100% 等价且访问数远小于 `N`；脏帧自动回退精确；分支已推送至 `origin locus-hit-test-and-input`。
- **初始步划分**：
  - `M-01 / Step 1`：新建 `src/input/moon.pkg`、`src/input/hit_testing.mbt`、`src/input/hit_test_test.mbt`，执行 `bash scripts/update-mbti.sh` 与 `bash scripts/ci.sh`，自查并推送检查点至 `origin locus-hit-test-and-input`，标 `M-01` 为 `待审`。

### `M-02`：`PointerRouter` 有状态多指针事件路由、捕获、LCA Hover 与无环监听器表（状态：`已完成`）
- **可观察的结果**：在 `src/input/` 交付 `src/input/events.mbt`、`src/input/router.mbt`、全量黑盒测试 `src/input/router_test.mbt` 与下游端到端消费测试 `src/input/downstream_test.mbt`，更新 `src/input/moon.pkg`（加入 `fluxionlab/delta/core`）与零漂移 `src/input/pkg.generated.mbti`，`bash scripts/ci.sh` 三后端零警告全绿并推送检查点至 `origin locus-hit-test-and-input`。
- **覆盖的 Task 要求**：`REQ-04`、`REQ-05`、`REQ-06`、`REQ-07`、`REQ-08`（下游消费与 `.mbti` 部分）。
- **前置里程碑**：`M-01`。
- **验收命令**：
  - `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（于最后提交的干净克隆上执行）
  - 静态核查边界纯净、源码 `0` 处 `extern`、零对象循环引用与双重 `diagnostics().is_clean()` 断言全通过。
- **退休的风险**：`R-04`。
- **进度量**：`requirements_verified(up)`（`3 -> 7`）。
- **估算圈数及依据**：`1` 圈（引用 `Q-04` 实测单位成本：完整功能步工作者 `~6.5–8 min / 步`、验收者 `~3.3 min / 圈`）。
- **量反映不了的完成条件**：多指针并发互不干扰；Pointer Capture 跨界拖拽与拖拽中途 `remove_node`/`OwnerScope::dispose()` 自动 `Cancel`+清理+重算 Hover；指针移动及静止指针下场景滚动/位移/显隐/卸载后 `sync_hover` 精确 LCA `Leave`（自底向上、不冒泡）/`Enter`（自顶向下、不冒泡）序列；`stop_propagation()` 冒泡截断与重入修改监听器安全；`OwnerScope::dispose()` 后 `router.diagnostics().is_clean() && rt.diagnostics().is_clean()`；分支已推送至 `origin locus-hit-test-and-input`。
- **初始步划分**：
  - `M-02 / Step 1`：更新 `src/input/moon.pkg`，实现 `src/input/events.mbt`、`src/input/router.mbt`、`src/input/router_test.mbt`、`src/input/downstream_test.mbt`，执行 `bash scripts/update-mbti.sh` 与 `bash scripts/ci.sh`，自查并推送检查点至 `origin locus-hit-test-and-input`，标 `M-02` 为 `待审`。

### `M-03`：合并 `origin/main`、PR + GitHub CI 全绿合入 `main` 与干净克隆终验（状态：`已完成`）
- **可观察的结果**：将最新 `origin/main` 合并进 `locus-hit-test-and-input`（`git merge origin/main`，不用 rebase，按仓库规则解决冲突），本地 `bash scripts/ci.sh` 三后端全绿，推送 `origin locus-hit-test-and-input` 后执行 `gh pr create --fill`、`gh pr checks --watch` 双平台全绿、`gh pr merge --merge`（不传 `--delete-branch`）合入 `main`，最终由独立验收者在 `origin/main` 的干净克隆上运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 核验全部核心目标与约束通过。
- **覆盖的 Task 要求**：`REQ-08`（合入 `main` 与 `origin/main` 干净克隆终验）。
- **前置里程碑**：`M-02`。
- **验收命令**：
  - `git fetch origin && git merge-base --is-ancestor <pr_head> origin/main`
  - 于 `origin/main` 临时干净克隆执行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 三后端零警告全绿
  - 核查 PR 状态为 `MERGED`、GitHub Actions 双平台 CI Checks 全绿、`.deps/delta` 零改动。
- **退休的风险**：`R-05`。
- **进度量**：`requirements_verified(up)`（`7 -> 8`）。
- **估算圈数及依据**：`1` 圈（合并/PR/等待双平台 GitHub Actions CI 约 `3–5 min`，验收者在 `origin/main` 干净克隆终验约 `2.5–3.5 min`）。
- **量反映不了的完成条件**：PR 在 GitHub 上状态为 `MERGED`；`origin/main` 干净克隆上 `bash scripts/ci.sh` 三后端 100% 通过且零警告；本地 worktree 保持在 `locus-hit-test-and-input` 分支且工作树干净。
- **初始步划分**：
  - `M-03 / Step 1`：执行 `git fetch origin && git merge origin/main`、`bash scripts/ci.sh`、`git push -u origin locus-hit-test-and-input`、`gh pr create --fill`、`gh pr checks --watch`、`gh pr merge --merge`，采集 PR 与 CI 证据至 `evidence/cycle-4/`（原 `evidence/cycle-3/`，随 `c1` 运行期复评总圈数修正顺延），标 `M-03` 为 `待审`。

## 7. 估算与硬预算

- **预计总圈数 `C = 4`（原 `C = 3`，`c1` 运行期复评修正）**：
  - 实测单位成本参考（来自本仓上一个任务 `docs/locus-scene-graph/retro.md` 终止总结与本任务 `d0` 基线实测）：
    - 干净克隆冷运行 `bash scripts/ci.sh`：`3.2 s`（worktree 首次运行 `4.4 s`）。
    - 工作者实测单位成本：`~5.2 min / 步次`（完整功能步 `~6.5 min / 步`，定向续修步 `~2.5 min / 步`）。
    - 验收者实测单位成本：`~3.3 min / 圈`（含干净克隆全量门禁与多组对抗探针验证）。
    - 历史运行期复评频率：`0.0`（`0/3`）；本任务实测 `c1` 发生 `1` 次冻结项文件名复评（耗时 `~2 min`）。
  - 假设与核对点：`c1` 运行期复评修订 `D-01`/`M-01` 生产文件名占 `1` 圈；假设剩余 `M-01`（`hit_test` 竖切，Cycle 2）、`M-02`（`PointerRouter` + 下游消费测试，Cycle 3）、`M-03`（合入 `main` + PR CI，Cycle 4）各需 `1` 圈，总计 `4` 圈（保留原估算 `C = 3`；预计总活动墙钟约 `32–42 min`）；若某一功能里程碑在对抗验收中暴露局部边界缺陷需同一步续用补修，将多占 `1` 圈；每圈结束由验收者按实测耗时与命中率核对。
- **用户硬预算**：
  - 付费验证上限：`0 美元`（来源：Task「价值判断」；当前已用量：`0 美元`）。
  - 圈数与时间硬上限：无硬性限制（超过 `C` 不触发停止）。
