```text
status: 实现中
design-round: 1/3
cycle: 2/2
current-milestone: M-02
milestones: 1/2
risks: 3/4
progress: requirements_verified(up): 0, 5, 6
reentries: 0
next-step: M-02 / Step 1：实现 src/primitive/visual.mbt 与黑盒测试 visual_test.mbt、downstream_test.mbt，更新 pkg.generated.mbti，合并 origin/main 并通过 bash scripts/ci.sh，推送并经 PR + CI 合入 main，标 M-02 为待审
```

# locus-visual-primitives 设计文档

## 1. 背景与基线

- **任务定位**：队列 `/Users/draco/Work/fluxionlab/locus/main/prompt/locus.md` 中的 **Q-02（`locus-visual-primitives`）**，在隔离 worktree `/Users/draco/Work/fluxionlab/locus/locus-visual-primitives`（分支 `locus-visual-primitives`）中与 Q-03（`src/spatial/`）并行开发，交付独立子包 `src/primitive/`（`fluxionlab/locus/primitive`），仅依赖 `fluxionlab/locus/math` 与 MoonBit 标准库。
- **基线 Git 与工作树状态**：
  - 起始分支 `locus-visual-primitives` 提交：`64fb8016dd29805a6f498f6b0311e0b2dc5ebb68`（`queue: mark Q-02 (locus-visual-primitives) as 修复中`，包含已合并的 Q-01 `src/math/`）。
  - 远端 `origin/main` 当前位于：`9cada3fc9baf846fc004717b7ef29ae96b9f7e76`（Q-03 派发记录提交，不触及 `src/`）。
  - 立项前工作树完全干净（`git status` 无改动）。
- **运行环境与工具链**：
  - `moon 0.1.20261207 (454d7df 2026-12-07)`（MoonBit 1.0）、`node v26.13.0`、`gh`（已登录 GitHub）。
  - 只读上游 `.deps/delta` 链接就绪；干净克隆位于临时目录时需传入 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta`。
- **上游 `src/math/` 可用契约**：已核实 `src/math/pkg.generated.mbti` 与 `src/math/rect.mbt`：提供 `Vec2`、`Size`、`Edges`（含 `new`/`all`/`zero`/`max`/`add`）、`Color`（含 `is_transparent`/`is_opaque`/`multiply_opacity`）、`Rect`（空安全：`width <= 0.0 || height <= 0.0` 或非有限均归一化为 `Rect::empty()`，含 `from_ltrb`/`from_origin_size`/`union`/`outset`/`inset`/`inflate`/`translate`/`contains_point`）、`CornerRadii`、`RoundedRect`（含 `effective_radii`/`contains_point`/`outset`/`inset`）与 `Transform2D`。
- **基线测试结果**（证据：`docs/locus-visual-primitives/evidence/d0/baseline-ci.txt`、`docs/locus-visual-primitives/evidence/d0/clean-clone-ci.txt`）：
  - worktree 内 `bash scripts/ci.sh`：通过（耗时 `2779 ms`），`native` / `js` / `wasm-gc` 三后端均 `29/29 passed, 0 failed`，零警告，`.deps/delta` 零改动。
  - 临时目录干净克隆 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`：通过（耗时 `1858 ms`），三后端均 `29/29 passed, 0 failed`。
- **d0 兼容性探针结果**（证据：`docs/locus-visual-primitives/evidence/d0/moonbit-probes.txt`）：
  - 单字段 `Int32` `#valtype` 结构体（`ShapedTextId` 模型）与包含 `Array[...]` 的结构体/枚举 `#derive(Eq, Hash, Debug)` 在 `native` / `js` / `wasm-gc` 三后端全部编译零警告且测试通过。

## 2. 目标与完成定义

| Task 目标/要求 | 对应设计决定 | 确立方式 |
|---|---|---|
| **核心目标 1**（外部句柄与无 `NaN` 材质画刷代数） | `D-01`–`D-04` | 契约 1：`src/primitive/` 黑盒单测（`handle_test.mbt`、`paint_test.mbt`）+ `bash scripts/ci.sh` 三后端全绿 |
| **核心目标 2**（矢量路径细分、紧致包围盒与精确填充/描边命中） | `D-05`–`D-07` | 契约 2：`src/primitive/` 几何黑盒单测（`path_test.mbt`）+ `bash scripts/ci.sh` 三后端全绿 |
| **核心目标 3**（裁剪、节点图元、精确墨水外扩并合入 `main`） | `D-08`–`D-09` | 契约 3：`src/primitive/` 视觉与下游消费单测（`visual_test.mbt`、`downstream_test.mbt`）+ PR/CI 合入 `main` 后在 `origin/main` 干净克隆通过 `bash scripts/ci.sh` |
| `REQ-01`（子包与依赖/隔离边界、`.mbti` 零漂移） | `D-01` | `src/primitive/moon.pkg` 核查 + `git diff 64fb801..HEAD` 边界检查 + `bash scripts/ci.sh` |
| `REQ-02`（`ShapedTextId` / `ImageId` `#valtype` 句柄） | `D-02` | `handle_test.mbt` 正负向单测 + `.mbti` 检查 |
| `REQ-03`（材质/画刷/描边/阴影代数无 `NaN` 与防别名变异） | `D-03`、`D-04` | `paint_test.mbt`（含 `NaN`/`±Inf`/`-0.0`/数组外部修改隔离单测） |
| `REQ-04`（`PathCommand`/`FillRule`/`VectorPath`、De Casteljau 细分、紧致 `bounds()`） | `D-05`、`D-06` | `path_test.mbt`（含二次/三次贝塞尔解析极值、外凸控制点紧致度、`1e7` 大坐标与退化控制点终止性） |
| `REQ-05`（`contains_fill` `NonZero` vs `EvenOdd` 精确命中） | `D-07` | `path_test.mbt`（凹多边形、自交五角星、同/反向带孔圆环、曲线、水平边与顶点精确射线） |
| `REQ-06`（`contains_stroke` 线宽/Cap/Join/Miter 退化 Bevel/对齐） | `D-07` | `path_test.mbt`（`Butt`/`Round`/`Square`、`Miter`/`Round`/`Bevel`、超限与 180° 折返退化、`Center`/`Inside`/`Outside`） |
| `REQ-07`（`ClipShape` 与 `PointerEvents`） | `D-08` | `visual_test.mbt`（4 种裁剪点命中与 `local_aabb`、4 种穿透策略） |
| `REQ-08`（`VisualKind` / `NodeVisual`，`TextRun` 禁存 `ShapedTextId`/`first_baseline`） | `D-08` | `visual_test.mbt` + `downstream_test.mbt` + `.mbti` 静态核查 `TextRunVisual` 无 `ShapedTextId`/`first_baseline` |
| `REQ-09`（`visual_outset`/`local_ink_bounds` 无漏算 + 合入 `main`） | `D-04`、`D-06`、`D-09` | `visual_test.mbt`（多层外阴影+负 `spread`+外描边+斜接尖角+超盒自由路径+1D 描边线段）+ PR 合入后 `origin/main` 干净克隆 `bash scripts/ci.sh` |

**完成定义**：全部 3 份核心目标验收契约通过，全部 4 项风险（`R-01`–`R-04`）状态为 `已退休`，全部 2 个里程碑（`M-01`、`M-02`）经独立验收者判定为 `已完成`（含 `M-02` 在 `origin/main` 干净克隆上的最终核验）。

## 3. 决定登记

### D-01：独立子包结构与严格隔离边界
- **结论**：新建 `src/primitive/`（`fluxionlab/locus/primitive`），`src/primitive/moon.pkg` 仅导入 `"fluxionlab/locus/math" @math`（及按需 `"moonbitlang/core/math" @core_math`、测试依赖 `"moonbitlang/core/double"`）；源码按职责拆分为 `handle.mbt`、`paint.mbt`、`path.mbt`、`visual.mbt` 及对应黑盒测试 `*_test.mbt`；`pkg.generated.mbti` 仅由 `bash scripts/update-mbti.sh` 生成。严禁改动 `src/math/`、`src/moon.pkg`、`src/locus.mbt`、`.deps/delta` 或队列文档。
- **理由**：严格遵循跨仓单向依赖与并行 worktree 零冲突边界（与 Q-03 `src/spatial/` 互不相交）。
- **证据位置**：`docs/agent-project-profile.md`、`src/math/pkg.generated.mbti`、`scripts/ci.sh`。
- **被否替代方案**：将视觉图元并入 `src/math/` 或提前暴露到根包 `src/locus.mbt`（会与 Q-03 产生合并冲突并违反包边界）。
- **返工后果**：若误改 `src/math/` 或根包，将导致边界违规及与并行 worktree 的合入冲突，须回滚并重跑全部门禁。

### D-02：`#valtype` 外部资源句柄规范化契约
- **结论**：`ShapedTextId` 与 `ImageId` 均定义为 `#valtype #derive(Eq, Hash, Debug)` 单私有字段结构体 `{ priv raw : Int32 }`；`none()` 返回 `0`；`from_raw(raw : Int32)` 将所有 `<= 0` 值归一化为 `0`（`none()`）；`to_raw() -> Int32` 返回规范化值；`is_valid() -> Bool` 判定 `raw > 0`；`is_none() -> Bool` 判定 `!is_valid()`。
- **理由**：与 `src/math/SceneNodeId` 风格一致，零堆分配、无损 `Int32` 跨仓传递，且所有无效值共享唯一规范态（`from_raw(-5) == from_raw(0) == none()`），保证 `Eq`/`Hash` 一致性。
- **证据位置**：`docs/locus-visual-primitives/evidence/d0/moonbit-probes.txt`（三后端编译测试通过）。
- **被否替代方案**：使用裸 `Int32` 别名（缺乏类型隔离，易混用 `ShapedTextId` 与 `ImageId`）或允许负值原样保留（导致多个无效句柄彼此不相等）。
- **返工后果**：影响 Q-04 退役队列与 Q-06 二进制编解码签名，须在 `M-01` 冻结。

### D-03：结构级无 `NaN` 与防别名变异的材质/描边/阴影代数
- **结论**：
  - 内部数值清洗遵循与 `src/math` 一致的规范：`sanitize_finite`（非有限或 `-0.0` -> `0.0`）、`sanitize_non_negative`（非有限或 `<= 0.0` -> `0.0`）、`clamp_unit`（非有限或 `<= 0.0` -> `0.0`，`>= 1.0` -> `1.0`）、`sanitize_miter_limit`（非有限 -> `4.0`，`< 1.0` -> `1.0`）。
  - `GradientStop`、`LinearGradient`、`RadialGradient`、`StrokeStyle`、`BoxShadow` 均采用私有字段 + 规范化构造器 + 只读 getter，使外部代码在类型系统层面无法构造含 `NaN`/`Infinity`/`-0.0`/负半径/非法 `miter_limit` 的值；所有接收或返回 `Array[...]` 的接口（渐变色标、阴影列表、路径命令）均执行浅拷贝，防止调用方事后变异输入数组破坏 `Eq`/`Hash` 不变式。
  - `Paint` 为 `#derive(Eq, Hash, Debug)` 枚举：`None`、`Solid(@math.Color)`、`LinearGradient(LinearGradient)`、`RadialGradient(RadialGradient)`，提供便捷构造器与 `is_none()`、`is_visible()`（`None` 不可见；`Solid(c)` 依赖 `!c.is_transparent()`；渐变需 `stops` 非空且至少存在一个非全透明色标，径向渐变另需 `radius > 0.0`）。
  - `BlendMode` 覆盖 `Normal`、`Multiply`、`Screen`、`Overlay`、`Darken`、`Lighten`、`PlusLighter`、`SrcIn`、`DstIn`、`Clear`。
  - `StrokeCap`：`Butt`、`Round`、`Square`；`StrokeJoin`：`Miter`、`Round`、`Bevel`；`StrokeAlignment`：`Center`、`Inside`、`Outside`。
- **理由**：杜绝 `@delta` 响应式等值短路被 `NaN` 或数组就地变异破坏，同时提供干净的枚举模式匹配给 Q-06 渲染指令编码器。
- **证据位置**：`docs/l2-architecture-and-seam-contract.md` 第 2 节、`docs/locus-visual-primitives/evidence/d0/moonbit-probes.txt`。
- **被否替代方案**：公有字段结构体或直接在 `Paint::LinearGradient(...)` 变体中裸存未校验 `Double` 与共享 `Array`（允许构造 `NaN` 与外部篡改）。
- **返工后果**：变更 `Paint`/`StrokeStyle`/`BoxShadow` 公开结构会牵连 Q-05/Q-06 消费签名。

### D-04：`BoxShadow` 模糊核覆盖半径与外扩公式
- **结论**：
  - 定义 `BoxShadow::blur_extent(self) -> Double = 3.0 * self.blur_radius`（常量 `3.0` 倍保守 3σ 高斯核覆盖半径，同时覆盖将 `blur_radius` 解释为 σ 的 CoreGraphics/Canvas 宿主与将 `blur_radius` 解释为 2σ 的 CSS/Skia 宿主，确保全宿主零阴影截断残影）。
  - `BoxShadow::is_visible(self) -> Bool` 判定 `!self.color.is_transparent()`。
  - `BoxShadow::outset_edges(self) -> @math.Edges`：对 `inset == true` 或 `!is_visible()` 返回 `Edges::zero()`；否则令 `e = self.spread_radius + self.blur_extent()`，按 `src/math/Edges::new(top, right, bottom, left)`（CSS 顺时针参数序）返回 `Edges::new(max(0.0, e - oy), max(0.0, e + ox), max(0.0, e + oy), max(0.0, e - ox))`。
  - `BoxShadow::local_bounds(self, box_rect : @math.Rect) -> @math.Rect`：对 `inset == true`、`!is_visible()` 或 `box_rect.is_empty()` 返回 `Rect::empty()`；先按 `spread_radius` 扩缩 `spread_rect = box_rect.inflate(self.spread_radius, self.spread_radius)`，若 `spread_rect.is_empty()`（负 `spread` 将阴影完全收缩归零）返回 `Rect::empty()`，否则返回 `spread_rect.translate(self.offset).inflate(b, b)`（其中 `b = self.blur_extent()`）。
- **理由**：`local_bounds` 严格被 `box_rect.outset(outset_edges)` 包裹，既满足 `visual_outset` 无漏算上界，又在负 `spread` 归零或纯偏移无填充盒场景下提供精确紧致矩形。
- **证据位置**：`src/math/rect.mbt`（`inflate`/`translate`/`outset` 语义）。
- **被否替代方案**：采用 `1.5 * blur_radius`（若 L3 原生宿主按 `sigma = blur_radius` 实现高斯模糊则可能漏算 1.5σ–3σ 尾羽像素造成残影）或忽略负 `spread` 收缩。
- **返工后果**：若外扩不足会在 Q-04/Q-06 产生阴影拖影幽灵像素；3.0 倍保守系数已从根源杜绝该风险。

### D-05：`VectorPath` 不可变命令模型与自适应 De Casteljau 曲率细分
- **结论**：
  - `PathCommand`（`MoveTo(Vec2)`、`LineTo(Vec2)`、`QuadTo(Vec2, Vec2)`、`CubicTo(Vec2, Vec2, Vec2)`、`Close`）与 `FillRule`（`NonZero`、`EvenOdd`）派生 `Eq`、`Hash`、`Debug`。
  - `VectorPath` 私有持有 `commands : Array[PathCommand]` 与 `fill_rule : FillRule`（构造与读取均防御性拷贝），并配套 `VectorPathBuilder`（`move_to`/`line_to`/`quad_to`/`cubic_to`/`close`/`add_rect`/`add_rounded_rect`/`add_circle`/`build`）。
  - 自适应 De Casteljau 细分（`flatten(tolerance? : Double) -> Array[FlattenedSubpath]`）：
    - 默认容差 `0.25` 逻辑像素；非有限回落 `0.25`，正值下限 `1e-4`；为兼容 `1e7 px` 极端大坐标，单条曲线按控制点绝对坐标最大量级 `scale` 取有效容差 `eff_tol = max(tol, scale * 1e-9)`，防止 IEEE-754 ULP 噪音触发无效满深度细分。
    - 最大递归深度硬上限 `MAX_SUBDIVISION_DEPTH = 16`。
    - 平坦度准则（无弦长除零，兼容重合控制点、尖点与自环，严格保证最大弦偏离 `<= eff_tol`）：
      - 二次贝塞尔 `(p0, p1, p2)`：精确最大弦偏离为 `|p0 - 2*p1 + p2| / 4`，判定 `|p0 - 2*p1 + p2|^2 <= (4.0 * eff_tol)^2`（即 `16.0 * eff_tol^2`）。
      - 三次贝塞尔 `(p0, p1, p2, p3)`：紧致最大弦偏离上界为 `max(|3*p1 - 2*p0 - p3|, |3*p2 - p0 - 2*p3|) / 4`，判定 `max(|3*p1 - 2*p0 - p3|^2, |3*p2 - p0 - 2*p3|^2) <= (4.0 * eff_tol)^2`（即 `16.0 * eff_tol^2`）。
- **理由**：Wang/Hain 弦偏离紧致上界在闭合曲线、S 形拐点、`p0 == p3` 退化环上均严格满足 `<= eff_tol` 且无除法，配合尺度自适应容差与深度守卫保证在 `1e7 px` 大坐标下确定性终止。
- **证据位置**：数学上界与临界边界已在 `docs/locus-visual-primitives/evidence/d1/math-verification.txt` 验算，并在 `M-01` 单测实测验证（`R-03`）。
- **被否替代方案**：按点到端点连线垂距判定（对 `p0 == p3` 闭环失效或除以零）或固定均匀采样（高曲率精度差、平直段浪费顶点）。
- **返工后果**：仅局部在 `src/primitive/path.mbt` 内部，不影响公开 API。

### D-06：解析贝塞尔极值紧致包围盒与 1D 描边退化范围保留
- **结论**：
  - `VectorPath::bounds(self) -> @math.Rect` 使用解析极值计算精确局部包围盒（令单段单轴尺度 `scale = max(1.0, |p_i|)`）：
    - 线段：取端点 `p0, p1`；
    - 二次贝塞尔：一阶导数 `B'(t)/2 = (p0 - 2*p1 + p2)*t + (p1 - p0) = 0`，当 `|p0 - 2*p1 + p2| > 1e-12 * scale` 时求 `t = (p0 - p1) / (p0 - 2*p1 + p2) ∈ (0, 1)` 并代入求值；
    - 三次贝塞尔：一阶导数 `B'(t)/3 = a*t^2 + 2*b*t + c = 0`，其中 **`a = -p0 + 3*p1 - 3*p2 + p3`、`b = p0 - 2*p1 + p2`、`c = p1 - p0`**；当 `|a| <= 1e-12 * scale` 走线性退化分支（`|b| > 1e-12 * scale` 时取 `t = -c / (2.0 * b) ∈ (0, 1)`），否则对判别式 `disc = b*b - a*c >= 0.0` 采用数值稳定的 Citardauq 公式（`q = -(b + copysign(sqrt(disc), b))`，根为 `q / a` 与 `c / q`）筛选 `(0, 1)` 内实根并代入求值（验算证据：`docs/locus-visual-primitives/evidence/d1/math-verification.txt`）。最终通过 `Rect::from_ltrb` 构造，无面积路径（空路径、仅 `MoveTo`、1D 水平/垂直线段）按 `src/math/Rect` 约定返回 `Rect::empty()`。
  - 内部维护原始坐标极值 `raw_extents() -> (Double, Double, Double, Double)?`（保留 1D 轴对齐线段甚至单点闭合子路径的精确 `min_x <= max_x, min_y <= max_y`）。`VectorPath::stroke_bounds(self, stroke : StrokeStyle, tolerance? : Double) -> @math.Rect` 基于描边后的实际几何轮廓（含线段、端点 Cap、转角 Join 及 `Miter` 尖点或严格不漏算上界）在调用 `Rect::from_ltrb` 前先完成描边外扩，从而保证水平/垂直 1D 描边线段返回精确非空描边包围盒而非 `Rect::empty()`。
- **理由**：解析极值独立于展平容差且严格紧致（远紧于外凸控制多边形），同时彻底消除 1D 轴对齐描边线段被空安全 `Rect` 吞成 `Rect::empty()` 导致脏区漏绘的隐患。
- **证据位置**：`src/math/rect.mbt` L57–L80（确认 `width <= 0 || height <= 0` 返回 `Rect::empty()`）。
- **被否替代方案**：直接用控制点包络（不紧致，违反 `REQ-04`）或用 `path.bounds().outset(...)` 计算描边包围盒（导致 1D 水平/垂直描边线段返回空矩形，违反 `REQ-09`）。
- **返工后果**：若遗漏 1D 路径描边范围会导致下游 `DamageTracker` 完全漏绘水平/垂直分割线。

### D-07：精确几何填充绕数与描边轮廓命中算法
- **结论**：
  - **`contains_fill(pt : Vec2, tolerance? : Double) -> Bool`**：
    - 非有限点直接返回 `false`；先以原始包络闭区间 `[min_x, max_x] × [min_y, max_y]` 快速剔除。
    - 展平各子路径（填充语义下开放子路径隐式闭合回子路径起点），沿 `+X` 水平射线执行无除法整数绕数累加：
      - 上行边（`y0 <= py && y1 > py`）且 `(x1 - x0)*(py - y0) - (y1 - y0)*(px - x0) > 0.0`：`winding += 1`；
      - 下行边（`y1 <= py && y0 > py`）且 `(x1 - x0)*(py - y0) - (y1 - y0)*(px - x0) < 0.0`：`winding -= 1`。
    - `NonZero` 判定 `winding != 0`；`EvenOdd` 判定 `(winding & 1) != 0`。水平边天然跳过，射线穿过顶点时按半开 Y 区间不重不漏。
  - **`contains_stroke(pt : Vec2, stroke : StrokeStyle, tolerance? : Double) -> Bool`**：
    - `!stroke.is_visible()` 或 `!pt.is_finite()` 返回 `false`。
    - 对齐语义：
      - `Center`：以半宽 `r = stroke.width * 0.5` 检测居中描边轮廓。
      - `Outside`：若路径包含至少一个显式闭合子路径，判定 `!contains_fill(pt, tolerance?) && contains_centered_stroke(pt, r = stroke.width, ...)`；纯开放路径无内外区分，回退为 `Center`（`r = stroke.width * 0.5`）。
      - `Inside`：若路径包含至少一个显式闭合子路径，判定 `contains_fill(pt, tolerance?) && contains_centered_stroke(pt, r = stroke.width, ...)`；纯开放路径回退为 `Center`。
    - 居中描边轮廓精确解析几何（半径 `r`）：
      - 展平后过滤零长重复点；每段非零线段 `A -> B` 检测带方向矩形 `0 <= (P - A)·u <= |AB| && |(P - A)·n| <= r`（天然实现 `Butt` 端点）。
      - 开放子路径首尾端点：`Round` 测圆 `|P - E|^2 <= r^2`；`Square` 测外延 `r × 2r` 矩形；退化零长闭合单点子路径对 `Round` 测圆、`Square` 测 `2r × 2r` 正方形、`Butt` 返回 `false`。
      - 任意内折点（及闭合子路径闭合点）`V`（入向单位切线 `t_in`，出向单位切线 `t_out`，`dot = t_in · t_out`，`turn = cross(t_in, t_out)`）：
        - 同向共线（`dot >= 1.0 - 1e-12`）跳过；
        - `Round`：`dist_sq(P, V) <= r^2`；
        - 180° 折返（`|turn| <= 1e-12 && dot < 0.0`）：`Bevel`/`Miter`（斜接比趋于无穷必超限退化）不超出线段矩形外；
        - 一般转角（`|turn| > 1e-12`）：取外法向 `sign = if turn > 0.0 { 1.0 } else { -1.0 }`，`n_in = (sign * t_in.y, -sign * t_in.x)`，`n_out = (sign * t_out.y, -sign * t_out.x)`，外角锚点 `O1 = V + r * n_in`，`O2 = V + r * n_out`；
          - `Bevel`：点在三角形 `(V, O1, O2)` 内；
          - `Miter`：检查 `1.0 + dot > 1e-12 && 2.0 <= miter_limit * miter_limit * (1.0 + dot)`（等价于 `1 / sin(theta / 2) <= miter_limit`），满足则计算斜接顶点 `M = V + r * (n_in + n_out) / (1.0 + dot)` 并测四边形 `(V, O1, M, O2)`（拆为 `(V, O1, M)` 与 `(V, M, O2)` 两三角形），超限则退化为 `Bevel` 三角形 `(V, O1, O2)`。
- **理由**：纯解析闭式几何，零三角函数开销与误差，完美满足 `REQ-05`、`REQ-06` 全部边界条件。
- **证据位置**：代数恒等式 `(M - V)·n_in = r`、`|M - V|/r = sqrt(2/(1+dot)) = 1/sin(theta/2)` 已核验，并在 `M-01` 单测覆盖全矩阵。
- **被否替代方案**：仅用点到线段最近距离 `<= r` 近似描边命中（无法区分 `Butt`/`Round`/`Square` Cap 与 `Miter`/`Round`/`Bevel` Join，且会误命中斜接超限区域，违反 `REQ-06`）。
- **返工后果**：仅限 `src/primitive/path.mbt` 内部。

### D-08：`ClipShape`、`PointerEvents`、`VisualKind` 与 `NodeVisual` 模型
- **结论**：
  - `ClipShape`（`#derive(Eq, Hash, Debug)`）：`None`、`Rect(@math.Rect)`、`RoundedRect(@math.RoundedRect)`、`Path(VectorPath)`，提供 `is_none() -> Bool`、`contains_local_point(pt : @math.Vec2, tolerance? : Double) -> Bool`（`None` 恒为 `true`；其余分别委派对应精确几何判定）与 `local_aabb() -> @math.Rect?`（`None -> None`，其余 `Some(...)`）。
  - `PointerEvents`（`#derive(Eq, Hash, Debug)`）：`Auto`、`None`、`BoxNone`、`BoxOnly`。
  - `TextDecoration`：`None`、`Underline`、`LineThrough`、`Overline`；`TextRunVisual` 仅含 `color : @math.Color`、`decoration : TextDecoration`、`decoration_color : @math.Color?`、`decoration_thickness : Double`（非负有限）——**严禁包含 `ShapedTextId` 或 `first_baseline`**。
  - `ImageFit`：`Fill`、`Contain`、`Cover`、`ScaleDown`、`None`；`ImageVisual` 含 `image : ImageId`、`source_rect : @math.Rect?`、`fit : ImageFit`、`radii : @math.CornerRadii`。
  - `BoxVisual` 含 `fill : Paint`、`radii : @math.CornerRadii`、`stroke : StrokeStyle?`、`shadows : Array[BoxShadow]`（防御性拷贝），另提供 `contains_local_point(box_size : @math.Size, pt : @math.Vec2) -> Bool` 支撑 Q-05 圆角切角与外描边精确窄相命中。
  - `PathVisual` 含 `path : VectorPath`、`fill : Paint`、`stroke : StrokeStyle?`，提供 `contains_local_point(pt : @math.Vec2, tolerance? : Double) -> Bool`。
  - `VisualKind`：`Container`、`Box(BoxVisual)`、`Path(PathVisual)`、`TextRun(TextRunVisual)`、`Image(ImageVisual)`。
  - `NodeVisual` 私有持有 `kind : VisualKind`、`opacity : Double`（`clamp_unit` 钳制至 `[0.0, 1.0]`，默认 `1.0`）、`blend_mode : BlendMode`（默认 `Normal`）、`clip : ClipShape`（默认 `None`）、`pointer_events : PointerEvents`（默认 `Auto`），提供全套便捷构造器、`with_*` 更新器与只读访问器。
- **理由**：严格对齐 Q-02 要求及下游 Q-04（唯一事实源）、Q-05（窄相命中与裁剪门控）、Q-06（渲染状态栈指令生成）全部接口需求。
- **证据位置**：`/Users/draco/Work/fluxionlab/locus/main/prompt/locus.md` Q-02/Q-04/Q-05/Q-06 正文。
- **被否替代方案**：在 `TextRunVisual` 冗余保存 `ShapedTextId` 或 `first_baseline`（明文禁止，破坏单事实源并引发退役泄露）。
- **返工后果**：接口遗漏会导致 Q-04/Q-05/Q-06 需要返工补充 `src/primitive/`，因此 `M-02` 以 `downstream_test.mbt` 编译验证下游全部消费路径。

### D-09：精确墨水外扩 `visual_outset` 与 `local_ink_bounds` 语义
- **结论**：
  - `NodeVisual::visual_outset(self) -> @math.Edges` 返回图元几何层面的四边非负外扩量（不因 `opacity` 归零，方便布局/调试查询）：
    - `Container`、`TextRun`、`Image`：`Edges::zero()`；
    - `Box(bv)`：取描边 `Edges::all(s.box_outset())`（若 `stroke` 可见）与全部外阴影 `sh.outset_edges()` 的逐边最大值（`Edges::max`）；
    - `Path(pv)`：若 `pv.stroke` 可见，按与 `D-07` 完全一致的有效对齐（`if pv.path.has_closed_subpath() { s.alignment() } else { StrokeAlignment::Center }`）计算外扩，返回 `Edges::all(s.effective_path_outset(pv.path.has_closed_subpath()))`（闭合路径 `Inside -> 0.0`、`Center -> w/2 * factor`、`Outside -> w * factor`；纯开放路径统一按 `Center -> w/2 * factor`；其中 `Miter` 计入 `miter_limit`、`Square` Cap 计入 `sqrt(2)`），否则 `Edges::zero()`。
  - `NodeVisual::local_ink_bounds(self, box_size : @math.Size) -> @math.Rect`：
    - 若 `self.opacity <= 0.0` 返回 `Rect::empty()`（不可见节点不产生渲染墨水，供 Q-04 零脏区短路）。
    - **不用节点自身 `self.clip` 截断**（`self.clip` 裁剪子内容；外投影与外描边绘制在盒边界之外，与 CSS 及 Q-04「与祖先有效裁剪世界包围盒求交」语义一致）。
    - `Container`：`Rect::empty()`。
    - `TextRun(tv)`：若 `!tv.color.is_transparent()` 或存在可见装饰线，返回 `Rect::from_origin_size(Vec2::zero(), box_size)`，否则 `Rect::empty()`。
    - `Image(iv)`：若 `iv.image.is_valid()` 返回 `Rect::from_origin_size(Vec2::zero(), box_size)`，否则 `Rect::empty()`。
    - `Box(bv)`：记 `box_rect = Rect::from_origin_size(Vec2::zero(), box_size)`；若 `box_rect.is_empty()` 返回 `Rect::empty()`；并集聚合：可见填充或任一可见内阴影（`sh.inset() && sh.is_visible()`）触发的 `box_rect`、可见描边 `box_rect.outset(Edges::all(s.box_outset()))` 以及每条外阴影的 `sh.local_bounds(box_rect)`。
    - `Path(pv)`：独立于 `box_size`，并集聚合可见填充 `pv.path.bounds()` 与可见描边 `pv.path.stroke_bounds(s)`，完整覆盖超出局部盒（含负坐标）的自由矢量路径以及 1D 轴对齐描边线段。
- **理由**：保证任何实际可绘制像素（圆角描边、外投影、尖角斜接、超盒曲线、1D 线段）100% 落入 `local_ink_bounds`，残余漏算严格为 `0`。
- **证据位置**：`/Users/draco/Work/fluxionlab/locus/main/prompt/locus.md` Q-02、Q-04。
- **被否替代方案**：对 `Path` 用 `box_size` 裁剪或忽略 `opacity == 0.0`（前者漏掉自由画布超盒路径，后者令透明节点在 Q-04 持续触发无用重绘）。
- **返工后果**：若 `local_ink_bounds` 偏小将导致 Q-04/Q-06 产生不可接受的幽灵像素残影。

## 4. 风险清单

| 编号 | 不确定的量 | 依赖决定 | 消除方式与分支 | 状态 |
|---|---|---|---|---|
| **R-01** | 工具链、基线门禁及临时目录干净克隆 `.deps/delta` 透传可用性 | 全部里程碑与验收 | 立项期实测 worktree 与临时干净克隆运行 `bash scripts/ci.sh`（证据：`evidence/d0/baseline-ci.txt`、`evidence/d0/clean-clone-ci.txt`）。已确认 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta` 透传通过（`1858 ms`）。 | **已退休（d0）** |
| **R-02** | MoonBit 1.0 对单字段 `Int32` `#valtype` 及含 `Array[...]` 的 `#derive(Eq, Hash, Debug)` 三后端支持 | `D-02`、`D-03`、`D-05`、`D-08` | 立项期在独立临时模块实测 `native` / `js` / `wasm-gc` 三后端编译与单测（证据：`evidence/d0/moonbit-probes.txt`）。三后端均通过。 | **已退休（d0）** |
| **R-03** | 极端大坐标（`1e7 px`）De Casteljau 细分终止性与精度、退化控制点三次贝塞尔极值、水平边/顶点精确射线绕数，以及 `Miter` 超限退化与 1D 描边线段包围盒在三后端的浮点一致性 | `D-05`、`D-06`、`D-07` | 在 `M-01` 编写专门边界与对抗单测覆盖上述全部极端场景并在三后端实测通过；Cycle 1 暴露的近退化/大坐标转角误报（`C1-D01`）已于 Cycle 2 根除并通过干净克隆三后端全量及独立对抗核验（证据：`evidence/cycle-2/verifier-c2.txt`）。 | **已退休（Cycle 2）** |
| **R-04** | 下游 Q-04/Q-05/Q-06 零修改消费完备性、`TextRun` 无 `ShapedTextId`/`first_baseline` 静态保证，以及并行 Q-03 推进期间合入 `origin/main` 与 GitHub Actions CI 通过 | `D-01`、`D-08`、`D-09` | 在 `M-02` 编写覆盖 Q-04/Q-05/Q-06 消费模式的黑盒集成测试 `downstream_test.mbt`、核查 `pkg.generated.mbti`、执行 `git merge origin/main` + PR + `gh pr checks --watch` + `gh pr merge --merge`，并由验收者在 `origin/main` 干净克隆复验；若 `origin/main` 合并出现共享文档冲突，按规则取并集解决后重跑 `bash scripts/ci.sh`。 | **开放（M-02 退休）** |

## 5. 验收契约

本任务为 **A 类**，全部三条核心目标均有仓库内纯内存确定性测试及 `bash scripts/ci.sh` 三后端可执行判定器。

### 契约 1（对应核心目标 1：外部句柄与无 `NaN` 材质画刷代数）
- **人口的权威来源**：`src/primitive/{moon.pkg,handle.mbt,paint.mbt,pkg.generated.mbti}` 全部公开类型/构造器与 `src/primitive/{handle_test.mbt,paint_test.mbt}` 全量确定性测试，以及 `bash scripts/ci.sh` 全子包检查清单。
- **信任基**：MoonBit 1.0 编译器/运行时（`native` / `js` / `wasm-gc`）及仓库既有门禁 `scripts/ci.sh`。
- **未知即失败**：任何编译警告、`.mbti` 漂移、测试失败、跨界文件改动或 `.deps/delta` 变动均判失败。
- **残余容忍**：`0`（与 Task 价值判断一致）。
- **资格化方式**：正向构造与等价性/哈希单测 + 负向边界单测（`from_raw(0/-1/-2147483648)`、`NaN`/`±Inf`/`-0.0` 构造参数、`miter_limit < 1.0`、输入数组外部变异隔离）+ `moon.pkg` 依赖与 `git diff` 边界检查。
- **d0 真实切片运行**：基线仓库运行 `bash scripts/ci.sh`（worktree `2779 ms`、干净克隆 `1858 ms`；三后端各 `29/29 passed, 0 failed, 0 unknown`）及三后端 `#valtype`/`Array` 派生探针（`3/3 targets passed, 0 failed, 0 unknown`），证据 `evidence/d0/baseline-ci.txt`、`evidence/d0/clean-clone-ci.txt`、`evidence/d0/moonbit-probes.txt`；`src/primitive/` 尚未创建（待 `M-01` 交付）。单位成本：单次 `ci.sh` `~1.9–2.8 s`（另引用 Q-01 实测：工作者 `~5.0 min/步`，验收者 `~2.5 min/圈`）。

### 契约 2（对应核心目标 2：矢量路径曲率细分、紧致包围盒与精确填充/描边命中）
- **人口的权威来源**：`src/primitive/path.mbt`、`src/primitive/path_test.mbt` 覆盖的全部路径命令、填充规则、端点/转角/斜接/对齐组合与极端几何用例，经 `bash scripts/ci.sh` 在三后端全量执行。
- **信任基**：MoonBit 1.0 三后端 IEEE-754 `Double` 运算语义与 `scripts/ci.sh`。
- **未知即失败**：任一几何断言失败、细分超时/栈溢出、非有限坐标输出、三后端结果不一致或编译警告均判失败。
- **残余容忍**：`0`（与 Task 价值判断一致）。
- **资格化方式**：正向与负向对抗单测覆盖：二次/三次贝塞尔解析极值包围盒严格紧于外凸控制点包络、`1e7 px` 大坐标与重合控制点安全终止、凹多边形、自交五角星（中心点 `NonZero == true` 且 `EvenOdd == false`）、带孔圆环（同向 vs 反向绕向 `NonZero`/`EvenOdd` 差分）、射线精确穿过水平边与顶点、`Butt`/`Round`/`Square` Cap 边界内外点、`Miter`/`Round`/`Bevel` Join 与斜接超限/180° 折返退化 Bevel、`Center`/`Inside`/`Outside` 对齐命中、1D 水平/垂直线段 `stroke_bounds` 非空。
- **d0 真实切片运行**：复用 `evidence/d0/clean-clone-ci.txt` 基线门禁切片（`1858 ms`，三后端 `29/29 passed, 0 failed, 0 unknown`）；`path.mbt` 极端几何边界留列为 `R-03` 于 `M-01` 实测退休。

### 契约 3（对应核心目标 3：裁剪形状、节点视觉图元、精确墨水外扩与合入 `main`）
- **人口的权威来源**：`src/primitive/visual.mbt`、`src/primitive/{visual_test.mbt,downstream_test.mbt}`、`src/primitive/pkg.generated.mbti`，以及合并 PR 后 `origin/main` 干净克隆上运行的 `bash scripts/ci.sh`。
- **信任基**：MoonBit 1.0 编译器/运行时、`scripts/ci.sh` 与 GitHub Actions CI。
- **未知即失败**：任何测试失败、`TextRunVisual` 出现 `ShapedTextId`/`first_baseline`、阴影/描边/超盒路径墨水外扩漏算、边界外文件修改、PR 检查失败或 `origin/main` 干净克隆 `ci.sh` 失败均判失败。
- **残余容忍**：`0`（与 Task 价值判断一致）。
- **资格化方式**：正负向单测验证 4 种 `ClipShape`（含圆角切角外 `false` 与自由路径裁剪）与 `local_aabb`、4 种 `PointerEvents`、`opacity` 钳制与 `0.0` 墨水归零、多层外阴影（含偏移/正负 `spread`/模糊核）+ 外描边 + `inset`/透明阴影忽略 + 尖角路径斜接 + 超盒负坐标自由路径 + 1D 描边线段 `visual_outset`/`local_ink_bounds` 无漏算；静态核查 `.mbti` 确认 `TextRunVisual` 无 `ShapedTextId`/`first_baseline`；`downstream_test.mbt` 模拟 Q-04/Q-05/Q-06 消费路径；最终在 `origin/main` 干净克隆通过 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`。
- **d0 真实切片运行**：复用 `evidence/d0/clean-clone-ci.txt`（`1858 ms`，三后端 `29/29 passed, 0 failed, 0 unknown`）；下游消费完备性与合入流程列为 `R-04` 于 `M-02` 实测退休。

## 6. 圈计划

### M-01（竖切）：外部句柄、材质画刷代数与矢量路径几何引擎（状态：`已完成`）
- **可观察结果**：在 `src/primitive/` 建成独立子包（`moon.pkg`、`handle.mbt`、`paint.mbt`、`path.mbt`、`handle_test.mbt`、`paint_test.mbt`、`path_test.mbt`、`pkg.generated.mbti`），完整实现 `REQ-01`–`REQ-06`，三后端 `bash scripts/ci.sh` 零警告全绿并推送检查点至 `origin locus-visual-primitives`。
- **覆盖 Task 要求**：`REQ-01`、`REQ-02`、`REQ-03`、`REQ-04`、`REQ-05`、`REQ-06`（核心目标 1 & 2）。
- **前置里程碑**：无（首个竖切里程碑，消除最高几何算法风险）。
- **验收命令**：
  - `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（于分支最新提交的干净克隆上执行）
  - `git diff 64fb8016dd29805a6f498f6b0311e0b2dc5ebb68..HEAD --name-only`（验证仅改动 `src/primitive/` 与 `docs/locus-visual-primitives/`）
  - 核查 `src/primitive/moon.pkg` 仅依赖 `fluxionlab/locus/math` 与标准库，源码零 `extern "js"` / `extern "C"`。
- **退休的风险**：`R-03`。
- **进度量**：`requirements_verified(up)`（`0 -> 6`）。
- **估算圈数与依据**：`1` 圈（参考 Q-01 实测：单步交付 ~500–700 行源码+黑盒测试约 `5–7 min`，独立验收约 `2.5–3.5 min`，单次 `ci.sh` `~2 s`）。
- **量反映不了的完成条件**：`M-01` 检查点已推送至 `origin locus-visual-primitives`；`R-03` 全部极端场景（`1e7` 大坐标、退化曲线、水平边/顶点射线、斜接超限退化 Bevel、1D 描边包围盒）均有实测单测证据落盘。
- **初始步划分**：
  - `M-01 / Step 1`：搭建 `src/primitive/moon.pkg`，实现 `handle.mbt`、`paint.mbt`、`path.mbt` 与黑盒测试 `handle_test.mbt`、`paint_test.mbt`、`path_test.mbt`，执行 `bash scripts/update-mbti.sh` 与 `bash scripts/ci.sh`，自查并推送检查点到 `origin locus-visual-primitives`，标 `M-01` 为 `待审`。

### M-02：裁剪、节点视觉图元、精确墨水外扩与合入 `main`（状态：`待审`）
- **可观察结果**：在 `src/primitive/` 完成 `visual.mbt`、`visual_test.mbt`、`downstream_test.mbt` 与更新后的 `pkg.generated.mbti`，完整实现 `REQ-07`–`REQ-09`；合并最新 `origin/main` 并经 `bash scripts/ci.sh` 全绿后推送 `origin locus-visual-primitives`，通过 `gh pr create --fill` → `gh pr checks --watch` 全绿 → `gh pr merge --merge`（不传 `--delete-branch`）合入 `main`，最终由验收者在 `origin/main` 干净克隆上运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 全量核验通过。
- **覆盖 Task 要求**：`REQ-07`、`REQ-08`、`REQ-09`（核心目标 3）及工作树合入 `main` 约束。
- **前置里程碑**：`M-01`（`已完成`）。
- **验收命令**：
  - `git fetch origin && git merge-base --is-ancestor <pr_head_or_merge_commit> origin/main`（核验已合入 `origin/main`）
  - 在 `origin/main` 的干净克隆上执行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`
  - 核查 `src/primitive/pkg.generated.mbti` 确认 `TextRunVisual` 不含 `ShapedTextId` 或 `first_baseline`，且本分支相对 `origin/main` 合并基线仅新增/修改 `src/primitive/` 与 `docs/locus-visual-primitives/`。
- **退休的风险**：`R-04`。
- **进度量**：`requirements_verified(up)`（同口径连续推进 `6 -> 9`）。
- **估算圈数与依据**：`1` 圈（参考 Q-01 实测：工作者实现 + PR/CI 合并约 `5–8 min`，验收者干净克隆核验约 `2.5–3.5 min`）。
- **量反映不了的完成条件**：PR 已全部检查通过并合入 `origin/main`；`origin/main` 干净克隆三后端 `bash scripts/ci.sh` 全绿零警告；`downstream_test.mbt` 覆盖 Q-04/Q-05/Q-06 全部消费接口。
- **初始步划分**：
  - `M-02 / Step 1`：实现 `src/primitive/visual.mbt` 及 `visual_test.mbt`、`downstream_test.mbt`，运行 `bash scripts/update-mbti.sh`，执行 `git merge origin/main` 同步主干后通过 `bash scripts/ci.sh`，自查并推送 `origin locus-visual-primitives`，通过 `gh pr create --fill` → `gh pr checks --watch` → `gh pr merge --merge` 合入 `main`，标 `M-02` 为 `待审`。

## 7. 估算与硬预算

- **预计总圈数 `C = 2`**（`M-01` 1 圈 + `M-02` 1 圈）。
- **估算依据与假设**：
  - 引用同仓上一任务 `Q-01`（`docs/locus-math-geometry/retro.md`）实测单位成本：工作者 `~5.0 min / 步`、验收者 `~2.5 min / 圈`、复评率 `0.0`、`bash scripts/ci.sh` 干净克隆冷跑 `1.86 s`（本任务 `d0` 实测）。
  - 假设 `M-01` 路径几何单步与 `M-02` 视觉图元+PR 合入单步均可在单次工作会话内一次通过，无跨圈返工；下一次核对点为 `Cycle 1` 验收结束时。
- **用户硬预算**（来自 Task「价值判断」，不随估算上调）：
  - 付费验证上限：**`0 美元`**；当前已用量：**`0 美元`**。
  - 圈数/墙钟硬上限：用户未设硬上限（按合理投入与独立评审规则约束）。
