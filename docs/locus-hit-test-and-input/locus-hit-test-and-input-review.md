# 设计评审账本

跨轮追加，不覆盖。类别：blocking（阻塞）、note（注意事项）、out-of-scope（范围外）。状态：open、closed、rebutted、note。

| id | 轮次 | 类别 | 攻击对象 | 后果或内容 | 状态 | 处置说明 |
|---|---|---|---|---|---|---|
| L-01 | d0 | blocking | D-02 / 契约 1 | 经核查 src/math/primitives.mbt L49-L62，@math.Vec2 为私有字段且全部公开构造器与算子均经 sanitize_finite 将 NaN/±Infinity 静默归零为 0.0，类型系统上不可构造非有限 Vec2。D-02 仅提供接收 @math.Vec2 的 hit_test 入口并主张第 1 步以 world_pos.is_finite() 拒绝非有限查询点，使该校验成为死代码，并导致契约 1 负向资格化项「非有限查询点返回 None」无法通过黑盒测试真实触发（调用 Vec2::new(0.0/0.0, 0.0) 反而会落到 (0,0) 误命中原点图元），属于关键技术主张验证不真实且涉及跨里程碑/跨下游公开入口签名（如补齐接收原始 Double 的 hit_test_xy 或同类入口并统一校验）。同类范围：核查 src/input/ 全部接收世界坐标的公开入口（hit_test/hit_test_with_stats/hit_test_all 及 PointerInput 构造器）如何对原始非有限坐标提供可测试的拒绝或规范化契约。 | closed | d1: d1 修：D-01/D-02 新增原始 Double 坐标入口 hit_test_xy/hit_test_xy_with_stats/hit_test_xy_all（先经 @math.Vec2::try_new 拒绝 NaN/±Infinity 直接返回 None/(None,0)/[]），明确 @math.Vec2 构造有限不变量与 PointerInput 坐标契约（D-03），同步更新契约 1 负向资格化与 REQ-02/M-01 |
| L-02 | d0 | blocking | D-04 | 捕获节点卸载自愈与非捕获事件派发存在两处语义冲突及一处留白：(1) D-04 捕获自愈第 3 步在第 4 步 LCA Hover 重判定之前就清空了 cap_id 的全部监听器桶，当 cap_id 位于 old_path 中时（拖拽控件常态）其外层存活的 Leave 监听器会被提前抹除，与第 126 行「死节点先派发 Leave 再清理死桶」自相矛盾；(2) 当捕获节点已卸载且当次 dispatch 输入本身为 PointerEventKind::Cancel 时，若按第 4 步先重算 Hover（对光标下无关新节点派发 Enter）再走 Cancel 分支，将向无关节点误发 Enter + 重复 Cancel + Leave，直接破坏核心目标 2（Hover 状态不撕裂、残余容忍 0）；(3) 非捕获态下 Down/Up/Wheel（如无前置 Move 的触控首触、点击或滚轮）是否更新 last_world_pos/has_position 并驱动 LCA Hover 差分未在 D-04 明确定义，易造成实现期状态模型缺维度返工。同类范围：核对 PointerRouter::dispatch 在全部 7 种 PointerEventKind × {存活捕获, 死捕获自愈, 无捕获} 状态矩阵下的转移与监听器清理顺序。 | closed | d1: d1 修：D-04 重写完整 7 种 PointerEventKind × {存活捕获, 死捕获自愈, 无捕获} 状态转移矩阵与 sync_hover 语义，统一死节点先派发 Cancel/Leave 再清空死桶，死捕获遇 Cancel 直接清 hover 不重算不误发 Enter/重复 Cancel，明确非捕获 Down/Up/Wheel 同步位置与 LCA Hover |
| L-03 | d0 | blocking | D-02 | 经核查 src/scene/scene_graph.mbt L499-L546，SceneGraph::children_in_paint_order(node) 每次调用都会拷贝（且混合 z_index 时排序）node 的全部直接子节点。D-02 空间索引剪枝方案仅构造 allowed : Map[@math.SceneNodeId, Bool] 并在遍历中调用 children_in_paint_order(node)，对平坦千节点画布（root 下挂 1,000+ 直接子节点，正是最典型的 M-01 剪枝切片）每次查询仍执行 O(N)/O(N log N) 数组拷贝与全量扫描，与其宣称的 O(log N + k * depth) 关键技术主张矛盾，且仅在 visited 计数器里跳过非 allowed 节点会掩盖真实复杂度退化。改为按父节点建 allowed_children : Map[SceneNodeId, Array[SceneNodeId]]（单子直接 O(1) 下潜，多子优先按 z_index 排且仅在同 z_index 平局时回退 children 序）即可在零上游改动下达成真实 O(log N + k * depth)。同类范围：核对 hit_test / hit_test_with_stats / hit_test_all 三入口启用 use_spatial_index 时的剪枝遍历与访问计数口径。 | closed | d1: d1 修：D-02 剪枝路径改为按父节点建紧凑邻接表 allowed_children: Map[SceneNodeId, Array[SceneNodeId]]，单子 O(1) 直潜、多子按 z_index 局部排序且仅同 z_index 平局读一次 scene.children(node)，统一覆盖 hit_test*/hit_test_with_stats*/hit_test_all*，消除平坦千节点树 O(N) children_in_paint_order 退化 |
| L-04 | d0 | note | D-03 / D-05 | 建议在实现期或文档中明确 DispatchResult::events() 对冒泡事件（Down/Up/Move/Wheel）的记录粒度（按每经过一个冒泡层记录含 current_target 与该层 local_pos 的 PointerEvent，还是仅记录目标层）；另留意上游 src/primitive/visual.mbt L521-L524 中 BoxVisual::contains_local_point 按 s.box_outset() 计算描边外扩而未过滤透明描边画刷（与 local_ink_bounds 略有差异），单测用例中构造有效可见描边即可避免误判。 | note | |
| L-05 | d0 | note | D-02 / M-01 | 建议在 M-01 hit_test_test.mbt 中同时断言脏帧（未 flush_frame）启用 use_spatial_index=true 时自动回退到全树遍历的访问计数与最新几何坐标结果，并覆盖无墨水透明热区（opacity==0.0 / BoxVisual(fill=None)）在默认 use_spatial_index=false 下的精确命中。 | note | |
| L-06 | c0 | blocking | D-01 / M-01 | MoonBit 编译器将全部后缀为 *_test.mbt 的文件无条件识别为黑盒测试文件而非库生产源码。经在隔离临时模块用 moon 0.1.20261207 独立复现：文件命名为 hit_test.mbt 时 moon info 导出的 pkg.generated.mbti 为空（0 导出符号），且实际包在 --deny-warn 下触发 Error [0029] Unused package；改名为 hit_testing.mbt 后完整导出全部公开符号且零警告通过。同类检查：D-01 其余生产源码文件 events.mbt、router.mbt 均不以 _test.mbt/_wbtest.mbt 结尾，仅黑盒测试文件使用 *_test.mbt。 | closed | c0: 已存 snapshot review-c0，修订 D-01/R-03/M-01 与验收记录交付文件名 src/input/hit_test.mbt -> src/input/hit_testing.mbt（保留原名历史与理由，D-02 全部公开符号不变，黑盒测试文件保持 src/input/hit_test_test.mbt），同步按实测将预计总圈数 C 由 3 修正为 4（保留旧值） |


## d0 独立评审结论（首次立项的评审）

- **结论**：**`需要修订`**（`design-round` 已推进至 `1/3`，`status` 保持 `立项中`）。
- **四项评审条件核验**：
  1. **无未反驳阻塞问题**：**未通过**。发现 3 项 `open` 阻塞问题（`L-01`–`L-03`），均附源码核验证据并直接触及关键技术主张真实性、跨里程碑公开接口或核心目标 2 零残余不变量：
     - `L-01`（`D-02 / 契约 1`）：`src/math/primitives.mbt` L49–L62 保证 `@math.Vec2` 私有字段且全部构造器/算子经 `sanitize_finite` 静默归零非有限值，类型系统上不可构造非有限 `Vec2`。仅暴露 `@math.Vec2` 入参并宣称用 `world_pos.is_finite()` 拒绝非有限点使该检查沦为死代码，且使契约 1 负向资格化项「非有限查询点返回 `None`」无法被黑盒测试真实触发（传入 `Vec2::new(0.0/0.0, 0.0)` 反而误命中原点）。须在公开入口层（如补充原始 `Double` 坐标入口 `hit_test_xy` 等）与契约 1 负向口径上闭合。
     - `L-02`（`D-04`）：捕获卸载自愈存在两处语义冲突（先清 `cap_id` 监听器再执行 LCA Hover 差分导致 `old_path` 中的 `cap_id` 存活 `Leave` 监听器被提前抹除，与第 126 行矛盾；本帧输入本身为 `Cancel` 时先重算 Hover 再走 `Cancel` 会向无关新节点误发 `Enter` + 重复 `Cancel` + `Leave`）及一处留白（非捕获态 `Down`/`Up`/`Wheel` 是否更新 `last_world_pos` 与驱动 LCA Hover 差分未明确）。须补全 7 种 `PointerEventKind` × `{存活捕获, 死捕获自愈, 无捕获}` 的精确状态转移与清理顺序。
     - `L-03`（`D-02`）：`src/scene/scene_graph.mbt` L499–L546 的 `children_in_paint_order(node)` 每次调用均全量拷贝（且混合 `z_index` 时排序）该节点所有直接子节点。`D-02` 仅维护 `allowed : Map[SceneNodeId, Bool]` 并在遍历中调用 `children_in_paint_order(node)`，在平坦千节点树上退化为 `O(N)`/`O(N log N)`，与宣称的 `O(log N + k * depth)` 主张矛盾且会由 `visited` 计数掩盖退化。须改为按父节点索引 `allowed_children`（单子 `O(1)` 直达、多子按 `z_index` 排序且仅同 `z_index` 平局回退插入序）。
  2. **验收契约与编号要求**：**部分未通过（受 `L-01` 影响）**。3 份核心目标 A 类契约结构齐全、残余容忍 `0` 与 Task 一致、`REQ-01`–`REQ-08` 全映射，但契约 1 负向项「非有限查询点返回 `None`」在当前 `D-02` 签名下不可真实触发，须随 `L-01` 同步闭合。
  3. **真实切片运行、单位成本与估算/硬预算分离**：**通过**。已独立复核 `evidence/d0/{baseline-env,warm-ci,clean-clone-ci}.txt`、`docs/locus-scene-graph/retro.md`（Q-04 实测单位成本 `~5.2 min / 步次`、`~3.3 min / 圈`、复评率 `0.0`）、`.github/workflows/ci.yml` 及 `scripts/update-mbti.sh`，并在当前工作树亲跑 `bash scripts/ci.sh` 验证 `native`/`js`/`wasm-gc` 三后端 `102/102 passed, 0 failed`、零警告且 `.deps/delta` 零改动；硬预算 `0 美元` 与估算 `C = 3` 明确分离。
  4. **风险消除方式与首个里程碑竖切**：**通过**。已独立逐符号核对 `src/{math,primitive,scene}/pkg.generated.mbti`、`.deps/delta/src/core/pkg.generated.mbti` 及 `src/primitive/visual.mbt`、`src/scene/{kinematics,scene_graph,reactive,downstream_test}.mbt`，确认 `R-01`/`R-02` 立项期义务退休成立，`R-03`–`R-05` 消除方式与归属里程碑明确；`M-01` 为端到端可运行竖切片并优先消除 `R-03`。
- **已验证但未阻塞的要点**：
  - `D-01` 最小单向依赖布局与 `scripts/update-mbti.sh` / `scripts/ci.sh` 自动发现机制完全兼容，严守并行 worktree 边界。
  - `D-02` 中 `self.clip` 仅裁剪后代节点、不截断自身 `Outside` 描边的语义经核查 `src/primitive/visual.mbt`（L815、L890）与 `src/scene/kinematics.mbt`（L541–L546）完全一致；`SceneGraph::is_dirty()` 经核查 `src/scene/scene_graph.mbt`（L597–L751、L185–L254）覆盖全部空间/几何/显隐/层叠/裁剪/卸载变更，脏帧回退判定安全。
  - `D-03` 将 `RouterDiagnostics::is_clean()` 定义为 `active_listeners == 0 && active_listener_scopes == 0` 避免了仅销毁 `OwnerScope` 时因历史指针槽存在而误报失败，设计合理。
  - `D-05` 独立子作用域 + 幂等双路径释放模式经核查与 `src/scene/scene_graph.mbt`（L150–L175）及 `src/scene/reactive.mbt`（L170–L187）完全同源，无 Perceus 循环引用。
  - `L-04`、`L-05` 为非阻塞注意事项（`note`），不阻塞通过。
- **下一步要求（主 agent `d1` 再设计）**：先执行 `node prompt/skill/cycle.mjs docs/locus-hit-test-and-input snapshot design-d1`，逐项处理 `L-01`–`L-03` 并用 `ledger set` 登记处置，修订设计后重新派发首次立项独立评审。

## d1 独立评审结论（首次立项的评审）

- **结论**：**`通过`**（`status` 已置为 `实现中`，`next-step` 已设为 `M-01 / Step 1：初始化 src/input/ 子包并实现精确几何指针命中测试引擎 hit_test 及全量黑盒单测`，并在验收记录中写入预期与预计投入）。
- **上一轮 `open` 阻塞项复核（经 `cycle.mjs diff design-d1` 与上游源码逐项核验）**：
  - `L-01`（`D-02 / 契约 1`）：**处置成立，保持 `closed`**。`D-01`/`D-02` 已补齐原始 `Double` 坐标入口 `hit_test_xy`、`hit_test_xy_with_stats`、`hit_test_xy_all`，经 `src/math/primitives.mbt` L56–L62 已实存的 `@math.Vec2::try_new(x, y)` 校验非有限值并短路返回 `None` / `(None, 0)` / `[]`；移除原 `@math.Vec2` 路径的死代码校验并在 `D-03` 明确 `PointerInput` 坐标有限契约；契约 1 负向资格化、`REQ-02` 与 `M-01` 同步更新，黑盒测试现可真实触发非有限查询点拒绝。
  - `L-02`（`D-04`）：**处置成立，保持 `closed`**。`D-04` 已完整补全 `7` 种 `PointerEventKind` × `{存活捕获, 死捕获自愈, 无捕获}` 状态转移矩阵与 `sync_hover` 语义：统一「死节点先有序派发 `Cancel`/`Leave`，再于 `reconcile_hover` `Leave` 之后清理死桶，并在最后补清不在 `old_path` 中的 `cap_id` 死桶」的单一顺序；死捕获遇 `Cancel` 输入仅派发唯一一次 `Cancel` 并以 `hit_opt=None` 清空 `hover_path`（绝不误发 `Enter` 或重复 `Cancel`）；非捕获 `Down`/`Up`/`Wheel` 统一更新位置并驱动 LCA Hover 差分，消除触控与滚轮场景留白。
  - `L-03`（`D-02`）：**处置成立，保持 `closed`**。`D-02` 空间索引剪枝改为由 `scene.query_point(world_pos)` 候选节点的 `path_from_root` 构建按父节点索引的紧凑邻接表 `allowed_children : Map[@math.SceneNodeId, Array[@math.SceneNodeId]]`：单子 `O(1)` 直潜、多子经 `SceneGraph::z_index` 局部排序且仅同 `z_index` 平局时读一次 `SceneGraph::children(node)` 决胜（经核查 `src/scene/pkg.generated.mbti` L56、L121 全部符号已导出，零上游改动），覆盖 `hit_test*`/`hit_test_with_stats*`/`hit_test_all*`，彻底消除平坦千节点树上无条件调用 `children_in_paint_order` 的 `O(N)` 拷贝退化。
- **四项评审条件终核**：
  1. **无未反驳阻塞问题**：**通过**（`L-01`–`L-03` 全部合法 `closed`，无新引入阻塞项，`L-04`–`L-05` 为非阻塞 `note`）。
  2. **验收契约与编号要求**：**通过**（3 份核心目标 A 类契约字段齐全、残余容忍 `0` 与 Task 一致，契约 1 负向项已可真实触发，`REQ-01`–`REQ-08` 确立方式完备）。
  3. **真实切片运行、单位成本与估算/硬预算分离**：**通过**（已独立复核 `evidence/d0/clean-clone-ci.txt` 三后端 `102/102 passed, 0 failed`、冷运行 `3226 ms`，估算 `C = 3` 基于 Q-04 实测单位成本并与 `0 美元` 硬预算分离）。
  4. **风险消除方式与首个里程碑竖切**：**通过**（经逐符号核查 `src/{math,primitive,scene}/pkg.generated.mbti`，`R-01`/`R-02` 立项期义务退休成立，`R-03`–`R-05` 消除方式清晰，`M-01` 为端到端可运行竖切片并优先退休 `R-03`）。

## c1 独立评审结论（运行期复评 — 冻结项文件名修订）

- **结论**：**`继续`**（已存快照 `evidence/snapshots/review-c0`，`cycle` 推进至 `1/4`，预计总圈数 `C` 由 `3` 修正为 `4` 并保留旧值，`status` 保持 `实现中`，`next-step` 设为 `M-01 / Step 1：初始化 src/input/ 子包并以 src/input/hit_testing.mbt 实现精确几何指针命中测试引擎 hit_test 及全量黑盒单测`）。
- **触发事由与独立证据核验**：
  - `M-01 / Step 1` 工作者反馈 MoonBit 编译器将所有后缀为 `*_test.mbt` 的文件无条件识别为黑盒测试文件而非库生产源码，导致按原冻结项 `D-01`/`M-01` 命名 `src/input/hit_test.mbt` 时 `.mbti` 导出为空且触发 `Error [0029] Unused package`，提请将生产文件名改为 `src/input/hit_testing.mbt`；主 agent 严格遵守固定约束 6 与「对话边界」未私自改冻结项，发起本次运行期复评。
  - **独立复现验证**（隔离临时模块 `/tmp/mbt-hittest-check.*`，工具链 `moon 0.1.20261207`）：
    - 仅含 `pub fn hit_test_dummy() -> Int { 42 }` 的文件命名为 `hit_test.mbt` 时，`moon info` 生成的 `pkg.generated.mbti` `// Values` 为空（`0` 导出符号）；
    - 仅将同一文件改名为 `hit_testing.mbt` 后，`moon info` 正确导出 `pub fn hit_test_dummy() -> Int32` 且 `moon check --deny-warn` 零警告通过。
  - **工作区产物抽核**：当前 `src/input/moon.pkg`（仅导入 `math`/`primitive`/`scene` 及测试期 `delta`/`core/math`）与 `src/input/pkg.generated.mbti`（58 行，完整导出 `D-02` 全部 `hit_test*`/`hit_test_xy*`/`HitTestEntry`/`HitTestOptions`/`HitTestResult` 公开符号）均与冻结的 `D-02` 公开接口 100% 一致；同类审计 `D-01` 其余生产源码文件（`events.mbt`、`router.mbt`）均不触发 `*_test.mbt`/`*_wbtest.mbt` 后缀规则。
- **「复评与停止」两问判断**：
  1. **当前的完成条件是否仍能以有界的工作达成？** **是**。本次仅因 MoonBit 工具链文件命名后缀硬约束将内部生产源码文件名由 `src/input/hit_test.mbt` 修订为 `src/input/hit_testing.mbt`（`L-06` 已登记并随本次设计修订同步 `closed`），不改变任何核心目标、`REQ-01`–`REQ-08`、`D-02` 公开 API、残余容忍（`0`）或并行隔离边界。
  2. **按它继续推进，是否仍是达成任务目标的合理投入？** **是**。`M-01 / Step 1` 主体源码与黑盒单测已就绪，主 agent 依据本结论回复在途工作者后即可快速收尾提交检查点并进入 Cycle 2 独立验收；剩余三里程碑（`M-01`/`M-02`/`M-03`）工作量有界且可控。
- **上一圈预期与运行记录核对**：
  - `d1` 独立评审对 `M-01 / Step 1` 写下的推进预期与门禁预期：**无法判断（步进行中）** — 工作者因触发冻结项文件名约束在步内暂停提问，尚未提交检查点，等待主 agent 按本复评结论回复后继续完成。
  - 主 agent 运行记录行为核查：无偏离，严格遵守固定约束 6，无私自变更冻结项行为。
- **同步修订项**：
  - 设计文档 `docs/locus-hit-test-and-input/locus-hit-test-and-input.md`：`D-01`、`R-03`、`M-01` 交付文件名修订为 `src/input/hit_testing.mbt`（保留原名历史与理由），`M-03` 证据路径顺延至 `evidence/cycle-4/`，第 7 节预计总圈数 `C` 由 `3` 修正为 `4`（保留旧值）；
  - 验收记录 `docs/locus-hit-test-and-input/locus-hit-test-and-input-acceptance.md`：同步更新交付文件名、`evidence/cycle-2/` 证据路径与 Cycle 2 预期及预计投入。
- **对主 agent 的指令**：批准工作者将生产源码文件命名为 `src/input/hit_testing.mbt`（黑盒测试保持 `src/input/hit_test_test.mbt`，`D-02` 公开符号不变），直接回复在途 `M-01 / Step 1` 工作者（会话 `bf241d8a-afe7-4c78-a3c0-65dfc9c1ccce`）继续完成检查点提交（留存输出至 `evidence/cycle-2/`）与「工作者提案」，完成后派发 Cycle 2 独立验收者。
