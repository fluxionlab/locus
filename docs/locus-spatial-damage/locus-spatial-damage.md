```text
status: 实现中
design-round: 0/3
cycle: 0/3
current-milestone: M-01
milestones: 0/3
risks: 2/4
progress: requirements_verified(up): 0
reentries: 0
next-step: M-01 / Step 1: 新建 src/spatial/ 子包（moon.pkg、spatial_index.mbt、spatial_index_test.mbt），交付纯数组槽位无环 SAH+AVL 平衡旋转 SpatialIndex 及 10,000+ 节点次线性与不变量单测、生成 .mbti、通过三后端 ci.sh 并推送至 origin locus-spatial-damage，标 M-01 为待审
```

# locus-spatial-damage 设计文档

## 1. 背景与基线

- **任务目标定位**：构建 `fluxionlab/locus` 的空间加速索引与多矩形脏区域合并子包 `src/spatial/`（包路径 `fluxionlab/locus/spatial`，仅依赖 `fluxionlab/locus/math`），向上游汇聚层 `src/scene/`（`Q-04`）、交互命中层 `src/input/`（`Q-05`）与显示列表层 `src/display_list/`（`Q-06`）提供零引用环的增量动态空间索引 `SpatialIndex` 与拒绝全屏退化的有界多矩形脏区域合并器 `DamageTracker`。本任务在隔离 worktree 分支 `locus-spatial-damage` 上与 `Q-02`（`src/primitive/`）并行推进，最终通过 PR + GitHub Actions CI 合入 `main`。
- **基线状态**（证据：`docs/locus-spatial-damage/evidence/d0/env-and-math-api.txt`、`docs/locus-spatial-damage/evidence/d0/clean-clone-ci.txt`）：
  - Git revision：`9cada3fc9baf846fc004717b7ef29ae96b9f7e76`（分支 `locus-spatial-damage`，从 `main` 切出；基线工作树干净，除本次新建的 `docs/locus-spatial-damage/` 外无改动）。
  - 工具链：`moon 0.1.20261207 (454d7df 2026-12-07)`、`node v26.13.0`、`gh` 已认证；`.deps/delta -> /Users/draco/Work/fluxionlab/delta`（严格只读）。
  - GitHub Actions：`.github/workflows/ci.yml` 已配置 `ubuntu-latest` 与 `macos-latest` 双平台 PR CI，执行 `bash scripts/ci.sh`。
  - 基线测试：`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端各 `29/29` 通过、零警告（工作树热运行 `289 ms`；临时干净克隆透传 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta` 冷运行 `1908 ms`）。
  - 上游 `src/math/` 接口核实：`SceneNodeId`（`#valtype` + `Eq`/`Hash`/`Debug` + `is_valid`/`is_none`/`none`/`index`/`gen`）、`Vec2`（`is_finite`/`x`/`y`）与 `Rect`（`empty`/`is_empty`/`new`/`from_ltrb`/`union`/`intersection`/`intersects`/`contains_point`/`contains_rect`/`area`/`perimeter`/`min_x`/`min_y`/`max_x`/`max_y`）均已完备导出，且 `Rect::contains_point` 为半开区间 `[x, x + w) × [y, y + h)`、`Rect::intersects` 为严格开区间重叠（纯边贴合不相交），完全满足 `src/spatial/` 零修改消费要求。

## 2. 目标与完成定义

| 要求 | 承重核心目标 | 确立方式 |
|---|---|---|
| 核心目标 1：`SpatialIndex` 零引用环增量动态空间索引 | 核心目标 1 | 验收契约 1（`src/spatial/spatial_index_test.mbt` + 10,000+ 节点次线性访问数与不变量断言 + `bash scripts/ci.sh` 三后端全绿） |
| 核心目标 2：`DamageTracker` 与 `DamageConfig` 有界多矩形脏区合并 | 核心目标 2 | 验收契约 2（`src/spatial/damage_tracker_test.mbt` + 4K 双角非退化/静态帧/屏外/全覆盖断言 + `bash scripts/ci.sh` 三后端全绿） |
| 核心目标 3：并行隔离交付、下游零修改消费与 `origin/main` 干净合入 | 核心目标 3 | 验收契约 3（diff 边界核查 + `src/spatial/downstream_test.mbt` + PR CI 全绿 + `gh pr merge --merge` + `origin/main` 干净克隆 `bash scripts/ci.sh` 三后端全绿） |
| `REQ-01` 子包独立与强隔离边界 | 核心目标 1、3 | 核查 `src/spatial/moon.pkg` 仅依赖 `fluxionlab/locus/math`、纯 MoonBit、`git diff` 仅含 `src/spatial/` 与 `docs/locus-spatial-damage/` |
| `REQ-02` `SpatialIndex` 纯数组槽位生命周期与短路语义 | 核心目标 1 | 源码检查无节点对象强引用环；单测覆盖 `new`/`upsert`/`remove`/`get_aabb`/`clear`/`active_count`、空矩形与无效句柄剔除、未变更 `O(1)` 短路 |
| `REQ-03` SAH Dynamic AABB Tree 查询、不变量自检与次线性复杂度 | 核心目标 1 | 单测覆盖 `query_point`/`query_rect` 与暴力真值 100% 等价、空查询 `O(1)` 零访问、`validate_invariants()` 恒成立、`10,000+` 节点单点 `upsert` 与 `64 × 64` `query_rect` 节点访问数远小于 `N` |
| `REQ-04` `DamageConfig` 零 `NaN` 与 `DamageTracker` 帧内脏区收集 | 核心目标 2 | 单测覆盖 `DamageConfig` 非有限/非正参数净化、`record_transition`（相等零记录、位移/缩放/显隐覆盖新旧双区）、`record_removal`、`record_dirty_rect`、`mark_full_viewport` |
| `REQ-05` `flush(viewport?)` 裁剪、受控膨胀合并与 4K 双角不退化 | 核心目标 2 | 单测覆盖静态帧/空视口/屏外变更返回 `[]`、视口裁剪、4K 双角 `(10, 10, 2, 18)` 与 `(3800, 2130, 16, 16)` 保持 2 个独立矩形且面积 `< 1000 px²`、超 `max_rects` 最小浪费贪心合并且完整覆盖所有视口内输入、`flush` 后状态清空 |
| `REQ-06` 下游消费完备、`.mbti` 零漂移与 PR 合入 `main` 复验 | 核心目标 1、2、3 | `src/spatial/downstream_test.mbt` + `bash scripts/update-mbti.sh` 零漂移 + `git merge origin/main` + `gh pr create --fill` + `gh pr checks --watch` + `gh pr merge --merge` + `origin/main` 干净克隆 `bash scripts/ci.sh` 通过 |

**完成定义**：全部 3 份核心目标验收契约通过，全部风险（`R-01`..`R-04`）均已退休，全部里程碑（`M-01`、`M-02`、`M-03`）状态为 `已完成`，PR 已合入 `main` 且验收者在 `origin/main` 干净克隆上运行 `bash scripts/ci.sh` 三后端零警告全绿。

## 3. 决定登记

### D-01：子包文件布局与并行 worktree 强隔离边界
- **结论**：新建独立子包 `src/spatial/`（包路径 `fluxionlab/locus/spatial`），`src/spatial/moon.pkg` 仅导入 `"fluxionlab/locus/math"`（不导入 `fluxionlab/delta` 或其他内部包，100% 纯 MoonBit）。按职责分为：
  - `src/spatial/spatial_index.mbt`（`SpatialIndex` 及其内部纯数组 BVH 节点、SAH 下降、AVL 平衡旋转、查询与不变量自检）；
  - `src/spatial/damage_tracker.mbt`（`DamageConfig`、`DamageTracker` 及视口裁剪/受控膨胀/最小浪费合并算法）；
  - `src/spatial/spatial_index_test.mbt`、`src/spatial/damage_tracker_test.mbt`、`src/spatial/downstream_test.mbt`（全量黑盒测试）；
  - `src/spatial/pkg.generated.mbti`（由 `bash scripts/update-mbti.sh` 自动生成）。
  严禁修改 `src/math/`、`src/moon.pkg`、`src/locus.mbt`、`.deps/delta` 或任何仓库根级共享文件。
- **理由**：遵守 `Q-03` 并行 worktree 强隔离边界与 `AGENTS.md` 单向分层铁律，确保与并行开发的 `Q-02`（`src/primitive/`）合入 `main` 零冲突。
- **证据位置**：`docs/locus-spatial-damage/evidence/d0/env-and-math-api.txt`、`prompt/locus.md` Q-03 正文。
- **被否替代方案**：将索引与脏区塞进单文件（难以清晰维护两套独立算法与单测）；或在 `src/locus.mbt` 提前导出（直接违反并行边界并引发与 `Q-02` 的合并冲突）。
- **若错的返工后果**：修改根包或 `src/math/` 会破坏与 `Q-02` 的隔离契约并在 PR 合并时制造冲突。

### D-02：`SpatialIndex` 纯数组槽位布局、ABA 安全映射与零空矩形不变量
- **结论**：
  - 内部树节点存放在平面数组 `nodes : Array[BvhNode]` 中，节点间仅通过 `Int32` 下标（`parent`、`left`、`right`，空哨兵 `NULL_NODE = -1`）关联，辅以空闲槽位栈 `free_list : Array[Int32]`，彻底杜绝任何对象间双向强引用环（Perceus 零泄漏）。
  - 活跃句柄到叶节点下标的映射采用 `id_to_leaf : Map[@math.SceneNodeId, Int32]`：`SceneNodeId` 已派生 `Eq` + `Hash` 并包含 `(index, gen)`，可天然区分同槽位复用前后的不同代数句柄（防 ABA），同时对稀疏大索引句柄保持 `O(active_count)` 内存开销。
  - 公开接口：
    - `SpatialIndex::new() -> SpatialIndex`
    - `upsert(self, id : @math.SceneNodeId, world_aabb : @math.Rect) -> Bool`：若 `!id.is_valid()` 直接返回 `false`（`last_update_visited = 0`）；若 `world_aabb.is_empty()` 则若 `id` 已存在则移除旧叶节点并返回 `true`，否则返回 `false`（`last_update_visited = 0`）；若 `id` 已存在且 `existing_aabb == world_aabb` 则 `O(1)` 短路返回 `false`（`last_update_visited = 0`）；否则执行增量插入或移除重插并返回 `true`。
    - `remove(self, id : @math.SceneNodeId) -> Bool`、`get_aabb(self, id : @math.SceneNodeId) -> @math.Rect?`、`contains(self, id : @math.SceneNodeId) -> Bool`、`active_count(self) -> Int32`、`is_empty(self) -> Bool`、`clear(self) -> Unit`、`root_bounds(self) -> @math.Rect`。
  - 叶节点直接存储精确 `world_aabb`（不做 fat-AABB 膨胀），确保 `get_aabb`、`query_point`/`query_rect` 边界与 `validate_invariants()` 严格一致。
- **理由**：纯整数下标数组无循环引用，Perceus 下无需任何手动破环；`Map[SceneNodeId, Int32]` 兼容任意稀疏或高频复用句柄；精确 AABB 让不变量检查与查询语义零歧义。
- **证据位置**：`docs/locus-spatial-damage/evidence/d0/env-and-math-api.txt`、`src/math/downstream_test.mbt`（已验证 `Map[@math.SceneNodeId, ...]` 用法）。
- **被否替代方案**：使用对象引用双向指针树（违反 Perceus 零强引用环铁律）；使用按 `id.index()` 直接索引的数组（遇到稀疏大 `index` 会造成巨额内存浪费，且需额外维护代数表复制 `Map` 已具备的语义）。
- **若错的返工后果**：双向对象引用会造成 Perceus 泄漏；空矩形进入树中会污染祖先 `union` 包围盒导致查询与不变量失效。

### D-03：SAH 贪心下降 + AVL 平衡旋转 BVH、查询语义与诊断自检
- **结论**：
  - **插入策略（贪心 SAH 下降 + 高度决胜）**：以 2D 周长 `Rect::perimeter()` 作为表面积启发式（SAH）度量。自根节点下降选择最佳兄弟节点：在每个内部节点计算停在当前节点的代价 `cost = 2.0 * combined.perimeter()`、向下传递的增量代价 `inheritance_cost = 2.0 * (combined.perimeter() - node.aabb.perimeter())`，以及分别下降到左/右子树的代价（叶节点为 `combined_child.perimeter() + inheritance_cost`，内部节点为 `combined_child.perimeter() - child.aabb.perimeter() + inheritance_cost`）；若停在当前节点更优则停止，否则选择代价更低的子树（代价相等时优先选择 `height` 更低的子树以在全重叠极端场景下保持平衡）。每次下降严格只走一条根到叶路径，保证最坏情况下插入访问节点数严格为 `O(height)`。
  - **平衡旋转与自底向上重算**：插入新父节点或移除叶节点后，沿祖先链向上执行标准 Box2D/AVL 高度平衡旋转（当 `|height(left) - height(right)| > 1` 时按较高子树中更高孙子方向执行旋转并更新父子下标、高度与精确 `left.aabb.union(right.aabb)`），将树高稳定控制在 `O(log N)`。
  - **查询与诊断**：
    - `query_point(self, pt : @math.Vec2) -> Array[@math.SceneNodeId]` 与 `query_point_each(self, pt : @math.Vec2, f : (@math.SceneNodeId) -> Unit) -> Unit`：采用显式 `Array[Int32]` 迭代栈（无递归栈溢出风险），非有限 `pt` 或空树立即返回（`last_query_visited = 0`）；按 `Rect::contains_point(pt)` 剪枝并在叶节点输出匹配 `SceneNodeId`。
    - `query_rect(self, region : @math.Rect) -> Array[@math.SceneNodeId]` 与 `query_rect_each(self, region : @math.Rect, f : (@math.SceneNodeId) -> Unit) -> Unit`：`region.is_empty()` 或空树立即 `O(1)` 返回（`last_query_visited = 0`）；按 `Rect::intersects(region)` 剪枝并在叶节点输出匹配 `SceneNodeId`。
    - 诊断接口：`last_query_visited_nodes(self) -> Int32`、`last_update_visited_nodes(self) -> Int32`、`tree_height(self) -> Int32`（空树返回 `0`，单叶返回 `1`，一般为 `nodes[root].height + 1`）。
    - 结构自检 `validate_invariants(self) -> Bool`：完整校验 `active == id_to_leaf.length()`、空树 `root == -1`、非空树根节点 `parent == -1`、从 `root` 出发无环遍历、每节点 `!aabb.is_empty()` 且 `height >= 0`、叶节点 `left == -1 && right == -1 && height == 0 && node_id.is_valid() && id_to_leaf.get(node_id) == Some(idx)`、内部节点左右下标有效互异且 `parent` 回指一致、`height == 1 + max(left.height, right.height)`、`aabb == left.aabb.union(right.aabb)` 且 `node_id.is_none()`、总叶节点数等于 `active` 且总可达节点数 + `free_list.length() == nodes.length()`。
- **理由**：相较无界分支定界（在大量重叠大矩形下可能退化遍历整棵树），贪心 SAH + 高度决胜 + AVL 旋转在所有分布（均匀网格、嵌套层次、完全重叠）下严格保证 `O(log N)` 插入/更新访问数与紧致查询剪枝。
- **证据位置**：`prompt/locus.md` Q-03 正文、`docs/locus-spatial-damage/evidence/d0/env-and-math-api.txt`。
- **被否替代方案**：无界优先队列分支定界 SAH（面对 10,000 个全重叠大框含一个小框时 `lower_bound < best_cost` 会退化为 `O(N)`）；无旋转静态插入（按坐标有序插入时树退化为链表，查询和更新均退化为 `O(N)`）。
- **若错的返工后果**：一旦在某类布局下退化为 `O(N)`，将违反核心目标 1 并在 `10,000+` 节点压力测试中失败。

### D-04：`DamageConfig` 参数净化与 `DamageTracker` 帧内收集语义
- **结论**：
  - `DamageConfig`（`#derive(Eq, Debug)`，全部字段 `priv`）：
    - `max_rects : Int32`（默认 `16`，入参 `< 1` 钳制为 `1`）；
    - `bloat_limit : Double`（默认 `1.25`，入参非有限或 `< 1.0` 规范为 `1.0`）；
    - `slack : Double`（默认 `64.0`，入参非有限或 `<= 0.0` 规范为 `0.0`，杜绝 `NaN` 与 `-0.0`）。
    - 提供 `DamageConfig::default()`、`DamageConfig::new(max_rects : Int32, bloat_limit : Double, slack : Double) -> DamageConfig`、构建辅助 `with_max_rects` / `with_bloat_limit` / `with_slack` 与只读访问器 `max_rects()` / `bloat_limit()` / `slack()`。
  - `DamageTracker`：
    - 提供 `DamageTracker::new(config? : DamageConfig) -> DamageTracker`（缺省取 `DamageConfig::default()`）、`config(self) -> DamageConfig`、`is_empty(self) -> Bool`、`is_full_viewport(self) -> Bool`、`pending_count(self) -> Int32`、`clear(self) -> Unit`。
    - `record_dirty_rect(self, rect : @math.Rect) -> Unit`：若 `!rect.is_empty()` 则加入 `pending`（空矩形直接忽略）。
    - `record_removal(self, old_aabb : @math.Rect) -> Unit`：将非空卸载墓碑区加入 `pending`。
    - `record_transition(self, old_aabb : @math.Rect?, new_aabb : @math.Rect?) -> Unit`：将 `None` 规范化为 `Rect::empty()`，若 `old_r == new_r` 则零记录立即返回；否则对非空 `old_r` 与非空 `new_r` 分别调用 `record_dirty_rect`。
    - `mark_full_viewport(self) -> Unit`：置 `full_viewport = true`（不丢弃已有 `pending`，以便在未传 `viewport` 调用 `flush()` 时仍能优雅回退输出已有待合并脏区而不丢失记录；传入 `Some(vp)` 时直接以裁剪后整视口 `[vp]` 或空视口 `[]` 覆盖）。
- **理由**：`Eq` 结构体在构造边界杜绝 `NaN` 符合跨仓铁律；`record_transition` 严格区分新旧双区确保移动/缩放/隐藏零幽灵像素且不变更零脏区。
- **证据位置**：`docs/l2-architecture-and-seam-contract.md` 第 2 节、`prompt/locus.md` Q-03 正文。
- **被否替代方案**：`mark_full_viewport` 立即清空 `pending`（若调用方随后以 `flush()` 无视口调用会意外丢弃之前记录的脏矩形）；允许 `bloat_limit = NaN`（破坏 `Eq` 且使比较条件静默为 `false`）。
- **若错的返工后果**：旧区未记录会导致下游 `SceneGraph` 帧锁存残影；无视口 `mark_full_viewport` 丢记录会导致隐藏漏绘。

### D-05：`DamageTracker::flush(viewport?)` 视口裁剪、确定性受控膨胀合并与有界最小浪费压缩
- **结论**：
  - `flush(self, viewport? : @math.Rect) -> Array[@math.Rect]` 执行前立即接管当前帧 `pending` 与 `full_viewport` 并将内部状态清空复原（保证任何早退路径 `flush` 后队列均为空）。
  - **视口裁剪与全屏/静态帧快路径**：
    - 若 `viewport` 为 `Some(vp)` 且 `vp.is_empty()`，直接返回 `[]`。
    - 若 `was_full` 为 `true` 且 `viewport` 为 `Some(vp)`，直接返回 `[vp]`。
    - 否则过滤掉所有空矩形；若 `viewport` 为 `Some(vp)` 则对每个候选矩形取 `r.intersection(vp)` 并丢弃空结果（完全屏外变更直接丢弃）。若结果为空，直接返回 `[]`（静态帧零输出）。
  - **确定性受控膨胀合并（Phase A）**：
    - 先按 `(min_x, min_y, max_x, max_y)` 升序对视口内候选矩形排序，确保结果与调用顺序无关、三后端 100% 确定性。
    - 定义合并判定 `should_merge(a, b, cfg)`：`a.intersects(b)` 或 `a.contains_rect(b)` 或 `b.contains_rect(a)` 或 `union.area() <= (a.area() + b.area()) * cfg.bloat_limit() + cfg.slack()`（同时处理同边贴合或紧邻小块；其中 `4K` 双角 `(10, 10, 2, 18)` 与 `(3800, 2130, 16, 16)` 的 `union.area() = 8,129,616 >> (36 + 256) * 1.25 + 64 = 429`，绝不合并）。
    - 逐个增量并入工作集 `merged`：先在 `merged` 中找满足 `should_merge` 且新增浪费面积 `waste(a, b) = union.area() - (a.area() + b.area() - a.intersection(b).area())` 最小的项合并（并级联检查合并后的新矩形是否与 `merged` 中其余项满足 `should_merge`，直至无新增受控合并）；若工作集在单帧海量离散输入下超过安全工作上限 `work_cap = max(cfg.max_rects() * 2, 32)`，先执行一步最小浪费成对压缩防止 `O(K^3)` 退化。
  - **有界最大矩形数最小浪费贪心合并（Phase B）**：
    - 当 `merged.length() > cfg.max_rects()` 时，循环寻找全局成对 `(i, j)`（`0 <= i < j < merged.length()`）中净面积浪费 `waste(i, j) = union.area() - (area_i + area_j - inter_area)` 最小的一对（并列时优先总面积 `union.area()` 更小者，再按索引序确定性决胜），合并为 `merged[i].union(merged[j])` 并移除 `merged[j]`（随后顺带吸收任何被新矩形覆盖或满足 `should_merge` 的项），直至 `merged.length() <= cfg.max_rects()`。
  - 最终按 `(min_x, min_y, max_x, max_y)` 升序排列返回。因为每次合并仅以 `a.union(b)` 替换 `(a, b)`，数学上恒满足**全覆盖不变量**：每个视口内原始输入脏矩形均完全被至少一个输出脏矩形包含（`exists out in result: out.contains_rect(clipped_in)`），零像素漏报。
- **理由**：在 `<= max_rects` 时严格只做受控膨胀合并（彻底杜绝 4K 双角全屏退化），在 `> max_rects` 时最小浪费贪心收敛至有界输出且在极端大输入帧下保持可控耗时，且严格保覆盖、确定性有序。
- **证据位置**：`prompt/locus.md` Q-03 正文、`docs/locus-math-geometry/locus-math-geometry.md`（`Rect::intersection`/`union`/`contains_rect`/`area` 语义）。
- **被否替代方案**：无条件合并所有矩形为单一外接大盒（4K 双角更新会退化为 800 万像素全屏重绘，直接违反核心目标 2）；仅合并严格相交矩形而不做 `max_rects` 压缩（单帧千个散点变更会产出无界脏矩形数组，拖垮下游渲染提交）。
- **若错的返工后果**：4K 双角退化或像素漏报会直接导致核心目标 2 验收失败并引发下游渲染残影。

## 4. 风险清单

| 编号 | 不确定的量 | 依赖它的决定 | 消除方式与分支 | 状态 |
|---|---|---|---|---|
| `R-01` | `src/math/` 现有公开接口（`SceneNodeId`、`Rect`、`Vec2`）是否完整支撑 `src/spatial/` 而无需改动 `src/math/` | `D-01`、`D-02`、`D-05` | 立项期义务：核查 `src/math/pkg.generated.mbti` 与 `src/math/rect.mbt`。已确认全部所需符号与半开/严格相交语义完备（证据 `evidence/d0/env-and-math-api.txt`）。 | 已退休 |
| `R-02` | 干净克隆运行 `bash scripts/ci.sh` 与 GitHub PR CI 环境是否就绪 | 验收契约 1–3 | 立项期义务：检查 `.github/workflows/ci.yml`、`gh auth status`，并在临时干净克隆运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`。已三后端全绿（冷运行 `1908 ms`；证据 `evidence/d0/env-and-math-api.txt`、`evidence/d0/clean-clone-ci.txt`）。 | 已退休 |
| `R-03` | `10,000+` 节点分布画布下，贪心 SAH + AVL 平衡旋转 BVH 在 `native`/`js`/`wasm-gc` 三后端的节点访问次数与执行耗时是否同时满足次线性与高速门禁要求 | `D-02`、`D-03` | 排入 `M-01`：在 `src/spatial/spatial_index_test.mbt` 构造 `>= 10,000` 个网格与集群分布节点，实测断言局部单节点 `upsert` 访问数 `< 200`、`64 × 64` 局部视口 `query_rect` 访问数 `< 300`、`validate_invariants() == true`，并在三后端跑通 `bash scripts/ci.sh`。分支：若特定分布访问数超标或 `wasm-gc` 耗时过高，调优 SAH 决胜/旋转或迭代栈复用，不放宽次线性与不变量标准。 | 开放 |
| `R-04` | `src/spatial/` 公开 API 是否完整覆盖下游 `Q-04`（`SceneGraph`）、`Q-05`（`hit_test`）、`Q-06`（`DisplayList`）零修改消费需求，且与并行分支 `Q-02` 合入 `main` 时零冲突 | `D-01`..`D-05` | 排入 `M-02`（编写黑盒下游消费测试 `downstream_test.mbt` 并逐项核查 `pkg.generated.mbti`）与 `M-03`（`git merge origin/main` + PR CI + `origin/main` 干净克隆 `bash scripts/ci.sh` 复验）。分支：若发现下游所需纯只读访问器缺失，在 `M-02` 补齐；若 `origin/main` 已有 `Q-02` 合入，验证仅因独立目录完全无冲突合并。 | 开放 |

## 5. 验收契约

本任务全部为 **A 类**确定性契约；三份契约共享仓库权威三后端门禁 `bash scripts/ci.sh`（执行前设置 `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH"`，临时干净克隆透传 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）。

### 契约 1（对应核心目标 1：`SpatialIndex` 零引用环增量动态空间索引）
- **人口权威来源**：`src/spatial/pkg.generated.mbti` 中全部 `SpatialIndex` 公开符号 + `src/spatial/spatial_index_test.mbt` 全量测试集 + `scripts/ci.sh` 扫描的全部 `src/**/moon.pkg` 子包。
- **信任基**：MoonBit 1.0 编译器与 `native`/`js`/`wasm-gc` 三后端运行时、`scripts/ci.sh` 门禁脚本、已验收合入 `main` 的 `src/math/` 子包。
- **未知即失败**：任一后端编译警告、未追踪或漂移的 `.mbti`、不变量检查失败、访问计数超标或测试失败均直接判失败。
- **残余容忍**：`0`（与 Task 价值判断一致）。
- **资格化方式**：
  - 正向：黑盒测试覆盖 `new`/`upsert`/`remove`/`get_aabb`/`contains`/`active_count`/`clear`/`query_point`/`query_rect`/`validate_invariants`/访问计数诊断；小规模与随机序列与全量扫描真值 100% 等价；`>= 10,000` 节点画布下局部 `upsert` 与 `64 × 64` 局部 `query_rect` 次线性访问次数断言。
  - 负向：无效句柄、空矩形（移除旧节点且不污染树）、未变更 `upsert` `O(1)` 零访问短路、空区域 `query_rect` `O(1)` 零访问返回 `[]`、非有限点 `query_point` 返回 `[]`、高频删除与 `clear` 后 `validate_invariants()` 与零残留核验。
- **立项期真实切片运行**：
  - 切片：在当前基线 `9cada3f` 的临时干净克隆上运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 及工作树热运行（证据 `docs/locus-spatial-damage/evidence/d0/clean-clone-ci.txt`）。
  - 计数：通过 `29/29`（`native`/`js`/`wasm-gc` 各 `29`），失败 `0`，未知 `0`（当前 `src/spatial/` 尚未创建，成员待 `M-01` 实现后纳入同一门禁人口）。
  - 单位成本：干净克隆冷运行 `1908 ms`；工作树热运行 `289 ms`（实际处理成员 `29` 个测试 × 3 后端 = `87` 次测试执行）。

### 契约 2（对应核心目标 2：`DamageConfig` 与 `DamageTracker` 有界多矩形脏区合并）
- **人口权威来源**：`src/spatial/pkg.generated.mbti` 中全部 `DamageConfig` / `DamageTracker` 公开符号 + `src/spatial/damage_tracker_test.mbt` 全量测试集 + `scripts/ci.sh` 三后端门禁。
- **信任基**：同契约 1。
- **未知即失败**：同契约 1。
- **残余容忍**：`0`（与 Task 价值判断一致）。
- **资格化方式**：
  - 正向：静态帧返回 `[]`；位移/缩放/显隐/卸载同时覆盖新旧双区；视口裁剪与全屏标记；4K（`3840 × 2160`）双角微更新 `(10, 10, 2, 18)` 与 `(3800, 2130, 16, 16)` 保持 2 个独立脏矩形且总重绘面积 `< 1000 px²`；重叠/邻近块受控合并；超出 `max_rects` 时最小浪费贪心收敛至 `<= max_rects` 且数学验证全部视口内原始脏矩形均被输出矩形集合完整覆盖；`flush` 后状态清空。
  - 负向：空矩形、相等 `old_aabb == new_aabb` 零记录、空视口返回 `[]`、完全屏外变更返回 `[]`、`DamageConfig` 非法 `NaN`/`Infinity`/负值/零 `max_rects` 规范化、海量离散脏矩形不退化崩溃或超时。
- **立项期真实切片运行**：共享契约 1 实测切片（`29/29` 通过，`0` 失败，`0` 未知；冷运行 `1908 ms`，热运行 `289 ms`；证据 `docs/locus-spatial-damage/evidence/d0/clean-clone-ci.txt`）。

### 契约 3（对应核心目标 3：并行隔离边界、下游消费完备与 `origin/main` 干净合入）
- **人口权威来源**：`git diff <merge-base>..HEAD --name-only` 全部改动文件 + `src/spatial/moon.pkg` + `src/spatial/pkg.generated.mbti` + `src/spatial/downstream_test.mbt` + GitHub PR Checks（`ubuntu-latest` / `macos-latest`）+ `origin/main` 干净克隆全量 `bash scripts/ci.sh`。
- **信任基**：同契约 1，加 GitHub Actions `.github/workflows/ci.yml` 与 Git 历史完整性。
- **未知即失败**：改动越界、`.deps/delta` 脏状态、`.mbti` 漂移、PR Check 未绿或 `origin/main` 干净克隆门禁失败均判失败。
- **残余容忍**：`0`（与 Task 价值判断一致）。
- **资格化方式**：
  - 边界检查：仅修改 `src/spatial/` 与 `docs/locus-spatial-damage/`（合入最新 `origin/main` 带来的主干提交除外）；`src/spatial/moon.pkg` 仅依赖 `fluxionlab/locus/math`；零 `extern "js"` / `extern "C"`。
  - 下游消费：`src/spatial/downstream_test.mbt` 端到端演练 `Q-04`（帧提交增量 `SpatialIndex` + `DamageTracker` 联动）、`Q-05`（指针空间剪枝查询）与 `Q-06`（脏矩形消费与静态帧零绘制）。
  - 合入验证：PR 合并至 `main` 后，验收者从 `origin/main` 建立干净克隆并执行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 三后端零警告全绿。
- **立项期真实切片运行**：共享契约 1 实测切片（`29/29` 通过，`0` 失败，`0` 未知；冷运行 `1908 ms`，热运行 `289 ms`；证据 `docs/locus-spatial-damage/evidence/d0/clean-clone-ci.txt`）。

## 6. 圈计划

### `M-01`（竖切）：`src/spatial/` 子包初始化与 `SpatialIndex` 增量动态空间索引（状态：`待审`）
- **可观察的结果**：建成仅依赖 `fluxionlab/locus/math` 的独立子包 `src/spatial/`，交付纯数组槽位无环 SAH Dynamic AABB Tree `SpatialIndex`、全量黑盒单元测试（含 `10,000+` 节点局部 `upsert` 与 `64 × 64` 局部 `query_rect` 次线性访问计数实测断言及暴力真值对照）与自动生成的 `src/spatial/pkg.generated.mbti`，`bash scripts/ci.sh` 三后端零警告全绿并推送检查点至 `origin locus-spatial-damage`。
- **覆盖的 Task 要求**：`REQ-01`、`REQ-02`、`REQ-03`。
- **前置里程碑**：无。
- **验收命令**：
  - `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（于最后提交的干净克隆上执行）
  - 静态核查 `src/spatial/moon.pkg` 仅依赖 `fluxionlab/locus/math`、无 `extern`、`git diff 9cada3f..HEAD --name-only` 仅含 `src/spatial/` 与 `docs/locus-spatial-damage/`。
- **退休的风险**：`R-03`。
- **进度量**：`requirements_verified(up)`（`0 -> 3`）。
- **估算圈数及依据**：`1` 圈（引用 `Q-01` 实测单位成本：工作者 `~5.0 min / 步` 交付 ~500 行纯 MoonBit 代码与测试、验收者 `~2.5 min / 圈` 含干净克隆 `1.9 s` 冷跑 `ci.sh`）。
- **量反映不了的完成条件**：`10,000+` 节点下局部单节点 `upsert` 访问节点数 `< 200` 且 `64 × 64` 局部视口 `query_rect` 访问节点数 `< 300`；高频增删改移后 `validate_invariants()` 恒为 `true`；分支已推送至 `origin locus-spatial-damage`。
- **初始步划分**：
  - `M-01 / Step 1`：新建 `src/spatial/moon.pkg`、`src/spatial/spatial_index.mbt`、`src/spatial/spatial_index_test.mbt`，运行 `bash scripts/update-mbti.sh` 与 `bash scripts/ci.sh`，自查并推送检查点至 `origin locus-spatial-damage`，标 `M-01` 为 `待审`。

### `M-02`：`DamageConfig` / `DamageTracker` 有界多矩形脏区合并与下游消费核验（状态：`开放`）
- **可观察的结果**：在 `src/spatial/` 交付 `DamageConfig`、`DamageTracker`（`src/spatial/damage_tracker.mbt`）、全量脏区合并黑盒测试（`src/spatial/damage_tracker_test.mbt`）与下游 `Q-04`/`Q-05`/`Q-06` 消费模式测试（`src/spatial/downstream_test.mbt`），更新并零漂移提交 `src/spatial/pkg.generated.mbti`，`bash scripts/ci.sh` 三后端零警告全绿并推送检查点至 `origin locus-spatial-damage`。
- **覆盖的 Task 要求**：`REQ-04`、`REQ-05`、`REQ-06`（下游消费与 `.mbti` 部分）。
- **前置里程碑**：`M-01`。
- **验收命令**：
  - `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（于最后提交的干净克隆上执行）
  - 静态核查边界纯净与下游消费完备性。
- **退休的风险**：无（`R-04` 下游消费部分在 `M-02` 验证，合并零冲突部分在 `M-03` 最终退休）。
- **进度量**：`requirements_verified(up)`（`3 -> 5`）。
- **估算圈数及依据**：`1` 圈（引用 `Q-01` 实测单位成本：工作者 `~5.0 min / 步`、验收者 `~2.5 min / 圈`）。
- **量反映不了的完成条件**：4K（`3840 × 2160`）双角微更新严格输出 `2` 个独立脏矩形且总重绘面积 `< 1000 px²`；静态帧与屏外变更严格返回 `[]`；超 `max_rects` 压缩后输出数量 `<= max_rects` 且 100% 覆盖全部视口内原始脏矩形；分支已推送至 `origin locus-spatial-damage`。
- **初始步划分**：
  - `M-02 / Step 1`：实现 `src/spatial/damage_tracker.mbt`、`src/spatial/damage_tracker_test.mbt`、`src/spatial/downstream_test.mbt`，运行 `bash scripts/update-mbti.sh` 与 `bash scripts/ci.sh`，自查并推送检查点至 `origin locus-spatial-damage`，标 `M-02` 为 `待审`。

### `M-03`：合并 `origin/main`、PR + GitHub CI 全绿合入 `main` 与干净克隆终验（状态：`开放`）
- **可观察的结果**：将最新 `origin/main` 合并进 `locus-spatial-damage`（`git merge origin/main`，不 rebase，零冲突或按规则解决），本地 `bash scripts/ci.sh` 三后端全绿，推送 `origin locus-spatial-damage` 后执行 `gh pr create --fill`、`gh pr checks --watch` 全绿、`gh pr merge --merge`（不传 `--delete-branch`）合入 `main`，最终由验收者在 `origin/main` 的干净克隆上独立运行 `bash scripts/ci.sh` 核验全部核心目标与约束通过。
- **覆盖的 Task 要求**：`REQ-06`（合入 `main` 与 `origin/main` 干净克隆终验）。
- **前置里程碑**：`M-02`。
- **验收命令**：
  - `git fetch origin && git merge-base --is-ancestor <pr_head_or_branch> origin/main`（核实分支已合入 `origin/main`）
  - 于 `origin/main` 的临时干净克隆目录运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 三后端零警告全绿
  - 核查 PR 状态为 `MERGED`、所有 GitHub Actions CI Checks 通过、`.deps/delta` 零改动。
- **退休的风险**：`R-04`。
- **进度量**：`requirements_verified(up)`（`5 -> 6`）。
- **估算圈数及依据**：`1` 圈（合并/PR/等待双平台 GitHub Actions CI 约 `3–5 min`，验收者于 `origin/main` 干净克隆终验约 `2–3 min`）。
- **量反映不了的完成条件**：PR 在 GitHub 上状态为 `MERGED`；`origin/main` 干净克隆上 `bash scripts/ci.sh` 在 `native`/`js`/`wasm-gc` 三后端 100% 通过且零警告；本地 worktree 未切回 `main` 且工作树干净。
- **初始步划分**：
  - `M-03 / Step 1`：执行 `git fetch origin && git merge origin/main`、`bash scripts/ci.sh`、`git push -u origin locus-spatial-damage`、`gh pr create --fill`、`gh pr checks --watch`、`gh pr merge --merge`，采集 PR 与 CI 证据至 `evidence/cycle-3/`，标 `M-03` 为 `待审`。

## 7. 估算与硬预算

- **预计总圈数 `C = 3`**：
  - 实测单位成本参考（来自本仓上一个任务 `docs/locus-math-geometry/retro.md` 终止总结与本任务 `d0` 基线实测）：
    - 干净克隆冷运行 `bash scripts/ci.sh`：`1.9 s`（工作树热运行 `0.29 s`）。
    - 工作者实测单位成本：`~5.0 min / 步`（每步交付 450–600 行纯 MoonBit 代码与全量黑盒测试）。
    - 验收者实测单位成本：`~2.5 min / 圈`（含干净克隆全量门禁与独立对抗性核验）。
    - 历史运行期复评频率：`0.0`（`0/2`）。
  - 假设与核对点：假设 `M-01`（`SpatialIndex`）、`M-02`（`DamageTracker` + 下游消费测试）、`M-03`（合入 `main` + PR CI）各需 `1` 圈，总计 `3` 圈（预计总活动墙钟约 `25–35 min`）；每圈结束由验收者按实测耗时与命中率核对。
- **用户硬预算**：
  - 付费验证上限：`0 美元`（来源：Task「价值判断」；当前已用量：`0 美元`）。
  - 圈数与时间硬上限：无硬性限制（超过 `C` 不触发停止）。
