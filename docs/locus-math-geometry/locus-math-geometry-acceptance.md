# locus-math-geometry 验收记录

## 未闭合缺陷

无（`M-01` 已于 Cycle 1 在最后提交 `226c6d0` 的干净克隆上独立复验通过并标为 `已完成`，`R-03` 已退休，无实现缺陷或验证缺口）。

## 根因与范围

无（尚无实现缺陷卡片）。

## 下一步要达成的结果

**目标步**：`M-02 / Step 1`（里程碑 `M-02`：圆角矩形、`Transform2D`、下游消费视角完备性与终态推送，对应 `REQ-06`、`REQ-07`、`REQ-08` 及风险 `R-04` 退休，并对 `M-01` 覆盖的 `REQ-01`–`REQ-05` 保持零回归）。

### 要成立的不变量、输入范围与完成条件

1. **四角独立圆角与圆角矩形（`REQ-06`、`D-06`）**：
   - 交付私有字段、派生 `Eq`/`Hash`/`Debug`、全边界净化 `NaN`/`±Infinity`/`-0.0` 的 `CornerRadii` 与 `RoundedRect`。
   - `CornerRadii` 支持四角独立椭圆半径（单角任一轴 `<= 0.0` 或非有限均规范为尖角 `(0.0, 0.0)`），提供零值、等半径、四角标量与四角椭圆构造及四角访问器。
   - `RoundedRect` 持有矩形与圆角：空矩形时 `is_empty() == true` 且 `effective_radii() == CornerRadii::zero()`；非空矩形按 CSS Backgrounds-3 §5.5 在相邻圆角半径之和超过对应边长时计算统一比例因子 `f <= 1.0` 并等比例缩放全部八个半径分量。
   - `contains_point(Vec2) -> Bool` 必须先受外接 `Rect` 半开区间 `[x, x + width) × [y, y + height)` 约束（空矩形恒 `false`），再对落入四个角矩形的点按 `effective_radii()` 精确校验四分之一椭圆边界（切角外侧 `±1e-4` 拒绝，切角内侧 `±1e-4` 接受；矩形中心及非角区按矩形语义命中）。
   - 同心 `outset(Edges)` / `inset(Edges)`：空矩形保持为空；以 `effective_radii()` 为基准执行外扩/内缩；`inset` 各角半径不低于 `0.0`；`outset` 保持原本为 `(0.0, 0.0)` 的尖角仍为尖角，非零圆角随边外扩（负边收缩不低于 `0.0`）。
2. **奇异安全 `Double` 精度 3×2 仿射变换矩阵（`REQ-07`、`D-07`）**：
   - 交付私有字段、派生 `Eq`/`Hash`/`Debug`、全边界净化 `NaN`/`±Infinity`/`-0.0` 的 `Transform2D`（列向量映射 `x' = a*x + c*y + e`、`y' = b*x + d*y + f`）。
   - 支持单位阵、分量构造、平移、缩放（非均匀/均匀）、顺时针弧度旋转（`+π/2` 将 `(1, 0)` 映至 `(0, 1)`）、错切（角度与斜率，非有限安全净化）、复合乘法 `mul`/`compose`（满足 `self.mul(other).transform_point(p) == self.transform_point(other.transform_point(p))`）、绕任意锚点变换 `around_origin(origin, local)`、快路径判定 `is_identity` / `is_translation_only`、行列式 `determinant`、点变换 `transform_point` 与线性向量变换 `transform_vector`。
   - 奇异安全求逆 `inverse() -> Transform2D?`：行列式非有限、接近 `0` 或相对尺度极端病态（如零缩放、秩 1 矩阵、极端条件数退化或逆分量溢出非有限）时严格返回 `None`，严禁产出 `NaN`/`Infinity`；合法微小均匀缩放（如 `scale(1e-7, 1e-7)`）与旋转+非均匀缩放+错切+平移复合矩阵求逆须成功，且正逆往返误差 `< 1e-9`。
   - `transform_rect_aabb(Rect) -> Rect`：空矩形经任意矩阵变换仍严格返回 `Rect::empty()`；纯平移走无额外乘法误差快路径；一般仿射变换对四顶点求最小包围盒，溢出非有限时安全归约为 `Rect::empty()`。
   - `1e7 px` 大坐标平移/缩放/旋转/求逆往返误差 `< 1e-6`，精度不退化。
3. **下游消费视角完备性（`R-04` 退休）与边界/门禁交付（`REQ-08`）**：
   - 补充黑盒下游消费场景测试，覆盖 Q-02（`Color`/`Edges`/`Size`/`Rect`/`RoundedRect`）、Q-03（`SceneNodeId` 作 `Map` 键、`Rect::area`/`perimeter`/`union`/`intersects`）、Q-04（`GenArena::alloc_with`、`to_u64`/`from_u64`、`W_self`/`W_children` 双矩阵级联与 `transform_rect_aabb`），核查 `src/math/pkg.generated.mbti` 无接口缺口并记录 `R-04` 核查证据至 `docs/locus-math-geometry/evidence/cycle-2/`。
   - 严守范围边界：`src/math/moon.pkg` 保持零内部包依赖、零 `@delta` 依赖、零 `extern`；`git diff fcd0d6e..HEAD --name-only` 仅包含 `src/math/` 与 `docs/locus-math-geometry/`（不动根包 `src/moon.pkg`、`src/locus.mbt` 及 `.deps/delta`）。
   - 通过 `bash scripts/update-mbti.sh` 更新并跟踪最终 `src/math/pkg.generated.mbti`，运行 `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部通过且零警告；检查点提交并推送 `origin main`，在 `M-02` 全部条件满足时标 `待审`。

### 下一圈（Cycle 2）可二元判定的预期与预计投入

1. **推进预期 1（`REQ-06`–`REQ-08` 交付与 `R-04` 退休）**：`src/math/` 交付 `CornerRadii`、`RoundedRect`、`Transform2D`、覆盖正负向边界与 Q-02/Q-03/Q-04 下游消费视角的黑盒测试及更新后的 `pkg.generated.mbti`，`evidence/cycle-2/` 存有 `ci.sh` 与 `R-04` 核查证据，`M-02` 标为 `待审`。
2. **门禁预期 2（干净克隆三后端全绿与终态边界纯净）**：在最后一次提交的干净克隆上运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 100% 通过、零警告、`.mbti` 零漂移；`git diff fcd0d6e..HEAD --name-only` 仅包含 `src/math/` 与 `docs/locus-math-geometry/`；`git rev-parse HEAD == git rev-parse origin/main`；`.deps/delta` 零改动。
3. **预计投入**：工作者墙钟 `3–6 min`，验收者墙钟 `1–3 min`（总计约 `4–9 min`，对应计划 `C = 2` 按期收敛）。

## 门禁

- **当前应红（待建）**：`CornerRadii`、`RoundedRect`、`Transform2D` 及 `REQ-06`–`REQ-08` 对应黑盒与下游消费测试尚未实现。
- **本步完成应绿**：
  - `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（于最后提交的干净克隆，`native` / `js` / `wasm-gc` 三后端零警告全绿）
  - `git diff fcd0d6e..HEAD --name-only` 仅含 `src/math/` 与 `docs/locus-math-geometry/`
  - `src/math/pkg.generated.mbti` 无裸 `(Int32, Int32) -> SceneNodeId` 构造器，且完整暴露 `REQ-02`–`REQ-07` 公开接口
  - `git rev-parse HEAD` 与 `origin/main` 同步
- **不得退化**：根包 `src/` 既有测试与 `M-01`（`REQ-01`–`REQ-05`）全部测试保持 100% 通过；只读上游 `.deps/delta` 零改动。

## 工作者提案

- **本步做了什么**（代码检查点提交 `16ae546ae04fa58449aa36cb74357324a261c64b`）：
  1. 在 `src/math/rect.mbt` 新增 `#valtype` + `#derive(Eq, Hash, Debug)` 私有字段类型 `CornerRadii` 与 `RoundedRect`（覆盖 `REQ-06`、`D-06`）：单角任一轴 `<= 0.0` 或非有限规范化为尖角 `(0.0, 0.0)`；空矩形规范化为 `RoundedRect::empty()` 且 `effective_radii() == CornerRadii::zero()`；实现 CSS Backgrounds-3 §5.5 等比缩放 `effective_radii()`（含超大 `1e308` 半径防和溢出）、半开外接框叠加四分之一椭圆不等式的精确 `contains_point(Vec2)`，以及以 `effective_radii()` 为基准且保持尖角不变的同心 `outset(Edges)` / `inset(Edges)` / `inflate` / `translate`。
  2. 新建 `src/math/transform.mbt` 实现 `#valtype` + `#derive(Eq, Hash, Debug)` 私有字段 3×2 `Double` 精度仿射变换矩阵 `Transform2D`（覆盖 `REQ-07`、`D-07`）：包含 `identity`、`from_components`、`translate`、`translate_vec`、`scale`、`scale_uniform`、`rotate`（Y 向下顺时针弧度为正）、`skew`、`skew_factors`、列向量复合 `mul`/`compose`/`Mul`、防大坐标抵消的 `around_origin`、`is_identity`/`is_translation_only` 快路径、`determinant`、尺度无关条件数保护的奇异安全 `inverse() -> Transform2D?`、`transform_point`、`transform_vector` 与空安全/溢出安全 `transform_rect_aabb`。
  3. 编写三组黑盒单测：`src/math/rounded_rect_test.mbt`、`src/math/transform_test.mbt` 与面向 `R-04` 退休的 `src/math/downstream_test.mbt`（覆盖 Q-02 `src/primitive/`、Q-03 `src/spatial/`、Q-04 `src/scene/` 双矩阵运动学与 `user_tag` ABA、Q-05 圆角滚动裁剪命中、Q-06 像素对齐与二进制字段提取）。
  4. 执行 `bash scripts/update-mbti.sh` 更新并跟踪最终 `src/math/pkg.generated.mbti`，运行 `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 `29/29` 全部通过且零警告；在临时副本上完成 3 项负向变异自查（分别破坏圆角切角判定、旋转顺时针符号与求逆条件数门控，均被测试拦截，还原后全绿）；将 `M-02` 标为 `待审` 并推送 `origin main`。
- **实际投入**：约 `5 min`（与预计 `3–6 min` 一致）。
- **对照预期的完成情况**：
  1. 推进预期 1（`REQ-06`–`REQ-08` 交付与 `R-04` 退休）：已完成 `CornerRadii`、`RoundedRect`、`Transform2D`、黑盒与下游消费测试及 `.mbti` 更新，证据落盘于 `docs/locus-math-geometry/evidence/cycle-2/{ci.txt,boundary-and-mbti-check.txt,r04-downstream-audit.txt}`，`M-02` 已标为 `待审`。
  2. 门禁预期 2（三后端全绿与边界纯净）：本地 `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端均 `29/29 passed, 0 failed` 零警告，`.mbti` 零漂移且无裸 `SceneNodeId` 构造器，`git diff fcd0d6e..HEAD --name-only` 仅含 `src/math/` 与 `docs/locus-math-geometry/`，`.deps/delta` 零改动，提交将推送至 `origin main`；留待 Cycle 2 验收者在干净克隆上独立判定。
- **进度量的本步值及来源**：待验收者独立判定；工作者自测 `REQ-01`–`REQ-08` 全部 8 项均具备对应实现与通过证据（来源：`docs/locus-math-geometry/evidence/cycle-2/ci.txt`、`boundary-and-mbti-check.txt`、`r04-downstream-audit.txt`）。
- **下一步提案及理由**：请 Cycle 2 验收者在最后提交的干净克隆上执行 `M-02` 及全任务终态独立核验（三后端 `bash scripts/ci.sh`、边界与 `.mbti` 核查、`R-04` 下游接口完备性复核、`HEAD == origin/main` 同步检查）。若全部通过且无阻塞缺陷，可将 `M-02` 标为 `已完成`、`R-04` 标为 `已退休`、`requirements_verified` 推进至 `8`，并按验收者段第 10 条给出 `已完成` 终态结论。
- **复评或换量提案**：无。
- **向主 agent 提过的问题及得到的回答**：无（设计 `D-01`–`D-07` 与 `M-02` 验收口径完整明确，无未决歧义）。
