# locus-spatial-damage 验收记录

## 未闭合缺陷

无（首次立项独立评审已通过，尚未进入实现圈）。

## 根因与范围

无（尚未产生缺陷卡片）。

## 下一步要达成的结果

- **目标里程碑与步**：`M-01 / Step 1`（竖切片：新建 `src/spatial/` 子包与 `SpatialIndex` 增量动态空间索引，退休 `R-03`，覆盖 `REQ-01`、`REQ-02`、`REQ-03`）。
- **要成立的不变量与判定标准**：
  1. **隔离边界与纯 MoonBit（`REQ-01`）**：仅新建或修改 `src/spatial/` 与 `docs/locus-spatial-damage/`；`src/spatial/moon.pkg` 仅依赖 `fluxionlab/locus/math`（无 `fluxionlab/delta` 或其他内部包依赖），源码零 `extern "js"`、零平台专有 `extern "C"`；严禁改动 `src/math/`、`src/moon.pkg`、`src/locus.mbt`、`.deps/delta` 及根级共享文件。
  2. **无环槽位与生命周期语义（`REQ-02`）**：`SpatialIndex` 仅使用纯数组槽位与整数索引维护节点关系（零节点对象双向强引用环）；完整提供 `new`、`upsert`、`remove`、`get_aabb`、`contains`、`active_count`、`is_empty`、`clear`、`root_bounds`；传入无效句柄（`!id.is_valid()`）安全忽略返回 `false` 且零访问；传入空矩形（`world_aabb.is_empty()`）自动移除已存在旧叶节点或忽略，绝不将空矩形插入树中污染祖先包围盒；已存在节点新旧包围盒相等时 `O(1)` 短路跳过返回 `false` 且零树节点访问；区分同槽位不同代数句柄（防 ABA）。
  3. **查询精度、结构自检与次线性复杂度（`REQ-03`、`R-03`）**：`query_point` / `query_point_each` 对齐 `Rect::contains_point`（半开区间，非有限点立即返回空且零访问），`query_rect` / `query_rect_each` 对齐 `Rect::intersects`（严格相交，空区域立即 `O(1)` 返回空且零访问）；小规模、边界与随机增删改移序列查询结果与全量扫描真值 100% 一致；高频增删改移与 `clear` 后 `validate_invariants() == true` 且空闲槽位零泄漏；在 `>= 10,000` 个分布节点（含网格与集群分布，另建议覆盖重叠分布）画布上实测验证局部单节点 `upsert` 树节点访问数 `< 200`、`64 × 64` 局部视口 `query_rect` 树节点访问数 `< 300`，并在 `native` / `js` / `wasm-gc` 三后端全部通过。
  4. **接口生成、检查点与状态更新**：通过 `bash scripts/update-mbti.sh` 自动生成并纳入提交 `src/spatial/pkg.generated.mbti`；输出证据至 `docs/locus-spatial-damage/evidence/cycle-1/`；完成自查、检查点提交并推送至 `origin locus-spatial-damage`；全部条件满足时将 `M-01` 标为 `待审` 并填写末尾「工作者提案」与 `retro.md`。
- **下一圈可二元判定的预期（Cycle 1）**：
  1. **推进预期**：`M-01 / Step 1` 交付 `src/spatial/{moon.pkg,spatial_index.mbt,spatial_index_test.mbt,pkg.generated.mbti}`，包含 `10,000+` 节点局部 `upsert`（`< 200` 访问）与 `64 × 64` `query_rect`（`< 300` 访问）次线性实测断言、暴力真值对照与 `validate_invariants()` 核验，落盘证据至 `evidence/cycle-1/`，将 `M-01` 标为 `待审`。
  2. **门禁预期**：在最后一次提交的干净克隆上运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 100% 通过且零警告，`.mbti` 零漂移，`git diff 9cada3f..HEAD --name-only` 仅含 `src/spatial/` 与 `docs/locus-spatial-damage/`，`.deps/delta` 零改动，分支已推送至 `origin locus-spatial-damage`。
- **预计投入**：工作者 `~4–6 min`，验收者 `~2–3 min`。

## 门禁

- **当前应红（尚未创建）**：`src/spatial/moon.pkg` 与 `src/spatial/spatial_index_test.mbt`（`REQ-01`–`REQ-03`）。
- **完成应绿**：
  - `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（干净克隆下 `native` / `js` / `wasm-gc` 三后端全量零警告通过，含 `src/spatial/` 全部测试）
  - 静态边界核查：`src/spatial/moon.pkg` 仅依赖 `fluxionlab/locus/math`；无 `extern`；`git diff 9cada3f..HEAD --name-only` 仅限 `src/spatial/` 与 `docs/locus-spatial-damage/`；已推送 `origin locus-spatial-damage`。
- **不得退化**：基线 `src/math/` 全部 `29/29` 测试在三后端保持 100% 通过，`.deps/delta` 零改动。

## 工作者提案

- **本步做了什么**：
  - 新建独立子包 `src/spatial/`（`src/spatial/moon.pkg` 仅依赖 `"fluxionlab/locus/math"`，100% 纯 MoonBit，零 `extern`）。
  - 在 `src/spatial/spatial_index.mbt` 实现纯数组槽位无环 SAH 贪心下降（高度决胜）+ AVL 高度平衡旋转动态 BVH `SpatialIndex`，完整交付 `new`、`upsert`、`remove`、`get_aabb`、`contains`、`active_count`、`is_empty`、`clear`、`root_bounds`、`query_point`、`query_point_each`、`query_rect`、`query_rect_each`、`last_query_visited_nodes`、`last_update_visited_nodes`、`tree_height`、`validate_invariants`。
  - 在 `src/spatial/spatial_index_test.mbt` 与 `src/spatial/spatial_index_wbtest.mbt` 新增 11 个测试（9 个黑盒 + 2 个白盒），覆盖空态/单节点/清空、无效句柄/空矩形/非有限矩形过滤与 `O(1)` 未变更短路、`GenArena` 槽位复用 ABA 防护、半开 `query_point` 与严格 `query_rect` 边界、800 步随机增删改移查询与暴力真值 100% 对照、4 组 `10,000` 节点规模压测（均匀网格、10 集群、10,000 全重叠相同 AABB + 2,000 单调排序、`10,000` 随机动态变动 + 远端离群节点）均断言局部 `upsert`/`remove` `< 200` 访问与 `64 × 64` `query_rect` `< 300` 访问，以及 `free_list` 零槽位泄漏与 `validate_invariants()` 9 类损坏态负向拒绝验证。
  - 通过 `bash scripts/update-mbti.sh` 自动生成 `src/spatial/pkg.generated.mbti`，全量 `bash scripts/ci.sh` 在 `native`/`js`/`wasm-gc` 三后端 `40/40` 全部通过且零警告（热运行 `~1.4 s`）。
  - 检查点提交：`54e67b3c03daf1c862be9c14ce091f7ecb97b678`（代码与 `.mbti`），随后附 `docs/locus-spatial-damage/` 记录提交并推送至 `origin locus-spatial-damage`；已在 `docs/locus-spatial-damage/locus-spatial-damage.md` 中将 `M-01` 标为 `待审`。
- **实际投入**：~7 min（含实现、三后端全量验证、白盒负向自查与证据落盘）。
- **对照预期的完成情况**：
  1. 隔离边界与纯 MoonBit（`REQ-01`）：已完成，仅新建 `src/spatial/` 与更新 `docs/locus-spatial-damage/`，`src/spatial/moon.pkg` 仅导入 `fluxionlab/locus/math`，零 `extern`，`.deps/delta` 零改动（证据 `docs/locus-spatial-damage/evidence/cycle-1/boundary-and-static-check.txt`）。
  2. 无环槽位与生命周期语义（`REQ-02`）：已完成，纯 `Int32` 索引槽位 + `free_list` 零泄漏 + `Map[SceneNodeId, Int32]` ABA 防护 + 空矩形/无效句柄过滤 + 未变更 `O(1)` 零访问短路。
  3. 查询精度、结构自检与次线性复杂度（`REQ-03`、`R-03`、`L-01`）：已完成，三后端 `native`/`js`/`wasm-gc` 全部 `40/40` 通过（其中 `src/spatial/` 11/11，原 `src/math/` 29/29 零退化），覆盖 `10,000` 节点多分布次线性断言与 `validate_invariants()` 正/负向验证（证据 `docs/locus-spatial-damage/evidence/cycle-1/ci-three-targets.txt`）。
  4. 接口生成、检查点与状态更新：已完成 `.mbti` 生成与零漂移校验、证据落盘、`M-01` 标为 `待审`、提交并推送至 `origin locus-spatial-damage`。
- **进度量的本步值及来源**：建议由验收者复验后将 `requirements_verified(up)` 由 `0` 更新至 `3`（覆盖 `REQ-01`、`REQ-02`、`REQ-03`）并退休风险 `R-03`（证据：`docs/locus-spatial-damage/evidence/cycle-1/ci-three-targets.txt`、`docs/locus-spatial-damage/evidence/cycle-1/boundary-and-static-check.txt`）。
- **下一步提案及理由**：若验收者复验通过 `M-01`，下一步推进 `M-02 / Step 1`（实现 `src/spatial/damage_tracker.mbt`、`src/spatial/damage_tracker_test.mbt`、`src/spatial/downstream_test.mbt` 及 `.mbti` 更新，覆盖 `REQ-04`、`REQ-05` 与 `REQ-06` 下游消费部分），符合既定圈计划且前置依赖已满足。
- **复评或换量提案**：无（决定 `D-01`–`D-03` 与估算均与实测高度吻合，当前进度量准确反映剩余要求）。
- **向主 agent 提过的问题及得到的回答**：无。
