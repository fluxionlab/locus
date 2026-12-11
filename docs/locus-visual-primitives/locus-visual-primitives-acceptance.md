# locus-visual-primitives 验收记录

## 未闭合缺陷

### 缺陷卡片 `C1-D01`（实现缺陷 · 阻塞）

- **现象**：`VectorPath::contains_stroke` 对近 180° 折返或近直微弯的 `Bevel` / `Miter` 转角（包括 `1e7 px` 大坐标配常规 `10.0 px` 线宽、常规坐标配微小线宽 `1e-4 px`、以及 `1e7 px` 近直微弯），对距离路径 `500,000 px` 外的远端查询点错误返回 `true`（严重违背描边几何有界性与 `contains_stroke(pt) => stroke_bounds().contains_point(pt)` 不变量）。
- **阻塞判断**：**阻塞（范围内）**。
- **当前失败证据**：`docs/locus-visual-primitives/evidence/cycle-1/verifier-c1.txt`（在提交 `66d4a33` 干净克隆上，`native` / `js` / `wasm-gc` 三后端均 100% 复现以下 3 个失败用例）：
  1. `ADV-1b`：`[MoveTo(1e7, 0), LineTo(1e7 + 100, 0), LineTo(1e7, 1e-8)]`，`width = 10.0`（`Bevel` 与 `Miter(miter_limit=4.0)`），查询 `(1e7 + 100, 500000.0)` 均返回 `true`（预期 `false`）。
  2. `ADV-2`：`[MoveTo(0, 0), LineTo(1000, 0), LineTo(0, 1e-8)]`，`width = 1e-4`（`Bevel`），查询 `(1000, 500000.0)` 返回 `true`（预期 `false`）。
  3. `ADV-7`：`[MoveTo(1e7 - 1000, 0), LineTo(1e7, 0), LineTo(1e7 + 1000, 2e-3)]`，`width = 2e-4`（`Miter`），查询 `(1e7, -500000.0)` 返回 `true`（预期 `false`）。

## 根因与范围

### `C1-D01` 根因分析与普查

- **根因机制与模块**：`其它`（理由：数值几何退化未处理——绝对坐标加法浮点舍入抵消叠加共线退化三角形零面积未判，默认词表其余机制均不贴切）· `src/primitive`（`src/primitive/path.mbt` L990–L1006 `point_in_triangle_xy` 与 L1033–L1089 `hit_join`）。
  - 在 `hit_join` 中先以绝对坐标计算 `o1x = vx + r * n_in_x`、`o2x = vx + r * n_out_x`、`mx = vx + scale * (n_in_x + n_out_x)`，当坐标量级较大（如 `1e7 px`）或偏移量相对 `vx`/`vy` 低于半个 ULP 时，`O1`/`O2`/`M` 在 IEEE-754 中被舍入到与 `V` 完全共线或重合；随后 `point_in_triangle_xy` 仅判定 `!(has_neg && has_pos)` 而未排除零面积/共线退化三角形且缺乏空间范围界定，导致共线三顶点对应的整条无限直线上任意远端点均满足 `c1 = c2 = c3 = 0.0` 而返回 `true`。
- **能否在任务基线上复现**：不能（基线提交 `64fb801` 尚无 `src/primitive/` 子包）。
- **逃逸证明**：在修复前提交 `66d4a33` 的干净克隆上完整执行工作者验收命令 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（耗时 `1940 ms`），`native` / `js` / `wasm-gc` 三后端既有 `46/46` 测试全部通过、零警告；逃逸原因为**没有相关测试**（`path_test.mbt` 仅在原点附近测试了精确 180° 折返 `turn == 0.0` 与常规角度转角，未覆盖 `1e7 px` 大坐标近折返、小线宽近折返、近直微弯以及远端查询点负例）。
- **逃逸类别**：**B 用例不足**（验证门禁 `scripts/ci.sh` 工作正常，缺少近退化转角 × 坐标尺度/线宽 × 远端负例测试维度）。
- **同类普查**：已普查 `src/primitive/` 全部几何命中实现：
  - `point_in_triangle_xy` 全仓共 4 处调用，全部位于 `hit_join`（`path.mbt` L1070、L1078、L1079、L1082），均受同一根因影响，须一次根除；
  - `contains_fill`（L849–L901）已使用相对差值并具备原始包络 AABB 预剔除，不受影响；
  - `contains_centered_stroke` 线段体（L1143–L1152）与 `hit_cap`（L1009–L1030）均使用相对端点坐标且具有双向有限区间/半径上界约束，不受影响。
- **复现判断**：首次出现（`M-01` 此前无既有缺陷卡片，无同「机制·模块」复现）。
- **阻塞判断依据**（概念 8）：(1) 直接破坏核心目标 2、`REQ-06`（描边转角与折返精确命中，残余容忍 `0`）以及风险 `R-03`（`1e7 px` 大坐标与斜接退化三后端一致性）；(2) 由本任务 `M-01 / Step 1` 新建代码 `src/primitive/path.mbt` 引入；因此必须阻塞 `M-01` 并将其状态恢复为 `开放`。

## 下一步要达成的结果

**当前目标步**：`M-01 / Step 1（续）`（修复阻塞缺陷 `C1-D01`，闭合 `REQ-06` 与风险 `R-03`，重新提交 `M-01` 供独立验收）。

> 注：`REQ-01`–`REQ-05` 经 Cycle 1 干净克隆独立核验均已通过（进度量 `5`）；本步不重做已接受部分，仅闭合 `C1-D01` 及 `REQ-06` / `R-03`。

### 要成立的不变量与输入范围

1. **描边转角命中严格有界且无共线退化误报（`REQ-06`、`R-03`、`C1-D01`）**：
   - 对任意有限路径顶点（含 `0` 附近、`1e3 px` 常规坐标与 `1e7 px` 极端大坐标）、任意有限正线宽（含 `1e-4 px` 细线与 `10–20 px` 常规线宽）、任意转角（精确 180° 折返、近 180° 极小夹角折返 `turn ~ 1e-11..1e-8`、近 0° 微弯 `dot ~ 1 - 1e-11`、常规锐角/直角/钝角）以及全部三种 `StrokeJoin`（`Miter`、`Round`、`Bevel`）与全部三种 `StrokeAlignment`（`Center`、`Inside`、`Outside`）：
     - 转角命中判定必须在距离转角顶点不超过该转角理论最大半径（`Bevel`/`Round` 为 `r`，未超限 `Miter` 为 `r * miter_limit`，超限退化 `Miter` 为 `r`）的范围之外恒返回 `false`；
     - 退化/共线或浮点舍入后零面积的转角几何绝不得对所在无限直线上的远端点返回 `true`；
     - 任意点满足 `path.contains_stroke(pt, stroke) == true` 时，必须同时落入 `path.stroke_bounds(stroke)`（无远端幽灵命中）；
     - 常规非退化转角在 `0` 附近与 `1e7 px` 大坐标平移下保持一致的正负向命中精度（不因绝对坐标精度损失而退化）。
2. **既有不变量零退化（`REQ-01`–`REQ-06`）**：
   - `handle.mbt`、`paint.mbt`、`path.mbt` 全部既有公开 API 契约、无 `NaN` 规范化、防别名变异、解析极值紧致包围盒、绕数填充与三种 Cap/Join/Alignment 语义保持 100% 成立；
   - 改动范围严格限于 `src/primitive/` 与 `docs/locus-visual-primitives/`，零 `extern` FFI，`.mbti` 零漂移，`.deps/delta` 零改动。

### 判定标准与完成条件

- 在 `src/primitive/path_test.mbt` 中补充可复现 `C1-D01` 全部形态的回归与对抗单测（至少覆盖：`ADV-1b` `1e7 px` 常规线宽近 180° 折返 `Bevel`/`Miter` 退化、`ADV-2` 常规坐标极细线宽近 180° 折返、`ADV-7` `1e7 px` 近直微弯 `Miter`/`Bevel`、大坐标 `1e7 px` 正常 90°/锐角 `Miter`/`Bevel` 正负向命中，以及远端负例与 `stroke_bounds` 包容断言）。
- 修复后在 `native` / `js` / `wasm-gc` 三后端全量通过 `bash scripts/ci.sh`（零警告、`.mbti` 零漂移），证据落盘 `docs/locus-visual-primitives/evidence/cycle-2/`。
- 自查通过后提交新检查点并推送至 `origin locus-visual-primitives`，更新 `M-01` 状态为 `待审`，并在本文件末尾更新「工作者提案」。

### Cycle 2 可二元判定预期与预计投入

1. **推进预期**：修复 `C1-D01` 并在 `src/primitive/path_test.mbt` 纳入 `ADV-1b`/`ADV-2`/`ADV-7` 及 `1e7 px` 正常转角全部正负向回归单测，推送新检查点至 `origin locus-visual-primitives`，落盘 `evidence/cycle-2/` 证据并将 `M-01` 重新标为 `待审`。
2. **门禁预期**：在最后提交的干净克隆上执行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 100% 全绿零警告、`.mbti` 零漂移、改动严格限于 `src/primitive/` 与 `docs/locus-visual-primitives/`、源码零 `extern`、分支已推送至 `origin locus-visual-primitives` 且 `.deps/delta` 零改动。
3. **预计投入**：工作者续用修复 `2–3 min`，验收者复验 `2–3 min`。

## 门禁

- **当前应红**：`C1-D01` 复现用例（`ADV-1b`、`ADV-2`、`ADV-7` 在 `native` / `js` / `wasm-gc` 三后端均失败：`contains_stroke` 对 500,000 px 远端点误报 `true`）。
- **完成应绿**：
  - `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（干净克隆三后端全绿、零警告、`.mbti` 零漂移，含 `C1-D01` 全部回归用例）
  - `git diff 64fb8016dd29805a6f498f6b0311e0b2dc5ebb68..HEAD --name-only`（仅含 `src/primitive/` 与 `docs/locus-visual-primitives/`）
  - `src/primitive/moon.pkg` 仅依赖 `fluxionlab/locus/math` 与标准库，源码零 `extern "js"` / `extern "C"`
  - 新检查点提交已推送至 `origin locus-visual-primitives`
- **不得退化**：`src/math/` 与根包 `src/` 既有 `29/29` 测试、`src/primitive/` 既有 `17/17` 测试及 `.deps/delta` 只读不变式保持 100% 通过。

## 工作者提案

- **检查点提交**：`2634a8f5f26a7a7bf1bb3ee12487f1f5c9ca2655`（`fix(primitive): use vertex-local bounded join hit-testing to close C1-D01`，已连同记录提交一并推送至 `origin locus-visual-primitives`）。
- **本步做了什么**：
  1. 先在 `src/primitive/path_test.mbt` 新增 `C1-D01` 回归用例复现 `ADV-1b`、`ADV-2`、`ADV-7` 失败（修复前 `native` 实测复现 `ADV-1b` 失败：`true` is not false）。
  2. 彻底根除 `src/primitive/path.mbt` 中基于绝对坐标加法的 `point_in_triangle_xy` 与 `hit_join` 退化漏洞：
     - 移除 `point_in_triangle_xy`（全仓 4 处调用均在 `hit_join`，已一次清理）；
     - 重写 `hit_join` 全程在顶点局部相对坐标 `Q = (px - vx, py - vy)` 下计算，零绝对坐标 ULP 舍入抵消；
     - 增加严格理论最大半径预守卫（`Round`/`Bevel`/超限退化 `Miter` 为 `r`，未超限 `Miter` 为 `r * miter_limit`），超出半径立即返回 `false`；
     - 在外法向正交基底 `Q = a * n_in + b * n_out`（其中 `det(n_in, n_out) == turn`，`|det| <= 1e-12` 拒绝零面积退化）上直接执行精确解析判定：有效 `Miter` 判定精确凸风筝 `a >= 0 && b >= 0 && Q·n_in <= r && Q·n_out <= r`，`Bevel` 与超限退化 `Miter` 判定精确凸三角形 `a >= 0 && b >= 0 && a + b <= r`。
  3. 补充两组回归与对抗单测：
     - `C1-D01 regression`：覆盖 `ADV-1b`、`ADV-2`、`ADV-7` 远端与近端边界、`1e7 px` 正常 90° 与锐角 `Miter`/`Round`/`Bevel` 正负向精度、闭路径 `Center`/`Inside`/`Outside` 对齐与 `stroke_bounds` 包容断言；
     - `C1-D01 adversarial sweep`：跨 `0`/`1e3`/`1e7` 坐标尺度 × 5 组正负微角（CW/CCW 近 180° 折返与近 0° 微弯）× 3 类路径（开放折返、闭合折返、微弯）× 2 档线宽（`1e-4`/`10.0`）× 3 种 Join × 3 种 Alignment × 11 远近探针（共 8,910 组断言），全量验证远端恒 `false` 且 `contains_stroke == true` 时必落入非空 `stroke_bounds` 闭区间。
  4. 执行 `bash scripts/update-mbti.sh`（`.mbti` 零变更）与 `bash scripts/ci.sh`，`native` / `js` / `wasm-gc` 三后端全部 `48/48 passed, 0 failed`，零警告、源码零 `extern`、`.deps/delta` 零改动，已将 `M-01` 重新标为 `待审`。
- **实际投入**：活动墙钟约 `3 min`（预计 `2–3 min`）。
- **对照预期的完成情况**：
  1. 推进预期：已修复 `C1-D01`，在 `src/primitive/path_test.mbt` 完整纳入 `ADV-1b`/`ADV-2`/`ADV-7`、`1e7 px` 正常转角及 8,910 探针对抗扫测，落盘 `evidence/cycle-2/{ci.txt,self-check.txt}`，推送新检查点至 `origin locus-visual-primitives` 并将 `M-01` 标为 `待审`。
  2. 门禁预期：`bash scripts/ci.sh` 在三后端 48/48 全绿零警告、格式化与 `.mbti` 零漂移、改动严格限于 `src/primitive/` 与 `docs/locus-visual-primitives/`、源码零 `extern`、分支已推送至 `origin locus-visual-primitives` 且 `.deps/delta` 零改动。
- **进度量的本步值及来源**：建议值 `6`（`REQ-01`–`REQ-05` 于 Cycle 1 已验收，`REQ-06` 与 `R-03` 已闭合 `C1-D01` 并经三后端 48/48 全绿实测，待验收者于干净克隆独立复验并确认）。
- **下一步提案及理由**：若验收者复验闭合 `C1-D01`、通过 `M-01` 并退休 `R-03`，推进至 `M-02 / Step 1`（实现 `src/primitive/visual.mbt` 及 `visual_test.mbt`/`downstream_test.mbt`，合并 `origin/main` 并经 PR + CI 合入 `main`）。
- **复评或换量提案**：无。
- **向主 agent 提过的问题及得到的回答**：无。
