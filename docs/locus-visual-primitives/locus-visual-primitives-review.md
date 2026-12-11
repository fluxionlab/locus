# 设计评审账本

跨轮追加，不覆盖。类别：blocking（阻塞）、note（注意事项）、out-of-scope（范围外）。状态：open、closed、rebutted、note。

| id | 轮次 | 类别 | 攻击对象 | 后果或内容 | 状态 | 处置说明 |
|---|---|---|---|---|---|---|
| L-01 | d0 | blocking | D-04 | BoxShadow::outset_edges 公式把 (left, top, right, bottom) 顺序错填进 src/math Edges::new(top, right, bottom, left)（见 src/math/primitives.mbt L336-L341）。以 offset=(10,20), e=0 为例会算出 top=0,right=0,bottom=10,left=20，导致右/底分别漏算 10px，直接违反核心目标 3、REQ-09 与阴影墨水外扩 0 漏算约束；应按 (top, right, bottom, left) 写为 Edges::new(max(0,e-oy), max(0,e+ox), max(0,e+oy), max(0,e-ox))。 | closed | d1: 已修订 D-04：BoxShadow::outset_edges 改为严格按 src/math/Edges::new(top, right, bottom, left) 参数序构造，并在 evidence/d1/math-verification.txt 验算反例 |
| L-02 | d0 | blocking | D-06 | 三次贝塞尔解析极值导数方程系数重复乘 2：D-06 L107 同时写方程 a*t^2 + 2*b*t + c = 0 与 b = 2*(p0 - 2*p1 + p2)，导致一次项变为 4*(p0 - 2*p1 + p2)*t（正确方程 B'(t)/3 = 0 为 a*t^2 + 2*(p0-2*p1+p2)*t + (p1-p0) = 0）。反例 (0,1,1,0) 会解出 t=0.25（值 0.5625）而非真实极值 t=0.5（值 0.75），丢失 25% 曲线范围，直接破坏核心目标 2（bounds() 精确紧致与 contains_fill 包络剔除）与核心目标 3（local_ink_bounds 0 漏算）。同类范围：核对全部二次/三次贝塞尔导数、极值与大坐标线性退化求根公式。 | closed | d1: 已修订 D-06：修正三次贝塞尔导数一次项为 b = p0 - 2*p1 + p2（方程 a*t^2 + 2*b*t + c = 0）并同步核查二次/三次尺度自适应线性退化与 Citardauq 求根，证据 evidence/d1/math-verification.txt |
| L-03 | d0 | blocking | D-05 | 自适应 De Casteljau 平坦度上界系数错误，实际允许误差超出声明 tolerance 2-4 倍：二次贝塞尔精确最大弦偏离为 norm(p0-2*p1+p2)/4，阈值应为 (4.0*eff_tol)^2 而非 (8.0*eff_tol)^2（放宽 2 倍）；三次贝塞尔最大弦偏离紧致上界为 max(norm(3*p1-2*p0-p3), norm(3*p2-p0-2*p3))/4（反例 p0=(0,0),p1=(0,4),p2=(0,4),p3=(0,0) 在 t=0.5 处偏离 3.0 = norm(u)/4），阈值应为 (4.0*eff_tol)^2 = 16.0*eff_tol^2 而非 (16.0*eff_tol)^2 = 256.0*eff_tol^2（放宽 4 倍，默认 tol=0.25 下允许 1.0px 弦误差）。直接削弱 REQ-04/REQ-05/REQ-06 曲率细分与几何命中精度保证。 | closed | d1: 已修订 D-05：二次与三次贝塞尔平坦度阈值均修正为精确紧致上界 (4.0 * eff_tol)^2 = 16.0 * eff_tol^2，证据 evidence/d1/math-verification.txt（因 cycle.mjs 按裸竖线拆列导致 L-03 原行串列，手工修复该行格式并记录于 retro.md） |
| L-04 | d0 | blocking | D-09 | 墨水外扩与包围盒存在两处语义漏算与不一致：(1) BoxVisual 在 fill 不可见、stroke 不可见但存在可见 inset=true 内阴影时，因 D-04 local_bounds 对 inset 返回 Rect::empty()，D-09 L170 聚合结果为空矩形，漏算绘制在 box_rect 内的可见内阴影，违反核心目标 3 / REQ-09 零漏算；(2) PathVisual 为纯开放路径且 stroke.alignment==Inside 时，D-07 L127 回退为 Center 描边，但 D-09 L163 仅按 Inside->0.0 计算 visual_outset()，与 D-07 及 stroke_bounds 语义冲突。 | closed | d1: 已修订 D-09：(1) BoxVisual::local_ink_bounds 在存在可见 inset 内阴影时并入 box_rect；(2) PathVisual::visual_outset 按与 D-07 一致的 effective_alignment（纯开放路径回退 Center）计算 |
| L-05 | d0 | note | D-08 | 建议显式确认 TextDecoration/TextRunVisual/ImageFit/ImageVisual/BoxVisual/PathVisual/VisualKind/NodeVisual 全部派生 Eq, Hash, Debug（支撑 Q-04 @delta 等值短路），并明确 BoxVisual::contains_local_point 在仅可见描边无填充时的圆角环带与外描边语义。 | note | |
| L-06 | d0 | note | 证据与验收边界表述 | (1) 设计第 1 节称 evidence/d0/moonbit-probes.txt 三后端「零警告」，但实测日志含 2 条探针自身代码警告（Warning 0006/0082），建议修正正文表述或补跑零警告探针；(2) M-02 合入 main 后边界核查应比对本分支/PR 引入的文件集（如 merge 第一父提交到 merge commit 的 diff），避免并行 Q-03 先合入 origin/main 造成旧基线 diff 误报。 | note | |

## d0 独立评审结论（首次立项的评审）

- **结论**：**`需要修订`**（`design-round` 已推进至 `1/3`，`status` 保持 `立项中`）。
- **四项评审条件核验**：
  1. **无未反驳阻塞问题**：**未通过**。存在 4 项 `open` 阻塞问题（`L-01`–`L-04`），均直接影响核心目标 2/3 与 `REQ-04`–`REQ-09` 的零漏算与几何精度契约：
     - `L-01`（`D-04`）：`BoxShadow::outset_edges` 将 `(left, top, right, bottom)` 错填入 `src/math` 的 `Edges::new(top, right, bottom, left)` 参数序（已核查 `src/math/primitives.mbt` L336–L341），导致偏移外阴影四边外扩错位漏算。
     - `L-02`（`D-06`）：三次贝塞尔极值导数方程将 `2` 重复乘了两次（同时写 `a*t^2 + 2*b*t + c = 0` 与 `b = 2*(p0 - 2*p1 + p2)`），反例 `(0, 1, 1, 0)` 错解为 `t = 0.25` 而非 `t = 0.5`，丢失 25% 曲线包围盒范围。
     - `L-03`（`D-05`）：自适应 De Casteljau 二次/三次贝塞尔平坦度阈值错写为 `(8.0*eff_tol)^2` / `(16.0*eff_tol)^2`，较真实紧致上界 `(4.0*eff_tol)^2` 放宽 2–4 倍。
     - `L-04`（`D-09`）：仅含可见 `inset` 内阴影（无可见填充/描边）的 `BoxVisual` 在 `local_ink_bounds` 漏算归空；纯开放 `PathVisual` 配 `StrokeAlignment::Inside` 时 `visual_outset()` 与 `D-07` 的 `Center` 回退语义不一致。
  2. **验收契约与编号要求**：**通过**（3 份核心目标契约字段齐全、残余容忍 `0` 与 Task 一致、`REQ-01`–`REQ-09` 均写明确立方式；另已核实 `D-01`–`D-03`、`D-07` 绕数与斜接 Join 闭式公式及 `D-08` 跨仓接缝均正确）。
  3. **真实切片运行、单位成本与估算/硬预算分离**：**通过**（已亲自复核 `baseline-ci.txt`、`clean-clone-ci.txt`、`moonbit-probes.txt`、`docs/locus-math-geometry/retro.md` 并在当前 worktree 实跑 `bash scripts/ci.sh` 确认三后端 `29/29 passed, 0 failed`；硬预算 `0 美元` 与估算 `C = 2` 明确分离；`L-06` 记入探针警告表述与 `M-02` 合并 diff 口径两条非阻塞注意事项）。
  4. **风险消除方式与首个里程碑竖切**：**通过**（`R-01`、`R-02` 已在 d0 实测退休，`R-03`/`R-04` 明确排入 `M-01`/`M-02`；`M-01` 为可运行竖切并消除最高几何算法风险）。
- **已验证但未阻塞的要点**：`D-07` `+X` 射线无除法绕数公式（`+Y` 向下坐标系下上行 `cross > 0`、下行 `cross < 0`）与 Join 闭式公式（`n_in`/`n_out`、`M = V + r*(n_in+n_out)/(1+dot)`、`2 <= miter_limit^2 * (1+dot)`）经直角/反向转角代入验算全部正确。
- **下一步要求（主 agent d1 再设计）**：先执行 `node prompt/skill/cycle.mjs docs/locus-visual-primitives snapshot design-d1`，逐项处理 `L-01`–`L-04` 并用 `ledger set` 更新状态，修订设计后重新派发首次立项独立评审。


## d1 独立评审结论（首次立项的评审）

- **结论**：**`通过`**（`status` 已更新为 `实现中`，`next-step` 已设为 `M-01 / Step 1`）。
- **`diff design-d1` 与 d0 阻塞项逐项核验**：
  1. **`L-01`（`D-04` `BoxShadow::outset_edges`）**：**关闭成立**。已核对 `src/math/primitives.mbt`（`Edges::new(top, right, bottom, left)`）与 `src/math/rect.mbt`（`Rect::outset`），修订后的 `Edges::new(max(0.0, e - oy), max(0.0, e + ox), max(0.0, e + oy), max(0.0, e - ox))` 经独立数值验算（`offset=(10,20), e=0 -> top=0, right=10, bottom=20, left=0`；`offset=(-10,-20), spread=5, blur=2 -> top=31, right=1, bottom=0, left=21`）完全正确。
  2. **`L-02`（`D-06` 贝塞尔解析极值方程）**：**关闭成立**。已独立推导并数值验算三次贝塞尔一阶导数 `B'(t)/3 = a*t^2 + 2*b*t + c = 0`（`b = p0 - 2*p1 + p2`）、`1e-12 * scale` 尺度自适应线性退化分支及 Citardauq 求根公式：对称曲线 `(0, 1, 1, 0) -> t = 0.5, max = 0.75`、S 形曲线 `(0, 1, -1, 0) -> t = 0.2113248654 / 0.7886751346, range = [-0.288675135, 0.288675135]`、`1e7` 平移曲线 `-> t = 0.5, max = 1e7 + 0.75`、以及 `b = 0, c = 0` 退化情形均准确无误。
  3. **`L-03`（`D-05` De Casteljau 平坦度阈值）**：**关闭成立**。二次与三次贝塞尔平坦度上界均已修正为紧致值 `(4.0 * eff_tol)^2 = 16.0 * eff_tol^2`；经独立数值验算，`(0, 4, 4, 0)` 实际最大偏离 `3.0 == norm(u)/4`、`(0, 1/3, 1/3, 0)` 实际最大偏离 `0.25 == norm(u)/4`，严格保证最大弦偏离 `<= eff_tol`。
  4. **`L-04`（`D-09` `BoxVisual` 内阴影与开放路径 `Inside` 描边语义）**：**关闭成立**。`BoxVisual::local_ink_bounds` 已在存在可见 `inset` 内阴影时并入 `box_rect`；`PathVisual::visual_outset` 已按与 `D-07` 一致的有效对齐（纯开放路径回退 `Center`）计算外扩，消除语义冲突与墨水漏算。
- **四项评审条件核验**：
  1. **无未反驳阻塞问题**：**通过**（`L-01`–`L-04` 全部关闭且经独立核验成立，`diff design-d1` 未引入新阻塞项，`ledger list open` 为空；`L-05`、`L-06` 为非阻塞注意事项，不阻塞通过）。
  2. **验收契约与编号要求**：**通过**（3 份核心目标契约字段齐全、残余容忍 `0` 与 Task 一致，`REQ-01`–`REQ-09` 均写明确立方式）。
  3. **真实切片运行、单位成本与估算/硬预算分离**：**通过**（已在当前 worktree 复跑 `bash scripts/ci.sh` 确认三后端均 `29/29 passed, 0 failed` 零警告，且已复核 `evidence/d0/*`、`evidence/d1/math-verification.txt` 与 `docs/locus-math-geometry/retro.md` 实测单位成本；估算 `C = 2` 与硬预算 `0 美元` 明确分离）。
  4. **风险消除方式与首个里程碑竖切**：**通过**（`R-01`、`R-02` 已在 d0 退休，`R-03`/`R-04` 有明确消除方式并排入 `M-01`/`M-02`；`M-01` 为端到端可运行竖切并退休最高几何风险 `R-03`）。
- **下一步**：状态头已置为 `status: 实现中`、`next-step: M-01 / Step 1...`，验收记录「下一步要达成的结果」已写入 `M-01 / Step 1` 的完成条件、可二元判定预期与预计投入；交由主 agent 派发 `M-01 / Step 1` 工作者。
