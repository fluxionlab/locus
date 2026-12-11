# locus-visual-primitives 验收记录

## 未闭合缺陷

无（首次立项已于 `d1` 独立评审通过，尚未进入实现圈次）。

## 根因与范围

无（尚无实现缺陷卡片）。

## 下一步要达成的结果

**当前目标步**：`M-01 / Step 1`（对应设计文档 `M-01` 竖切里程碑，覆盖 `REQ-01`–`REQ-06` 与核心目标 1、2，退休风险 `R-03`）。

### 要成立的不变量与输入范围

1. **包结构与隔离边界（`REQ-01`）**：
   - 仅新建/修改 `src/primitive/`（包 `fluxionlab/locus/primitive`）与 `docs/locus-visual-primitives/`；严禁改动 `src/math/`、`src/moon.pkg`、`src/locus.mbt`、`.deps/delta` 或队列文档。
   - `src/primitive/moon.pkg` 仅依赖 `fluxionlab/locus/math` 及 MoonBit 标准库，100% 纯 MoonBit（零 `extern "js"` / `extern "C"`）；`src/primitive/pkg.generated.mbti` 由 `bash scripts/update-mbti.sh` 生成且零漂移。
2. **外部资源句柄（`REQ-02`）**：
   - `ShapedTextId` 与 `ImageId` 为 `#valtype` 单私有字段结构体并派生 `Eq`、`Hash`、`Debug`；`none()` 返回 `0`，`from_raw(Int32)` 将全部 `<= 0`（含 `0`、`-1`、`-2147483648`）归一化为 `none()`，`to_raw()`、`is_valid()`、`is_none()` 满足规范态一致性，包外不可绕过构造器伪造非法状态。
3. **无 `NaN` 材质画刷与阴影代数（`REQ-03`）**：
   - 交付 `GradientStop`、`LinearGradient`、`RadialGradient`、`Paint`、`BlendMode`、`StrokeCap`、`StrokeJoin`、`StrokeAlignment`、`StrokeStyle`、`BoxShadow`；全部派生 `Eq` 类型对 `NaN`/`±Infinity`/`-0.0`/负半径/非法 `miter_limit < 1.0` 完成构造期规范化；数组入参与返回值执行防御性拷贝防止外部别名变异破坏 `Eq`/`Hash` 不变式；`BoxShadow::outset_edges` 按 `src/math/Edges::new(top, right, bottom, left)` 顺时针序返回精确外扩，`BoxShadow::local_bounds` 正确处理 `inset`、透明阴影与负 `spread` 归零。
4. **矢量路径细分与解析极值紧致包围盒（`REQ-04`）**：
   - 交付 `PathCommand`、`FillRule`、`VectorPath`（及配套构造器）；自适应 De Casteljau 细分使用紧致平坦度阈值 `(4.0 * eff_tol)^2`、尺度自适应容差与最大深度保护，在 `1e7 px` 极端大坐标、闭合曲线、S 形拐点与重合/退化控制点上均确定性终止且输出有限坐标。
   - `VectorPath::bounds()` 通过二次/三次贝塞尔解析极值计算精确局部包围盒（严格紧于外凸控制点包络，无面积/1D 路径返回 `Rect::empty()`）；内部保留原始坐标范围以支撑 `stroke_bounds` 对 1D 轴对齐描边线段输出非空精确包围盒。
5. **精确几何填充与描边命中（`REQ-05`、`REQ-06`）**：
   - `contains_fill` 准确区分 `NonZero` 与 `EvenOdd`（覆盖凹多边形、自交五角星、同向/反向带孔圆环、多子路径、曲线段以及射线精确穿过水平边与顶点时的不重不漏判定，非有限点返回 `false`）。
   - `contains_stroke` 准确覆盖线宽、`Butt`/`Round`/`Square` 三种 Cap、`Miter`/`Round`/`Bevel` 三种 Join、斜接超限（`1 / sin(theta / 2) > miter_limit`）与 180° 折返退化为 `Bevel`，以及 `Center`/`Inside`/`Outside` 对齐语义（纯开放路径回退 `Center`）。

### 判定标准与完成条件

- `src/primitive/` 内黑盒测试（`handle_test.mbt`、`paint_test.mbt`、`path_test.mbt`）全量覆盖上述正负向与 `R-03` 极端边界场景，并在 `native` / `js` / `wasm-gc` 三后端全部通过、零警告。
- 运行 `bash scripts/ci.sh` 全部 6 步门禁通过，证据输出落盘 `docs/locus-visual-primitives/evidence/cycle-1/`。
- 完成自查后提交检查点并推送至 `origin locus-visual-primitives`，更新 `M-01` 状态为 `待审`，并在本文件末尾写明「工作者提案」。

### Cycle 1 可二元判定预期与预计投入

1. **推进预期**：`M-01 / Step 1` 在 `src/primitive/` 交付 `handle`、`paint`、`path` 源码与黑盒单测、`pkg.generated.mbti` 及 `evidence/cycle-1/` 实测证据，覆盖 `REQ-01`–`REQ-06` 与 `R-03` 全部极端边界场景，并将 `M-01` 标为 `待审`。
2. **门禁预期**：在最后一次提交的干净克隆上运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 100% 通过且零警告、`moon fmt --check` 与 `.mbti` 零漂移、`git diff 64fb8016dd29805a6f498f6b0311e0b2dc5ebb68..HEAD --name-only` 仅含 `src/primitive/` 与 `docs/locus-visual-primitives/`、源码零 `extern`、分支检查点已推送至 `origin locus-visual-primitives` 且 `.deps/delta` 零改动。
3. **预计投入**：工作者 `5–7 min`，验收者 `2.5–3.5 min`（依据 Q-01 实测单位成本与 `d0` 干净克隆 `ci.sh` 冷跑 `1.86 s`）。

## 门禁

- **当前应红**：`src/primitive/` 尚未创建（`REQ-01`–`REQ-06` 对应黑盒测试待实现）。
- **完成应绿**：
  - `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（干净克隆三后端全绿、零警告、`.mbti` 零漂移）
  - `git diff 64fb8016dd29805a6f498f6b0311e0b2dc5ebb68..HEAD --name-only`（仅含 `src/primitive/` 与 `docs/locus-visual-primitives/`）
  - `src/primitive/moon.pkg` 仅依赖 `fluxionlab/locus/math` 与标准库，源码零 `extern "js"` / `extern "C"`
  - 检查点提交已推送至 `origin locus-visual-primitives`
- **不得退化**：`src/math/` 与根包 `src/` 既有 `29/29` 三后端测试及 `.deps/delta` 只读不变式保持 100% 通过。

## 工作者提案

- **检查点提交**：`d5e714164f0afb7c9d3fb811a6833c655ba14e80`（`feat(primitive): implement M-01 handles, paint/shadow algebra, and vector path geometry`，已连同记录提交一并推送至 `origin locus-visual-primitives`）。
- **本步做了什么**：
  1. 新建独立子包 `src/primitive/`（`fluxionlab/locus/primitive`），`src/primitive/moon.pkg` 运行期仅依赖 `"fluxionlab/locus/math" @math`（测试依赖 `debug`/`double`/`math`），100% 纯 MoonBit（源码零 `extern` FFI），并通过 `bash scripts/update-mbti.sh` 生成 `src/primitive/pkg.generated.mbti`（`REQ-01`）。
  2. 实现 `src/primitive/handle.mbt`：交付 `#valtype` `#derive(Eq, Hash, Debug)` 私有单字段句柄 `ShapedTextId` 与 `ImageId`，实现 `none()`、`from_raw(Int32)`（全部 `<= 0` 归一化为 `0`）、`to_raw()`、`is_valid()`、`is_none()`（`REQ-02`）。
  3. 实现 `src/primitive/paint.mbt`：交付结构级无 `NaN` 与防御性数组拷贝的 `GradientStop`、`LinearGradient`、`RadialGradient`、`Paint`、`BlendMode`、`StrokeCap`、`StrokeJoin`、`StrokeAlignment`、`StrokeStyle`（含 `box_outset` / `effective_path_outset`）及 `BoxShadow`（含 `blur_extent = 3.0 * blur_radius`、顺时针 `(top, right, bottom, left)` `outset_edges` 与精确处理 `inset`/透明/负 `spread` 归零的 `local_bounds`）（`REQ-03`）。
  4. 实现 `src/primitive/path.mbt`：交付 `PathCommand`、`FillRule`、`FlattenedSubpath`、`VectorPath` 与 `VectorPathBuilder`；实现差分形式防大坐标抵消的自适应 De Casteljau 曲率细分（平坦度阈值 `(4.0 * eff_tol)^2`、尺度自适应容差 `max(tol, scale * 1e-9)`、深度上限 16）、解析二次/三次贝塞尔极值紧致包围盒 `bounds()`（含 `a == 0` 线性退化与 Citardauq 稳定求根）、无除法半开 `+X` 射线整数绕数 `contains_fill`、完整覆盖 `Butt`/`Round`/`Square` Cap、`Miter`/`Round`/`Bevel` Join、斜接超限与 180° 折返退化及 `Center`/`Inside`/`Outside` 对齐语义的 `contains_stroke`，以及保留 1D 轴对齐描边线段与斜接尖点精确非空范围的 `stroke_bounds`（`REQ-04`–`REQ-06`、`R-03`）。
  5. 编写黑盒测试 `src/primitive/handle_test.mbt`、`src/primitive/paint_test.mbt`、`src/primitive/path_test.mbt`（共 17 个单测，覆盖全部正负向边界与 `R-03` 极端场景及额外对抗用例：闭合接缝重复点、精确 `sqrt(2)` 斜接阈值、45° 对角 `Square` Cap、曲线描边三对齐、`Close` 后延续子路径），执行 `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 46/46 通过且零警告、`.mbti` 零漂移、`.deps/delta` 零改动，已将 `M-01` 标为 `待审`。
- **实际投入**：活动墙钟约 `5 min`（预计 `5–7 min`）。
- **对照预期的完成情况**：
  1. 推进预期：已完整交付 `src/primitive/{moon.pkg,handle.mbt,paint.mbt,path.mbt,handle_test.mbt,paint_test.mbt,path_test.mbt,pkg.generated.mbti}` 与 `evidence/cycle-1/{ci.txt,self-check.txt}`，覆盖 `REQ-01`–`REQ-06` 与 `R-03` 全部极端边界场景并标 `M-01` 为 `待审`。
  2. 门禁预期：`bash scripts/ci.sh` 在三后端 46/46 全绿零警告、格式化与 `.mbti` 零漂移、改动严格限于 `src/primitive/` 与 `docs/locus-visual-primitives/`、源码零 `extern`、分支已推送至 `origin locus-visual-primitives` 且 `.deps/delta` 零改动。
- **进度量的本步值及来源**：建议值 `6`（`REQ-01`–`REQ-06` 均已由 `handle_test.mbt`/`paint_test.mbt`/`path_test.mbt` 与 `bash scripts/ci.sh` 三后端全绿实测覆盖，待验收者于干净克隆独立复验并记录）。
- **下一步提案及理由**：若验收者独立核验通过 `M-01` 并退休 `R-03`，推进至 `M-02 / Step 1`（在 `src/primitive/visual.mbt` 交付 `ClipShape`/`PointerEvents`/`VisualKind`/`NodeVisual` 及 `visual_outset`/`local_ink_bounds`，编写 `visual_test.mbt` 与 `downstream_test.mbt`，合并 `origin/main` 并经 PR + CI 合入 `main`）。
- **复评或换量提案**：无（现有设计决定、进度量 `requirements_verified(up)` 与估算 `C = 2` 均准确有效）。
- **向主 agent 提过的问题及得到的回答**：无。
