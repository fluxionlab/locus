# locus-display-list-and-wire 验收记录

## 未闭合缺陷

无（立项 `d1` 刚通过，尚未进入首个实现圈）。

## 根因与范围

- **并行隔离范围**：仅允许新建和修改 `src/display_list/` 与 `docs/locus-display-list-and-wire/`；严禁改动 `src/math/`、`src/primitive/`、`src/spatial/`、`src/scene/`、`src/moon.pkg`、`src/locus.mbt`、只读上游 `.deps/delta` 或任何仓库根级共享文件。
- **当前里程碑**：`M-01`（覆盖 `REQ-01`、`REQ-02`、`REQ-03`、`REQ-04`，目标退休风险 `R-03`）。

## 下一步要达成的结果

- **当前步**：`M-01 / Step 1`（`src/display_list/` 子包初始化、`RenderOp` 代数与脏区裁剪状态栈构建器）。
- **必须成立的不变量与判定标准**：
  1. **独立子包与零 `extern`（`REQ-01`）**：新建子包 `src/display_list/`（包路径 `fluxionlab/locus/display_list`），`src/display_list/moon.pkg` 仅声明实际消费的单向内部依赖（主包为 `math`/`primitive`/`scene`，测试按需引用 `delta`/`spatial`），源码 `0` 处 `extern`，`src/display_list/pkg.generated.mbti` 由 `bash scripts/update-mbti.sh` 自动生成且零漂移，改动严格不越界。
  2. **完备且无 `NaN` 污染的 `RenderOp`、帧模型与 LIFO 校验（`REQ-02`、`D-02`）**：包外只读 17 变体 `pub enum RenderOp`（`#derive(Eq, Debug)`）及全量智能构造器确保任何入口不接受或存储 `NaN` / `±Infinity` / `-0.0` 或越界 `opacity`；纯可序列化 `DisplayFrame`（仅含规范非空 `damage_rects`、`ops`、`pixel_snapped`，`from_parts` 过滤空矩形）与独立遍历诊断 `BuildStats`（`visited_nodes`、`culled_subtrees`）分离；`validate_stack_balance` 严格检测下溢、交叉错配与未闭合 `Push`。
  3. **脏区剪枝、静态帧零开销、层叠序、双矩阵分离与全早退栈平衡（`REQ-03`、`D-03`）**：
     - 静态帧（空或仅含空矩形的 `damage_rects`）`O(1)` 返回 `frame.ops().is_empty() && stats.visited_nodes() == 0`；
     - 含 `scene.root()` 在内的统一可见性/全透明/脏区门控：`root` 设 `opacity == 0.0` 或不可见或脏区在整树外（含清空后删除墓碑帧）均在 `root` 处 `O(1)` 剪枝输出 `0` 指令并保留非空 `damage_rects`；
     - 1,000+ 节点大型场景单点局部脏区剪枝访问计数远小于总节点数（`< 20`）；
     - 严格正向绘制层叠序（`z_index` 升序、同层保持子列表插入序）；
     - 双矩阵滚动分离（节点自身绘制与自身 `ClipShape` 在 `W_self` 空间不随 `scroll_offset` 偏移，自身外阴影不被自身裁剪截断，`Translate(-scroll.x, -scroll.y)` 仅作用于子级）；
     - 全部隐藏、全透明（`opacity <= 0.0`）、空裁剪、奇异矩阵（`scale(0, 0)`）、无效 `ShapedTextId::none()` / `ImageId::none()` 与空隙脏区回滚分支下 `validate_stack_balance` 返回 `Ok(())` 且无 `NaN`。
  4. **`Double` 大坐标精度与高分屏累积边缘像素对齐（`REQ-04`、`D-03`）**：`1e7 px` 虚拟滚动与平移缩放无亚像素精度劣化；启用 `pixel_snap_scale`（`1x` / `2x`）时，相邻 `50.5px` 兄弟节点（含小数偏移父容器或大坐标视口内）世界对齐边缘严格闭合零 `1px` 裂缝与零重叠（参见评审账本 `L-04` 关于非零局部原点裁剪框与极细坍缩图元的边界提示）。
- **完成条件**：完成 `src/display_list/` 构建器代码、黑盒测试 `builder_test.mbt` 与 `.mbti` 更新；自查通过且 `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部通过且零警告；提交检查点并推送至 `origin locus-display-list-and-wire`；将 `M-01` 标为 `待审` 并提交「工作者提案」。
- **下一圈可二元判定的预期与预计投入（供 Cycle 1 验收核对）**：
  1. `src/display_list/` 建成且 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 在检查点提交的干净克隆上于 `native` / `js` / `wasm-gc` 三后端 100% 通过、零警告、`.mbti` 零漂移，新增 `builder_test.mbt` 覆盖静态帧、1,000+ 节点剪枝（`visited_nodes < 20`）、`root` 统一门控、正向层叠序、双矩阵滚动分离、`1e7 px` 大坐标、`1x`/`2x` 像素对齐与全早退栈平衡。
  2. `git diff c74ef3f..HEAD --name-only` 严格限定于 `src/display_list/` 与 `docs/locus-display-list-and-wire/`，源码 `0` 处 `extern`，`.deps/delta` 零改动，检查点已推送至 `origin locus-display-list-and-wire`。
  3. 预计投入：工作者 `~6–8 min`（1 步），验收者 `~3–4 min`（含干净克隆冷运行 `ci.sh` 与对抗性核验）。

## 门禁

- **当前应红**：`src/display_list/` 尚未创建（`REQ-01`–`REQ-04` 未交付）。
- **完成应绿**：
  - `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（于检查点提交的干净克隆上三后端全绿、零警告、`.mbti` 零漂移）
  - 范围与隔离核查：`git diff c74ef3f..HEAD --name-only` 仅含 `src/display_list/` 与 `docs/locus-display-list-and-wire/`、`src/display_list/` 源码零 `extern`、`.deps/delta` 零改动。
- **不得退化**：仓库既有 `102` 项测试在 `native` / `js` / `wasm-gc` 三后端全部保持 100% 通过且零警告。

## 工作者提案

- **步编号与检查点提交**：`M-01 / Step 1`；代码检查点提交 `2c7d81bbf2fa7a92dfd1bc50a6159bb2a7dc9cab`（`feat(display_list): add RenderOp algebra, LIFO validator, and damage-culled builder (M-01)`），随后附文档/证据提交并推送至 `origin locus-display-list-and-wire`。
- **本步做了什么**：
  1. 新建独立纯 MoonBit 子包 `src/display_list/`（`src/display_list/moon.pkg` 主包仅单向依赖 `fluxionlab/locus/{math,primitive,scene}`，测试依赖 `fluxionlab/delta` 与 `fluxionlab/locus/spatial`，源码 `0` 处 `extern`）。
  2. 在 `src/display_list/types.mbt` 交付包外只读 17 变体 `pub enum RenderOp`（`#derive(Eq, Debug)`）及全量智能构造器（`push_opacity_layer` 钳制 `[0.0, 1.0]` 并消除 `NaN`/`±Inf`/`-0.0`，`draw_text_run` 净化非有限与 `-0.0` `baseline`）、`DisplayListConfig`（净化非有限/非正 `pixel_snap_scale`）、纯可序列化 1:1 协议同构 `DisplayFrame`（`from_parts` 过滤空脏矩形与防御性拷贝，并提供 `damage_rect_at`/`op_at` 零拷贝下标访问）、独立遍历诊断 `BuildStats`（`visited_nodes` / `culled_subtrees`），以及严格类型化 LIFO 栈校验 `validate_stack_balance`（`StackKind` / `StackBalanceError::Underflow | MismatchedPop | Unclosed`）。
  3. 在 `src/display_list/builder.mbt` 交付 `build_display_list_with_stats` 与 `build_display_list`：静态帧 `O(1)` 立即返回 `DisplayFrame::empty()` 与 `BuildStats::zero()`；对含 `scene.root()` 在内的全树施加统一 `visible` / `is_transparent()` / `subtree_world_aabb` 脏区门控与奇异矩阵（`w_self.inverse() == None`）早退；按正向绘制层叠序（`children_in_paint_order`）与双矩阵分裂律（自身绘制按外阴影→填充→内阴影→描边画家序在 `W_self` 内先于自身 `ClipShape` 且不叠加 `scroll_offset`；子节点先经 `self.clip` 后叠加 `Translate(-scroll.x, -scroll.y)`）输出紧凑指令流并对无绘制产出的子节点/节点区间回滚消除空壳 `Push*`/`Pop*`；在 `w_self.is_translation_only()` 下支持世界空间累积边缘像素对齐（兼顾 `L-04` 非零局部原点裁剪框与极细坍缩图元/裁剪框跳过）。
  4. 在 `src/display_list/builder_test.mbt` 编写 11 项黑盒测试（含内置参考 2D 状态栈解释器），覆盖静态帧与空矩形过滤、全部 17 变体与 `NaN`/`±Inf`/`-0.0` 净化、LIFO 全类栈错检测、`root` 统一门控与删除墓碑帧、1,125 叶节点树单点（`visited_nodes == 3 < 20`）与双角多矩形脏区剪枝、正向层叠序、双矩阵滚动与外阴影画家序、全部 5 种 `VisualKind` / 3 种 `ClipShape` / `OpacityLayer` & `BlendMode`、全早退路径（含真正触发 `w_self.inverse() == None` 的各向异性近奇异矩阵与空隙脏区回滚）、`1e7 px` `Double` 精度与 `1x`/`2x` 累积边缘对齐（含 `L-04` 非零原点裁剪与极细坍缩跳过），以及自定义/裁剪/滚动根节点与 `transform_origin` 合成层对抗场景；全部场景测试均验证 `scene.diagnostics().is_clean() && rt.diagnostics().is_clean()`。
  5. 运行 `bash scripts/update-mbti.sh` 自动生成 `src/display_list/pkg.generated.mbti` 并通过全量 `bash scripts/ci.sh`（`native` / `js` / `wasm-gc` 三后端 `113/113 passed, 0 failed`，零警告，`.mbti` 零漂移，`.deps/delta` 零改动）。
- **实际投入**：活动墙钟 `~5 min`，用量：无。
- **对照预期的完成情况**：
  1. `src/display_list/` 建成，全量 `bash scripts/ci.sh` 三后端 `113/113` 全绿、零警告、`.mbti` 零漂移，`builder_test.mbt` 覆盖全部要求项（1,125 节点单点脏区 `visited_nodes == 3 < 20`）→ 已交付，待验收者在干净克隆上复验。
  2. 改动文件严格限定于 `src/display_list/` 与 `docs/locus-display-list-and-wire/`，源码 `0` 处 `extern`，`.deps/delta` 零改动，已推送至 `origin locus-display-list-and-wire` → 已交付，待验收者核验。
  3. 里程碑 `M-01` 已标为 `待审`。
- **进度量的本步值及来源**：建议验收核验后将 `requirements_verified(up)` 由 `0` 推进至 `4`（覆盖 `REQ-01`、`REQ-02`、`REQ-03`、`REQ-04`，并退休风险 `R-03`；证据：`docs/locus-display-list-and-wire/evidence/cycle-1/ci.txt`、`docs/locus-display-list-and-wire/evidence/cycle-1/boundary-audit.txt`）。
- **下一步提案及理由**：若 Cycle 1 验收通过并闭合 `M-01` / 退休 `R-03`，进入 `M-02 / Step 1`（实现 `D-04`/`D-05` 24 字节小端帧头 + 32 字节脏区 + 全记录 8 字节自然对齐的 `WireEncoder` / `encode_frame` / `decode_frame` / `inspect_wire_layout`、`wire_test.mbt` 与模拟 `Q-07` 的 `downstream_test.mbt`）。
- **复评或换量提案**：无（`D-01`–`D-03`、估算 `C = 3` 与进度量 `requirements_verified(up)` 均按预期推进）。
- **向主 agent 提过的问题及得到的回答**：无。
