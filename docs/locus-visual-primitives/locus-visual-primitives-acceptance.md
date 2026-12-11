# locus-visual-primitives 验收记录

## 未闭合缺陷

无（当前里程碑 `M-02` 尚未有缺陷；上一里程碑 `M-01` 唯一阻塞实现缺陷 `C1-D01` 已于 Cycle 2 经干净克隆 `7c93b40` 三后端全量门禁与独立对抗测试复验闭合，`M-01` 已标为 `已完成`，风险 `R-03` 已退休）。

## 根因与范围

- 当前里程碑 `M-02` 无未闭合实现缺陷与验证缺口。
- `M-01` 历史缺陷 `C1-D01` 已闭合摘要：原 `src/primitive/path.mbt` 中 `point_in_triangle_xy` 已全仓移除，改写后的 `hit_join` 在顶点局部相对坐标下执行径向边界守卫与外法向基底解析判定，经 Cycle 2 独立干净克隆 `bash scripts/ci.sh`（三后端 `48/48` 全绿、`1982 ms`）及额外独立对抗测试（旋转 37°/127°/-53° CW/CCW 转角、原点与 `1e7 px` 平移、30° 尖角精确 `miter_limit` 临界值、`miter_limit=1.0`/`1e8` 极值、混合闭开子路径 `Inside`/`Outside` 对齐，三后端 `20/20` 全绿）验证彻底闭合，证据见 `docs/locus-visual-primitives/evidence/cycle-2/verifier-c2.txt`。

## 下一步要达成的结果

**当前目标步**：`M-02 / Step 1`（实现 `src/primitive/visual.mbt` 与黑盒测试 `visual_test.mbt`、`downstream_test.mbt`，完整达成 `REQ-07`–`REQ-09` 并退休风险 `R-04`，合并最新 `origin/main` 并经 PR + CI 合入 `main`，标 `M-02` 为 `待审`）。

### 要成立的不变量与输入范围

1. **裁剪形状与指针穿透策略（`REQ-07`、`D-08`）**：
   - 交付 `ClipShape`（`None`、`Rect(@math.Rect)`、`RoundedRect(@math.RoundedRect)`、`Path(VectorPath)`，派生 `Eq`、`Hash`、`Debug`），提供 `is_none() -> Bool`、`contains_local_point(pt : @math.Vec2, tolerance? : Double) -> Bool`（`None` 对有限/任意点判定口径清晰且与几何边界一致，其余分别准确委派矩形、圆角矩形含圆角切角外 `false` 与矢量路径填充判定）及 `local_aabb() -> @math.Rect?`（`None -> None`，其余 `Some(...)`）。
   - 交付 `PointerEvents`（`Auto`、`None`、`BoxNone`、`BoxOnly`，派生 `Eq`、`Hash`、`Debug`）。
2. **节点视觉图元模型与跨层单事实源（`REQ-08`、`D-08`、`R-04`）**：
   - 交付 `TextDecoration`、`TextRunVisual`、`ImageFit`、`ImageVisual`、`BoxVisual`、`PathVisual`、`VisualKind`（`Container`、`Box`、`Path`、`TextRun`、`Image`）与 `NodeVisual`（聚合 `kind`、`opacity` 钳制至 `[0.0, 1.0]` 且规范化非有限/`-0.0`、`blend_mode`、`clip`、`pointer_events`），全部派生 `Eq`、`Hash`、`Debug`，防御外部数组别名变异（如 `BoxVisual.shadows`），并保持无 `NaN` 污染。
   - **单事实源硬约束**：`TextRunVisual` 严禁包含 `ShapedTextId` 或 `first_baseline` 字段或访问器（静态核查 `src/primitive/pkg.generated.mbti` 零出现）。
   - 公开接口零修改支撑下游 Q-04（场景树与 `@delta` 等值短路）、Q-05（命中测试含 `BoxVisual`/`PathVisual` 局部点命中、`ClipShape` 裁剪门控与 `PointerEvents` 穿透路由）与 Q-06（渲染指令编码器模式匹配全部变体与属性只读访问）消费。
3. **精确墨水外扩与局部墨水包围盒零漏算（`REQ-09`、`D-04`、`D-06`、`D-09`）**：
   - `NodeVisual::visual_outset() -> @math.Edges` 返回图元几何四边非负外扩量（不因 `opacity` 归零）：
     - `Container`、`TextRun`、`Image` 返回 `Edges::zero()`；
     - `Box` 取可见描边 `Edges::all(s.box_outset())` 与全部可见外阴影 `sh.outset_edges()` 的逐边最大值（忽略 `inset` 与全透明阴影）；
     - `Path` 对可见描边按与 `D-07` 一致的有效对齐（纯开放路径 `Inside`/`Outside` 回退为 `Center`）计算外扩（计入 `Miter` 斜接上限与 `Square` Cap `sqrt(2)`），不可见返回 `Edges::zero()`。
   - `NodeVisual::local_ink_bounds(box_size : @math.Size) -> @math.Rect` 严格零漏算：
     - `opacity <= 0.0` 返回 `Rect::empty()`；
     - 不用节点自身 `self.clip` 截断外投影与外描边；
     - `Container` 返回 `Rect::empty()`；
     - `TextRun` 在文本色或装饰线可见时返回 `box_rect`，否则 `Rect::empty()`；
     - `Image` 在 `image.is_valid()` 时返回 `box_rect`，否则 `Rect::empty()`；
     - `Box` 在 `box_rect.is_empty()` 时返回 `Rect::empty()`，否则并集聚合可见填充或任一可见 `inset` 内阴影触发的 `box_rect`、可见描边外扩矩形，以及每条可见外阴影的 `sh.local_bounds(box_rect)`（含偏移、正负 `spread` 收缩归零与 `3.0 * blur_radius` 模糊核覆盖半径）；
     - `Path` 独立于 `box_size`，并集聚合可见填充 `path.bounds()` 与可见描边 `path.stroke_bounds(s)`，完整覆盖超出局部盒（含负坐标）的自由矢量路径以及 1D 轴对齐描边线段（非空）。
4. **隔离边界与合入 `main` 闭环（`REQ-01`、`REQ-09`、`R-04`）**：
   - 本分支相对主干仅新增/修改 `src/primitive/` 与 `docs/locus-visual-primitives/`，零 `extern` FFI，`src/primitive/moon.pkg` 仅依赖 `fluxionlab/locus/math` 与标准库，`.mbti` 由 `bash scripts/update-mbti.sh` 自动生成且零漂移，`.deps/delta` 零改动。
   - 合并最新 `origin/main`（`git fetch origin && git merge origin/main`，不用 rebase），通过 `bash scripts/ci.sh` 全绿后推送 `origin locus-visual-primitives`，执行 `gh pr create --fill` → `gh pr checks --watch` 全绿 → `gh pr merge --merge`（不传 `--delete-branch`）合入 `main`。

### 判定标准与完成条件

- 在 `src/primitive/visual_test.mbt` 中以正负向确定性黑盒单测完整覆盖 `REQ-07`–`REQ-09` 全部边界（4 种 `ClipShape` 含圆角切角外 `false` 与路径裁剪及 `local_aabb`、4 种 `PointerEvents`、`opacity` 非有限/越界钳制与 `0.0` 归空、数组别名隔离、多层外阴影含偏移/正负 `spread` 归零/模糊核、仅可见 `inset` 内阴影不漏算、全透明阴影忽略、外描边/纯开放路径 `Inside` 回退 `Center`、尖角路径斜接、超盒负坐标自由路径、1D 水平/垂直描边线段非空、`self.clip` 不截断外投影/外描边）。
- 在 `src/primitive/downstream_test.mbt` 中覆盖 Q-04 / Q-05 / Q-06 消费路径编译与行为断言，并静态核查 `src/primitive/pkg.generated.mbti` 确认 `TextRunVisual` 不含 `ShapedTextId` 或 `first_baseline`。
- 合并 `origin/main` 后于 `native` / `js` / `wasm-gc` 三后端全量通过 `bash scripts/ci.sh`（零警告、`.mbti` 零漂移），证据落盘 `docs/locus-visual-primitives/evidence/cycle-3/`。
- PR 全部 CI 检查通过并已通过 `gh pr merge --merge` 合入 `origin/main`（在提案中记录 PR 编号与合并 commit 哈希），更新 `M-02` 状态为 `待审`，并在本文件末尾填写「工作者提案」。

### Cycle 3 可二元判定预期与预计投入

1. **推进预期**：`M-02 / Step 1` 完成 `src/primitive/visual.mbt`、`visual_test.mbt`、`downstream_test.mbt` 与 `pkg.generated.mbti`，覆盖 `REQ-07`–`REQ-09` 与 `R-04` 全部断言，同步 `origin/main` 后经 PR + GitHub Actions CI 全绿合入 `origin/main`，落盘 `evidence/cycle-3/` 并将 `M-02` 标为 `待审`。
2. **门禁预期**：在 `origin/main` 最新提交的干净克隆上执行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 100% 全绿零警告、`.mbti` 零漂移、`TextRunVisual` 零 `ShapedTextId`/`first_baseline`、PR 改动严格限于 `src/primitive/` 与 `docs/locus-visual-primitives/`、源码零 `extern` 且 `.deps/delta` 零改动。
3. **预计投入**：工作者 `5–8 min`，验收者 `2.5–3.5 min`。

## 门禁

- **当前应红**：`src/primitive/visual.mbt`、`visual_test.mbt`、`downstream_test.mbt` 尚未实现，且 `src/primitive/` 尚未合入 `origin/main`。
- **完成应绿**：
  - `git fetch origin && git merge-base --is-ancestor <pr_head_or_merge_commit> origin/main`（核验已合入 `origin/main`）
  - 在 `origin/main` 干净克隆上执行 `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（三后端全绿、零警告、`.mbti` 零漂移）
  - 核查 `src/primitive/pkg.generated.mbti` 中 `TextRunVisual` 不含 `ShapedTextId` 或 `first_baseline`
  - 核查 PR/合并引入的文件变更仅限 `src/primitive/` 与 `docs/locus-visual-primitives/`，`src/primitive/moon.pkg` 仅依赖 `fluxionlab/locus/math` 与标准库，源码零 `extern "js"` / `extern "C"`
- **不得退化**：`src/math/` 与根包 `src/` 既有 `29/29` 测试、`src/primitive/` `M-01` 既有 `19/19` 测试（含 `C1-D01` 回归与对抗扫测）及 `.deps/delta` 只读不变式保持 100% 通过。

## 工作者提案

（待 `M-02 / Step 1` 工作者填写）
