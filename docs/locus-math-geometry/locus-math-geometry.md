```text
status: 实现中
design-round: 0/3
cycle: 1/2
current-milestone: M-02
milestones: 1/2
risks: 3/4
progress: requirements_verified(up): 0, 5
reentries: 0
next-step: M-02 / Step 1：在 src/math/ 实现 CornerRadii/RoundedRect（CSS Backgrounds-3 等比钳制、四分之一椭圆切角精确命中、同心 outset/inset）与 Transform2D（全部变换、复合、around_origin、平移快路径、奇异安全 inverse、1e7 px 精度与空安全 AABB），补齐下游 Q-02/Q-03/Q-04 消费视角黑盒单测以退休 R-04，更新 pkg.generated.mbti，三后端 bash scripts/ci.sh 全绿并推送 origin main
```

# locus-math-geometry 设计文档

## 1. 背景与基线

- **任务目标定位**：构建 `fluxionlab/locus` 首个零内部依赖基础子包 `src/math/`（包路径 `fluxionlab/locus/math`），向上游并行子包 `src/primitive/`（Q-02）、`src/spatial/`（Q-03）及汇聚层 `src/scene/`（Q-04）、`src/input/`（Q-05）、`src/display_list/`（Q-06）提供防 ABA 代数句柄与槽位容器、零 `NaN` 空安全 2D 几何与色彩原语、高分屏累积边缘像素对齐、CSS Backgrounds-3 圆角矩形及奇异安全 `Double` 精度 2D 仿射变换矩阵。
- **基线状态**（证据：`docs/locus-math-geometry/evidence/d0/env-and-stdlib.txt`、`docs/locus-math-geometry/evidence/d0/clean-clone-ci.txt`）：
  - Git revision：`fcd0d6edf75fae98508965a8338762867e40cfca`（分支 `main`，基线工作树干净，除本次新建的 `docs/locus-math-geometry/` 外无改动）。
  - 工具链：`moon 0.1.20261207 (454d7df 2026-12-07)`、`node v26.13.0`；`.deps/delta -> /Users/draco/Work/fluxionlab/delta`（只读）。
  - 基线测试：`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端各 1/1 测试通过、零警告（热运行 `268 ms`；临时干净克隆传入 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta` 冷运行 `2789 ms`）。
  - 标准库核实：MoonBit 1.0 `Double::round` 在非 JS 与 JS 后端均采用 round-half-towards-+∞（`double_round_nonjs.mbt` 对齐 `Math.round`），`[-0.5, 0)` 可能产出 `-0.0`；`Hasher::combine_double` 已将 `-0.0` 归零；`moon.pkg` 导入别名语法为 `"moonbitlang/core/math" @core_math,`。

## 2. 目标与完成定义

| 要求 | 承重核心目标 | 确立方式 |
|---|---|---|
| 核心目标 1：`SceneNodeId` 与 `GenArena[T]` | 核心目标 1 | 验收契约 1（`src/math/` 黑盒测试 + `bash scripts/ci.sh` 三后端全绿） |
| 核心目标 2：零 `NaN` 2D 几何/色彩、空安全 `Rect`、`snap_to_pixel_grid`、`RoundedRect` | 核心目标 2 | 验收契约 2（`src/math/` 黑盒测试 + `bash scripts/ci.sh` 三后端全绿） |
| 核心目标 3：奇异安全 `Transform2D` 与三后端交付 | 核心目标 3 | 验收契约 3（`src/math/` 黑盒测试 + `bash scripts/ci.sh` 三后端全绿 + `origin main` 同步） |
| `REQ-01` 子包独立与范围边界 | 核心目标 1 | 检查 `src/math/moon.pkg` 无内部包依赖、纯 MoonBit、`git diff` 仅含 `src/math/` 与 `docs/locus-math-geometry/` |
| `REQ-02` `SceneNodeId` 私有字段与 64 位无损打包 | 核心目标 1 | 核查 `src/math/pkg.generated.mbti` 无裸 `(index, gen)` 构造器 + 打包/解包/哨兵单测 |
| `REQ-03` `GenArena[T]` 防 ABA 与 `gen != 0` | 核心目标 1 | 槽位高频复用、`clear` 后旧句柄失效、`alloc_with`、越界/空哨兵拦截单测 |
| `REQ-04` `Vec2`/`Size`/`Edges`/`Color` 零 `NaN` | 核心目标 2 | 构造/运算 `NaN`/`±Inf`/`-0.0` 净化、RGBA8 与预乘 Alpha 往返/叠乘单测 |
| `REQ-05` 空安全 `Rect` 与 `snap_to_pixel_grid` | 核心目标 2 | 空矩形与负坐标 `union` 单位元、半开 `contains_point`、相邻 `50.5px` 兄弟在 `1x`/`2x` 零裂缝三后端单测 |
| `REQ-06` `CornerRadii`/`RoundedRect` | 核心目标 2 | CSS Backgrounds-3 超限等比缩放 `effective_radii`、四分之一椭圆切角内外命中、同心 `outset`/`inset` 单测 |
| `REQ-07` `Transform2D` 复合/求逆/大坐标 | 核心目标 3 | 旋转+缩放+错切复合与逆矩阵往返、奇异/近奇异返回 `None` 零 `NaN`、`1e7 px` 精度、空矩形 AABB 单测 |
| `REQ-08` 下游零修改消费、`.mbti` 与推送 | 核心目标 1、2、3 | `bash scripts/update-mbti.sh` 零漂移 + 下游调用模式测试 + `bash scripts/ci.sh` 三后端通过 + `git push origin main` |

**完成定义**：全部 3 份核心目标验收契约通过，全部风险（`R-01`..`R-04`）均已退休，全部里程碑（`M-01`、`M-02`）状态为 `已完成`，`bash scripts/ci.sh` 在最后一次提交的干净克隆上三后端零警告全绿，且提交已推送至 `origin main`。

## 3. 决定登记

### D-01：子包文件布局与零内部依赖边界
- **结论**：新建独立子包 `src/math/`（包名 `fluxionlab/locus/math`），`src/math/moon.pkg` 仅依赖 `"moonbitlang/core/math" @core_math`（无任何内部包及 `fluxionlab/delta` 依赖），按职责分为 `handle.mbt`（`SceneNodeId`、`GenArena[T]`）、`primitives.mbt`（`Vec2`、`Size`、`Edges`、`Color`）、`rect.mbt`（`Rect`、`CornerRadii`、`RoundedRect`）、`transform.mbt`（`Transform2D`）及对应黑盒测试 `*_test.mbt`；`pkg.generated.mbti` 统一由 `bash scripts/update-mbti.sh` 生成；严禁改动根包 `src/moon.pkg`、`src/locus.mbt` 及 `.deps/delta`。
- **理由**：遵守 `Q-01` 边界与 `AGENTS.md` 单向分层铁律，确保并行开发的 `src/primitive/` 与 `src/spatial/` 可直接导入 `"fluxionlab/locus/math"` 而零根包冲突。
- **证据位置**：`docs/locus-math-geometry/evidence/d0/env-and-stdlib.txt`（`moon.pkg` 别名语法实证）。
- **被否替代方案**：将所有代码放进单文件 `math.mbt`（不利于按职责维护与审阅）；或在 `src/locus.mbt` 提前 re-export（违反 `Q-01` 边界，会阻塞后续并行任务合并）。
- **若错的返工后果**：违反边界或包依赖将导致下游 `Q-02`/`Q-03` 无法直接导入或产生合并冲突。

### D-02：`SceneNodeId` 私有 64 位位布局与 `GenArena[T]` 代数推进协议
- **结论**：
  - `SceneNodeId` 声明为 `#valtype` + `#derive(Eq, Hash, Debug)`，仅含私有字段 `priv index : Int32`、`priv gen : Int32`（不暴露裸构造器），提供 `none()`（`index = 0, gen = 0`）、`is_valid()`（`gen > 0 && index >= 0`）、`is_none()`（`!is_valid()`）、只读 `index() -> Int32` / `gen() -> Int32`、`to_u64() -> UInt64`（`(gen_u32 << 32) | index_u32`）与 `from_u64(raw : UInt64) -> SceneNodeId`（解包高 32 位为 `gen`、低 32 位为 `index`；若 `gen <= 0 || index < 0` 则规范化为 `SceneNodeId::none()`）。
  - `GenArena[T]` 使用内部 `slots : Array[ArenaSlot[T]]`（存储 `mut value : T?`、`mut gen : Int32`）、`free_list : Array[Int32]` 与 `mut active : Int32`。新槽位初始 `gen = 1`；每次 `remove` 释放槽位或 `clear()` 清空已占槽位时，递增该槽位代数 `next_gen(g) = if g == @int.MAX_VALUE { 1 } else { g + 1 }`（永不为 `0`），使 `remove` 与 `clear` 后的旧句柄均被 ABA 拦截。`alloc_with(f)` 先从 `free_list` 弹出或追加保留占位槽位（`value = None`，不放回空闲栈），构造 `id` 后调用 `f(id)` 再填入 `Some(val)` 并递增 `active`，避免回调重入时复用同一槽位。提供 `new`、`alloc`、`alloc_with`、`get`、`set`、`update`、`remove`、`contains`、`active_count`、`is_empty`、`capacity`、`clear`、`each`、`ids`。
- **理由**：与 `@delta` `ScopeId`/`SignalId` 的 `#valtype` + 只读 `index()`/`gen()` 习惯一致，既防止伪造裸 `(index, gen)` 又允许下游 `SpatialIndex`/`SceneGraph` 用 `index()` 做 O(1) 稠密槽位映射并以 `gen()` 防 ABA，且 100% 无双向引用环。
- **证据位置**：`.deps/delta/src/core/ids.mbt`（`#valtype` + `#derive(Eq, Hash, Debug)` + `priv index/gen : Int32`）。
- **被否替代方案**：`clear()` 直接 `slots.clear()`（会导致清空后新分配从 `(0, 1)` 重启，令外部持有的旧句柄意外 ABA 命中！）；或暴露 `SceneNodeId::new(index, gen)`（直接违反 `REQ-02` 禁暴露裸构造器要求）。
- **若错的返工后果**：下游 `src/scene/` 的 `user_tag` 写入或节点移除复用会出现同帧 ABA 静默篡改。

### D-03：全类型零 `NaN` 与 `-0.0` 构造/运算净化
- **结论**：`Vec2`、`Size`、`Edges`、`Color`、`Rect`、`CornerRadii`、`RoundedRect`、`Transform2D` 的全部字段均为 `priv`，公开只读访问器与构造方法；所有数值入口经统一净化辅助函数：`sanitize_finite(v)`（非有限或 `v == 0.0` 均归 `0.0`）、`sanitize_non_negative(v)`（非有限或 `v <= 0.0` 归 `0.0`）、`clamp_unit(v)`（非有限或 `<= 0.0` 归 `0.0`，`>= 1.0` 归 `1.0`）。`Vec2` 额外提供 `try_new(x, y) -> Vec2?`（非有限返回 `None`）与 `is_finite(self) -> Bool`；所有几何类型派生 `Eq`、`Hash`、`Debug`（`#valtype` 适用范围由 `R-03` 在 `M-01` 三后端验证定型）。
- **理由**：在类型构造边界根除 `NaN`/`±Infinity`/`-0.0`，从结构上保证 `Eq` 自反性（不破坏 `@delta` 相等性短路）与 `Debug`/`Hash` 跨后端确定性。
- **证据位置**：`docs/l2-architecture-and-seam-contract.md` 第 2 节、`docs/locus-math-geometry/evidence/d0/env-and-stdlib.txt`。
- **被否替代方案**：暴露 `pub` 字段仅在文档提醒调用方勿传 `NaN`（调用方或运算溢出可绕过校验污染 `@delta` 信号）。
- **若错的返工后果**：一旦有 `NaN` 落入 `Eq` 结构，下游 `SceneGraph` 响应式属性更新将陷入无限脏帧重算。

### D-04：`Color` 归一化直通 Alpha 表示与 RGBA8 / 预乘 Alpha 换算
- **结论**：`Color` 内部以归一化直通 Alpha 四通道 `(r, g, b, a : Double)` 存储在 `[0.0, 1.0]`；提供 `from_rgba(r, g, b, a)`、`from_rgb(r, g, b)`、`from_rgba8(r, g, b, a : Int32)`、`from_rgb8(r, g, b : Int32)`、`from_u32_rgba(UInt32)`、`to_rgba8() -> (Int32, Int32, Int32, Int32)`、`to_u32_rgba() -> UInt32`、`r()`/`g()`/`b()`/`a()`、`with_alpha(Double)`、`multiply_opacity(Double)`、`is_transparent()`（`a <= 0.0`）、`is_opaque()`（`a >= 1.0`）、`transparent()`/`black()`/`white()`，以及直通↔预乘换算 `to_premultiplied() -> (Double, Double, Double, Double)`、`from_premultiplied(r, g, b, a : Double) -> Color`（`a <= 0.0` 时 RGB 归零防除零，否则 `clamp_unit(c / a)`）与 `to_premultiplied_rgba8() -> (Int32, Int32, Int32, Int32)`。
- **理由**：`Double` 直通存储避免连续 `multiply_opacity` 的 8-bit 舍入累积误差，同时 `(c * 255.0).round().to_int()` 保证 `0..=255` 全量 RGBA8 往返无损，且直接支撑 `src/primitive/` 渐变/阴影与 `src/display_list/` 扁平编码。
- **证据位置**：`prompt/locus.md` Q-01/Q-02/Q-06 需求。
- **被否替代方案**：内部仅存 RGBA8 `Byte`（多次不透明度叠乘与预乘/反预乘会产生明显精度劣化）。
- **若错的返工后果**：下游阴影/渐变与离屏不透明度叠乘产生色偏或三后端舍入差异。

### D-05：空安全 `Rect` 代数与高分屏累积边缘对齐 `snap_to_pixel_grid`
- **结论**：
  - `Rect::empty()` 唯一规范表示为 `(0.0, 0.0, 0.0, 0.0)`；`Rect::new(x, y, w, h)` 与 `Rect::from_ltrb(l, t, r, b)` 对任何非有限入参、溢出非有限（`!(x + w).is_finite()` 等）或 `w <= 0.0 || h <= 0.0` 统一归约为 `Rect::empty()`。
  - `union` 以空矩形为严格单位元（不向 `(0, 0)` 偏移，负坐标完整保真）；`contains_point` 为半开 `[x, x + w) × [y, y + h)`（空矩形恒 `false`）；`intersection` / `intersects` 与半开语义一致（纯边贴合不相交）；`contains_rect` 任一方为空返回 `false`；`translate`/`inflate`/`outset`/`inset` 对空矩形恒返回空矩形；同时暴露 `min_x`/`min_y`/`max_x`/`max_y`/`origin`/`size`/`center`/`area`/`perimeter` 供 `src/spatial/` SAH BVH 与 `DamageTracker` 直接消费。
  - `snap_to_pixel_grid(scale_factor : Double) -> Rect`：空矩形返回 `Rect::empty()`；`!scale_factor.is_finite() || scale_factor <= 0.0` 返回 `self`；正常按 `l = (min_x * s).round() / s`、`t = (min_y * s).round() / s`、`r = (max_x * s).round() / s`、`b = (max_y * s).round() / s` 经 `Rect::from_ltrb(l, t, r, b)` 反推宽高。
- **理由**：对绝对四边独立舍入保证共享边界的相邻兄弟节点得到完全相同的对齐边坐标，根除 `1px` 裂缝与溢出；已验证 MoonBit `Double::round` 三后端语义一致且 `from_ltrb` 消除 `-0.0`。
- **证据位置**：`docs/locus-math-geometry/evidence/d0/env-and-stdlib.txt`、`docs/l2-architecture-and-seam-contract.md` 第 2/3.2 节。
- **被否替代方案**：分别对 `x` 与 `width` 独立 `round`（两个 `50.5px` 兄弟在 `1x` 下均变为 `51px`，总宽溢出 `1px` 且重叠）。
- **若错的返工后果**：相邻 UI 控件在 `1x`/`1.5x`/`2x` 屏幕出现肉眼可见的 `1px` 缝隙或重绘闪烁。

### D-06：`CornerRadii` 与 `RoundedRect` CSS Backgrounds-3 规范化与切角几何
- **结论**：
  - `CornerRadii` 以四角独立椭圆半径 `top_left, top_right, bottom_right, bottom_left : Vec2` 存储（各分量非负有限；单角任一轴 `<= 0.0` 规范为尖角 `Vec2::zero()`），提供 `zero()`、`uniform(r)`、`from_corners(tl, tr, br, bl)`、`from_elliptical(tl, tr, br, bl)` 及四角访问器。
  - `RoundedRect` 持有 `rect : Rect` 与 `radii : CornerRadii`（空矩形时 `is_empty() == true` 且 `effective_radii() == CornerRadii::zero()`）。`effective_radii()` 按 CSS Backgrounds-3 §5.5 计算四边缩放因子 `f = min(1.0, w/(tl.x+tr.x), w/(bl.x+br.x), h/(tl.y+bl.y), h/(tr.y+br.y))`（跳过和为 `0` 的边）并等比例缩放全部八个半径分量。
  - `contains_point(pt)` 先校验 `rect.contains_point(pt)`，再对落入四个角矩形的点按 `effective_radii()` 校验四分之一椭圆不等式 `(dx / rx)^2 + (dy / ry)^2 <= 1.0`。
  - 同心 `outset(edges)` / `inset(edges)`：先取 `eff = self.effective_radii()`，对 `rect` 做 `outset`/`inset`（空矩形保持空）；`inset` 对每角按 `(max(0, rx - h_edge), max(0, ry - v_edge))` 内缩；`outset` 对非零圆角按 `(max(0, rx + h_edge), max(0, ry + v_edge))` 外扩，原本尖角保持 `(0, 0)`（对齐 CSS `box-shadow` spread 语义）。
- **理由**：同时支持等半径圆角与非对称椭圆圆角，无除零风险，且与下游 `src/primitive/` 阴影/描边与 `src/input/` 圆角裁剪命中完全一致。
- **证据位置**：`prompt/locus.md` Q-01/Q-02/Q-05 需求。
- **被否替代方案**：仅支持标量统一圆角（无法表达非对称 `outset`/`inset` 产生的椭圆角及四分之一椭圆切角命中）。
- **若错的返工后果**：下游 `ClipShape::RoundedRect` 在非等边距描边/阴影外扩或极端超限圆角时命中与视觉偏离。

### D-07：`Transform2D` 3×2 列向量复合、奇异安全求逆与空安全 AABB 变换
- **结论**：
  - `Transform2D` 存储 6 个有限规范 `Double`：`a, b, c, d, e, f`，对应列向量映射 `x' = a*x + c*y + e`、`y' = b*x + d*y + f`（提供 `a()`..`f()` 及平移别名 `tx()`/`ty()`）。
  - 构造与运算：`identity()`、`from_components(a, b, c, d, e, f)`、`translate(dx, dy)`、`translate_vec(Vec2)`、`scale(sx, sy)`、`scale_uniform(s)`、`rotate(radians)`（Y 向下顺时针为正：`a = cos, b = sin, c = -sin, d = cos`）、`skew(angle_x, angle_y)`（`b = tan(angle_y), c = tan(angle_x)`，若角度使 `tan` 非有限则由 `sanitize_finite` 防止 `NaN`/`Inf` 污染；另提供 `skew_factors(kx, ky)` 供直接斜率构造）、`mul(self, other)` / `compose(self, other)`（标准矩阵乘法 `self * other`，满足 `self.mul(other).transform_point(p) == self.transform_point(other.transform_point(p))`）、`around_origin(origin, local)`（`translate(origin) * local * translate(-origin)`）、`is_identity()`、`is_translation_only()`、`determinant()`、`transform_point(Vec2)`、`transform_vector(Vec2)`。
  - 奇异安全求逆 `inverse() -> Transform2D?`：令 `det = a*d - b*c`、`norm_sq = a*a + b*b + c*c + d*d`；当 `!det.is_finite() || !norm_sq.is_finite() || det.abs() <= 1.0e-300 || det.abs() <= 1.0e-12 * norm_sq` 时返回 `None`；否则计算 6 个逆分量并验证全部 `is_finite()`（任一非有限返回 `None`）。
  - `transform_rect_aabb(rect)`：空矩形返回 `Rect::empty()`；`is_translation_only()` 走无乘法误差快路径直接平移；一般情况变换四顶点取极值经 `Rect::from_ltrb` 构造（若结果非有限安全返回 `Rect::empty()`）。
- **理由**：列向量乘法直接契合 Q-04 双矩阵运动学公式 `W_self` / `W_children`；尺度无关条件数判定既允许 `1e-7` 或 `1e7` 的均匀缩放求逆，又可靠拦截奇异与严重病态退化矩阵。
- **证据位置**：`prompt/locus.md` Q-01/Q-04/Q-05/Q-06 需求、`docs/l2-architecture-and-seam-contract.md` 第 2 节。
- **被否替代方案**：仅判断 `det.abs() < 1e-12` 绝对阈值（会错误拒绝合法小缩放矩阵 `scale(1e-7, 1e-7)`，也可能放过 `scale(1e8, 1e-19)` 这类极端病态矩阵）。
- **若错的返工后果**：下游 `world_to_local_point` 在极小缩放或病态错切下产生 `NaN` 或错误命中偏移。

## 4. 风险清单

| 编号 | 不确定的量 | 依赖它的决定 | 消除方式与分支 | 状态 |
|---|---|---|---|---|
| `R-01` | MoonBit 1.0 `Double::round` 在 `native` / `js` / `wasm-gc` 三后端的半值舍入是否一致 | `D-05` | 立项期义务：核查 MoonBit core 源码 `double_round_nonjs.mbt` 与 `double_round_js.mbt`。已核实三后端一致为 round-half-towards-+∞（证据 `evidence/d0/env-and-stdlib.txt`）。 | 已退休 |
| `R-02` | 临时干净克隆目录运行 `scripts/ci.sh` 时 `.deps/delta` 能否无手工干预正确解析 | 验收契约 1–3 | 立项期义务：执行临时 `git clone --no-hardlinks` + `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`。已三后端全绿通过，冷运行 `2789 ms`（证据 `evidence/d0/clean-clone-ci.txt`）。 | 已退休 |
| `R-03` | MoonBit 1.0 `#valtype` 对多 `Double` 字段结构体（4–8 个 `Double`）在 `native`/`js`/`wasm-gc` 三后端与 `#derive(Eq, Hash, Debug)` 的编译支持边界 | `D-03` | 排入 `M-01` 竖切编译并在三后端运行 `bash scripts/ci.sh` 实测；已于 Cycle 1 在三后端独立实测通过 2/4/6/8/12 个 `Double` 及嵌套 `#valtype` + `#derive(Eq, Hash, Debug)`，无需退回非 `#valtype`（证据 `evidence/cycle-1/r03-valtype-probe.txt`、`evidence/cycle-1/acceptance-clean-clone.txt`）。 | 已退休 |
| `R-04` | 下游并行子包 `src/primitive/`（Q-02）、`src/spatial/`（Q-03）及 `src/scene/`（Q-04）所需的 `math` 公开接口是否存在遗漏 | `D-01`..`D-07` | 排入 `M-02`：对照 `prompt/locus.md` Q-02/Q-03/Q-04 逐项编写黑盒下游消费视角测试并核查 `src/math/pkg.generated.mbti`；如有缺失访问器或组合方法在 `M-02` 内补齐。 | 开放（M-02 消除） |

## 5. 验收契约

本任务全部为 **A 类**确定性契约；三份契约共享仓库权威三后端门禁 `bash scripts/ci.sh`（执行前设置 `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH"`，干净克隆时传入 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）。

### 契约 1（对应核心目标 1：`SceneNodeId` & `GenArena[T]`）
- **人口权威来源**：`src/math/` 公开接口 `src/math/pkg.generated.mbti` 全部句柄与容器符号 + `src/math/*_test.mbt` 全量测试集 + `scripts/ci.sh` 扫描的全部 `src/**/moon.pkg` 子包。
- **信任基**：MoonBit 1.0 工具链（`moon 0.1.20261207`）三后端编译器/运行时及仓库既有门禁脚本 `scripts/ci.sh`。
- **未知即失败**：任何测试失败、编译警告、`.mbti` 漂移/未跟踪、未定义行为或范围外文件改动均直接判定失败。
- **残余容忍**：`0`（ABA 误命中、裸构造器暴露、`gen == 0` 分配、编译警告与测试失败容忍度均为 `0`，与 Task 一致）。
- **资格化方式**：黑盒测试包含正向往返与负向拒绝用例（高频分配/删除/复用旧句柄读写均返回 `None`/`false`、`clear()` 后旧句柄失效、负/越界/零代数 `from_u64` 拒绝、`alloc_with` 重入安全），同时核查 `.mbti` 不存在 `(Int32, Int32) -> SceneNodeId` 裸构造器。
- **立项真实切片实测**（基线 `evidence/d0/clean-clone-ci.txt`）：
  - 命令：`DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（于基线干净克隆）
  - 计数：通过 3 后端 × 1 既有测试（共 3 次后端通过），失败 0，未知 0
  - 单位成本：本地热运行 `268 ms`，干净克隆冷运行 `2789 ms`（实际处理 1 个既有子包 × 3 后端）

### 契约 2（对应核心目标 2：零 `NaN` 几何/色彩、空安全 `Rect`、`snap_to_pixel_grid`、`RoundedRect`）
- **人口权威来源**：`src/math/pkg.generated.mbti` 全部几何/色彩/矩形/圆角公开符号 + `src/math/*_test.mbt` 全量测试集 + `scripts/ci.sh` 全子包三后端门禁。
- **信任基**：MoonBit 1.0 三后端编译器/运行时及 `scripts/ci.sh`。
- **未知即失败**：同契约 1。
- **残余容忍**：`0`（`NaN`/`Infinity` 污染、空矩形 `union` 偏移、像素对齐裂缝、圆角切角误判、编译警告与测试失败容忍度均为 `0`，与 Task 一致）。
- **资格化方式**：正向与负向对照测试：输入 `Double::not_a_number` / `infinity` / `neg_infinity` / `-0.0` 验证净化与 `Eq` 自反性；负坐标矩形与空矩形 `union` 单位元；半开边界上边/左边命中而下边/右边拒绝；相邻 `50.5px` 兄弟节点在 `1x`/`2x`/`1.5x` 下对齐边严格相等零裂缝；超限圆角等比缩放与切角内外 `±1e-4` 对照点命中；RGBA8 0..255 全量与预乘 Alpha 往返。
- **立项真实切片实测**：共享基线 `evidence/d0/clean-clone-ci.txt`（通过 3/3 后端，失败 0，未知 0；热运行 `268 ms`，干净克隆冷运行 `2789 ms`）。

### 契约 3（对应核心目标 3：`Transform2D` 与三后端同构交付）
- **人口权威来源**：`src/math/pkg.generated.mbti` 全部 `Transform2D` 公开符号 + `src/math/*_test.mbt` 全量测试集 + `scripts/ci.sh` 全子包三后端门禁 + `git status` / `origin main` 同步状态。
- **信任基**：MoonBit 1.0 三后端编译器/运行时及 `scripts/ci.sh`。
- **未知即失败**：同契约 1。
- **残余容忍**：`0`（奇异求逆返回非 `None` 或产出 `NaN`/`Inf`、`1e7 px` 精度退化、空矩形变换污染、编译警告与测试失败容忍度均为 `0`，与 Task 一致）。
- **资格化方式**：正向与负向对照测试：旋转（顺时针 `+π/2` 将 `(1,0)` 映至 `(0,1)`）+ 非均匀缩放 + 错切 + 平移复合与逆矩阵往返误差 `< 1e-9`；零缩放、秩 1 矩阵、极端病态矩阵求逆严格返回 `None`；`1e7 px` 大坐标平移/缩放/逆变换精度 `< 1e-6`；空矩形经任意矩阵 `transform_rect_aabb` 仍为空矩形。
- **立项真实切片实测**：共享基线 `evidence/d0/clean-clone-ci.txt`（通过 3/3 后端，失败 0，未知 0；热运行 `268 ms`，干净克隆冷运行 `2789 ms`）。

## 6. 圈计划

进度量：`requirements_verified(up)`（范围 `0..8`，统计已经独立验收通过的编号要求 `REQ-01..REQ-08` 数量；不跨口径重算；各里程碑另逐条列出具体完成条件）。

### M-01：竖切——`src/math/` 子包、代数句柄与容器、基础几何/色彩与空安全 `Rect`（状态：`已完成`）
- **可观察结果**：建成独立纯 MoonBit 子包 `src/math/`，完整交付 `SceneNodeId`、`GenArena[T]`、`Vec2`、`Size`、`Edges`、`Color`、`Rect`（含 `snap_to_pixel_grid`）及完整黑盒单测与 `pkg.generated.mbti`，三后端 `bash scripts/ci.sh` 零警告全绿并推送 `origin main`。
- **覆盖的 Task 要求**：`REQ-01`、`REQ-02`、`REQ-03`、`REQ-04`、`REQ-05`（部分 `REQ-08`）。
- **前置里程碑**：无（首个竖切里程碑）。
- **验收命令**：
  - `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（于最后提交的干净克隆）
  - 检查 `git diff fcd0d6e..HEAD --name-only` 仅包含 `src/math/` 与 `docs/locus-math-geometry/`
  - 检查 `src/math/pkg.generated.mbti` 无裸 `(Int32, Int32) -> SceneNodeId` 构造器
- **退休的风险**：`R-03`（`#valtype` + `#derive(Eq, Hash, Debug)` 在三后端的编译边界）。
- **进度量**：`requirements_verified` 从 `0` 推进至 `5`（`REQ-01..REQ-05`）。
- **估算圈数及依据**：`1` 圈（纯内存基础类型与容器约 400–600 行代码加测试，单次完整 `ci.sh` 干净克隆仅 `2.8 s`，一次工作者会话可完成并提交）。
- **量反映不了的完成条件**：
  1. `SceneNodeId` 无公开裸构造器，且 `to_u64`/`from_u64` 对有效句柄与 `none()` 无损往返，非法/负 `index`/`gen == 0` 解包归 `none()`；
  2. `GenArena[T]` 覆盖槽位高频复用与 `clear()` 后旧句柄 ABA 拦截、`gen != 0`、`alloc_with` 重入安全；
  3. `Vec2`/`Size`/`Edges`/`Color`/`Rect` 对 `NaN`/`±Inf`/`-0.0` 构造与运算均无污染；
  4. 空矩形与负坐标 `Rect::union` 严格保持单位元，半开 `contains_point` 与相邻 `50.5px` 兄弟 `snap_to_pixel_grid` 在 `1x`/`2x` 零裂缝闭合；
  5. 检查点已提交并推送至 `origin main`。
- **初始步划分**：
  - **M-01 / Step 1**：创建 `src/math/moon.pkg`、`handle.mbt`、`primitives.mbt`、`rect.mbt`（不含圆角，圆角在 `M-02`）与全面黑盒测试 `handle_test.mbt`、`primitives_test.mbt`、`rect_test.mbt`，运行 `bash scripts/update-mbti.sh` 与 `bash scripts/ci.sh` 三后端全绿，验证并记录 `R-03` 结果，提交并推送 `origin main`。

### M-02：圆角矩形、`Transform2D`、下游消费视角完备性与终态推送（状态：`开放`）
- **可观察结果**：在 `src/math/` 补全 `CornerRadii`、`RoundedRect`（CSS Backgrounds-3 `effective_radii`、四分之一椭圆切角命中、同心 `outset`/`inset`）与 `Transform2D`（全部变换、复合、`around_origin`、快路径、奇异安全 `inverse`、点/向量与空安全 AABB 变换、`1e7 px` 大坐标精度），验证下游 Q-02/Q-03/Q-04 调用接口无缺口，生成并提交最终 `src/math/pkg.generated.mbti`，三后端 `bash scripts/ci.sh` 零警告全绿并推送 `origin main`。
- **覆盖的 Task 要求**：`REQ-06`、`REQ-07`、`REQ-08`（及对 `REQ-01..REQ-05` 零回归）。
- **前置里程碑**：`M-01`。
- **验收命令**：
  - `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（于最后提交的干净克隆）
  - 检查 `git diff fcd0d6e..HEAD --name-only` 仅包含 `src/math/` 与 `docs/locus-math-geometry/`
  - 检查 `git merge-base --is-ancestor HEAD origin/main` 或 `git rev-parse HEAD == git rev-parse origin/main`
- **退休的风险**：`R-04`（下游并行子包接口完备性）。
- **进度量**：`requirements_verified` 从 `5` 推进至 `8`（`REQ-01..REQ-08` 全部确立）。
- **估算圈数及依据**：`1` 圈（圆角几何与 3×2 仿射变换约 400–600 行代码加全面测试，一次工作者会话可完成并提交）。
- **量反映不了的完成条件**：
  1. `CornerRadii`/`RoundedRect` 覆盖相邻圆角超限等比钳制、四分之一椭圆切角内外边界精确命中与同心 `outset`/`inset`（含尖角保真与空矩形安全）；
  2. `Transform2D` 覆盖顺时针弧度旋转、旋转+缩放+错切复合与逆矩阵往返精度、奇异/近奇异/非有限求逆返回 `None` 零 `NaN`、`1e7 px` 大坐标平移缩放精度及空矩形 AABB 不变性；
  3. 黑盒下游消费测试覆盖 Q-02（`Color`/`Edges`/`Size`/`Rect`/`RoundedRect`）、Q-03（`SceneNodeId` 作 `HashMap` 键、`Rect::area`/`perimeter`/`union`/`intersects`）、Q-04（`GenArena::alloc_with`、`to_u64`/`from_u64`、`W_self`/`W_children` 级联与 `local_to_world_rect`）；
  4. `src/math/pkg.generated.mbti` 零漂移，三后端 `bash scripts/ci.sh` 零警告全绿且已推送至 `origin main`。
- **初始步划分**：
  - **M-02 / Step 1**：实现 `CornerRadii`/`RoundedRect`（并入 `rect.mbt` 或独立 `rounded_rect.mbt`）与 `transform.mbt`（`Transform2D`），编写全面黑盒测试与下游消费场景测试，运行 `bash scripts/update-mbti.sh` 与 `bash scripts/ci.sh` 三后端全绿，提交并推送 `origin main`。

## 7. 估算与硬预算

- **预计总圈数 `C`**：`2` 圈（`M-01` 预计 1 圈，`M-02` 预计 1 圈）。
  - **估算假设**：当前仓库为全新首任务，尚无前序任务实测墙钟记录；基于实测干净克隆 `bash scripts/ci.sh` 冷运行仅 `2.8 s`（热运行 `0.27 s`），假设每步工作者墙钟 `3–6 min`、每圈验收者墙钟 `1–3 min`、运行期复评 `0` 次。
  - **下一次核对点**：`M-01` 验收结束时对照实际步耗时与缺陷数复核 `M-02` 估算。
- **硬预算**：
  - 付费验证上限：`0 美元`（来源：Task「价值判断」）；当前已用量：`0 美元`。
  - 人工圈数/时间硬上限：无（`C = 2` 仅作进度参照）。
