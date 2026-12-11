# locus-scene-graph 验收记录

## 未闭合缺陷

本圈（Cycle 1）对检查点 `6caf57eb72c643e63275e6964cdba7e2ebba936f`（代码提交 `f575510`）执行干净克隆三后端全量复验（`90/90 passed`、零警告）与对抗性审查，在真实实现上复现 **2 项阻塞性实现缺陷**（`M-01` 已恢复为 `开放`，`R-03` 暂不退休）：

### DEF-01：跨父挂载已提交节点至离线父节点时遗漏离树清理（幽灵像素、`SpatialIndex` 残留与过期缓存）
- **现象**：将已在根树提交渲染（非空 `rendered_world_aabb`、已入 `SpatialIndex`、`synced = true`）的节点 `child`（或其多层子树）通过 `reparent(child, detached_parent)`、`append_child(detached_parent, child)` 或 `insert_child(detached_parent, idx, child)` 直接挂载到未连接 `root()` 的离线父节点 `detached_parent` 后，调用 `flush_frame()` 返回空脏区 `[]`（旧像素未发移除墓碑，形成屏幕残影）、`spatial_index_count()` 仍保留该节点（`query_point` 仍命中离线节点）、`rendered_world_aabb(child)` 未清空，且因 `synced` 保持 `true` 而队列已空，`is_effectively_visible(child)` 误返回 `true`，`world_self_transform` / `ancestor_clip_world_aabb` 等亦返回原根树父节点的过期缓存。
- **阻塞判断**：**阻塞（范围内）**。直接违反核心目标 3（零幽灵像素）、`REQ-08`（离树旧渲染区 100% 进入脏区）、`REQ-09`（`SpatialIndex` 空/离树节点及时移除）与 `R-03`，且位于本任务为 `M-01` 新建的 `src/scene/` 代码中。
- **当前失败证据**：`docs/locus-scene-graph/evidence/cycle-1/acceptance-c1.txt`（对抗复现单测在提交 `6caf57e` 干净克隆上失败：`reparent(child, detached_p2)` 后 `flush_frame()` 返回 `[]`，断言 `dmg.length() > 0` 失败）；源码定位 `src/scene/scene_graph.mbt#L325-L344` 与 `src/scene/kinematics.mbt#L645-L648`。

### DEF-02：祖先裁剪下 `set_rect` 仅改变 `rect.size()` 且裁剪后 `rendered_world_aabb` 不变时漏报脏区
- **现象**：当节点已提交渲染且受祖先裁剪约束（如祖先裁剪 `(0, 0, 50, 50)`，节点原 `rect = (0, 0, 100, 50)` 带内描边/圆角/渐变/图片），调用 `set_rect` 仅改变 `rect.size()`（如缩至 `(0, 0, 50, 50)`，保持 `(rect.x, rect.y)` 不变）使得裁剪后 `new_rendered == old_rendered == (0, 0, 50, 50)` 时，`flush_frame()` 返回空脏区 `[]`，漏绘尺寸变化引起的内部像素变更（例如右边框、圆角、渐变或 `ImageFit` 缩放进入可见裁剪视口）。
- **阻塞判断**：**阻塞（范围内）**。直接违反核心目标 3（零幽灵像素）与 `REQ-08`（同框原地视觉变化可靠上报脏矩形），且位于本任务为 `M-01` 新建的 `src/scene/` 代码中。
- **当前失败证据**：`docs/locus-scene-graph/evidence/cycle-1/acceptance-c1.txt`（对抗复现单测在提交 `6caf57e` 干净克隆上失败：`set_rect(child, (0, 0, 50, 50))` 后 `flush_frame()` 返回 `[]`，断言 `[] != [{ x: 0, y: 0, width: 50, height: 50 }]` 失败）；源码定位 `src/scene/scene_graph.mbt#L585-L600` 与 `src/scene/kinematics.mbt#L486-L487,L561-L563`。

## 根因与范围

### DEF-01 卡片明细
- **根因机制与模块**：`状态模型缺维度` · `src/scene`（状态迁移仅将 `remove_child` 视为进入离树态入口，未覆盖经跨父 `insert_child` / `append_child` / `reparent` 直接迁入离线子树的状态迁移维度）。
- **能否在任务基线上复现**：否（`src/scene/` 为本任务新建子包，基线 `056add6` 不存在该子包）。
- **逃逸证明**：在修复前提交 `6caf57e` 上运行工作者声称通过的验收命令 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`，三后端 `90/90` 全部通过；逃逸原因为「没有相关测试」（`kinematics_test.mbt` 仅覆盖了 `remove_child` 离树与同在根树内的 `reparent`，未覆盖跨父迁入离线父节点路径）。
- **逃逸类别**：`B 用例不足`。
- **同类普查**：逐一核查 `src/scene/scene_graph.mbt` 全部 5 个拓扑写入口：`remove_node`（已直接发墓碑并清 `SpatialIndex`，正常）、`remove_child`（已覆盖离树清理，正常）、`insert_child` 跨父分支（**存在本缺陷**）、`append_child` 与 `reparent`（均经由 `insert_child`，属同一根因）。同时须覆盖迁入节点带多层已提交子孙子树及后续该离线父节点挂回根树的完整闭环。
- **补救与复现判断**：首次出现（本里程碑尚无既有缺陷卡片），属局部边界缺失，无需结构性重设计；修复所有将根树节点/子树迁入离线父节点的拓扑路径并补齐对应黑盒测试（含单节点、多层子树、以及后续挂回根树恢复渲染）。
- **阻塞判断依据**：按概念 8，直接导致核心目标 3、`REQ-08`、`REQ-09` 与 `R-03` 不成立，且位于 `M-01` 新建产品代码中，判定阻塞。

### DEF-02 卡片明细
- **根因机制与模块**：`状态模型缺维度` · `src/scene`（`set_rect` 仅将 `rect` 变更归类为变换位移维度，遗漏了 `rect.size()` 变更对节点自身视觉绘制内容的原地重绘维度）。
- **能否在任务基线上复现**：否（`src/scene/` 为本任务新建子包）。
- **逃逸证明**：在修复前提交 `6caf57e` 上运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 三后端 `90/90` 全部通过；逃逸原因为「没有相关测试」（`kinematics_test.mbt` 未覆盖祖先裁剪下原地仅改 `rect.size()` 保持 `rendered_world_aabb` 不变的用例）。
- **逃逸类别**：`B 用例不足`。
- **同类普查**：逐一核查 `src/scene/scene_graph.mbt` 全部 7 个属性写入口：`set_visual`、`set_local_transform`、`set_transform_origin`、`set_scroll_offset`、`set_visible`、`set_z_index` 均已完整覆盖同框原地脏区或无伪脏区语义；仅 `set_rect` 存在 `size` 变更漏报原地脏区缺口（同时供后续 `M-02` 的 `apply_layout` / `apply_layout_by_user_tag` 复用同一语义）。
- **补救与复现判断**：首次出现，与 `DEF-01` 虽同属 `状态模型缺维度 · src/scene`，但二者为两个独立的局部边界缺口，本步一次闭合即可，无需复评；补齐 `rect.size()` 变化时的原地脏区语义及对应黑盒测试。
- **阻塞判断依据**：按概念 8，直接导致核心目标 3 与 `REQ-08` 不成立，且位于 `M-01` 新建产品代码中，判定阻塞。

### 已确立范围与做法偏离核对
- **已独立验证成立**：`REQ-01`（独立子包边界、单向依赖、零 `extern`、`.deps/delta` 零改动）、`REQ-02`（无环 Arena 树、环路拦截、稳定 `z_index`、`ancestors`/`path_from_root`）、`REQ-03` 节点部分（显式/环境 `OwnerScope`、已销毁作用域拒绝、双路径 `RetainedDiagnostics` 归零）、`REQ-07`（双矩阵分裂律、滚动分离、奇异安全求逆、IME `local_to_world_rect`），以及 1,000 节点单叶重算 `== 1`、4K 双角微更新不退化、`Container` 群组 `opacity`/`blend_mode` 脏区与同坐标根树 `reparent` 收缩。当前实测进度 `requirements_verified(up) = 3`（待闭合 `DEF-01`/`DEF-02` 后 `REQ-08`/`REQ-09` 完整确立，推进至 `5`）。
- **做法偏离核对**：工作者在 `M-01` 的 `src/scene/moon.pkg` 暂不导入尚未消费的 `fluxionlab/delta/patch` 与 `fluxionlab/delta/list`（避开 `--deny-warn` 未使用包警告，待 `M-02` 加入），满足 `REQ-01` 与 `D-01` 的单向无环边界目的，予以认可。

## 下一步要达成的结果

- **目标步**：`M-01 / Step 1`（续用同一工作者闭合 `DEF-01` 与 `DEF-02`，不重做已验证成立的部分，完成后重新标 `M-01` 为 `待审`）。
- **要成立的不变量**：
  1. **离线跨父迁移零幽灵像素与状态清零不变量（闭合 `DEF-01`）**：任一已在根树提交渲染的单节点或带多层后代的子树，经 `reparent`、`append_child` 或 `insert_child` 直接迁移到未连接 `root()` 的离线父节点后，调用 `flush_frame()` 必须满足：
     - 原根树内所有被迁出已渲染节点的旧 `rendered_world_aabb` 100% 被返回的脏矩形覆盖；
     - `SpatialIndex` 中不再残留任何被迁出节点或其后代（`spatial_index_count()` 与 `query_point`/`query_rect` 均严格排除）；
     - 被迁出节点及其后代的 `rendered_world_aabb` 与 `subtree_world_aabb` 清空为 `Rect::empty()`，`is_effectively_visible` 返回 `false`，且后续 `world_self_transform` / `world_children_transform` / `ancestor_clip_world_aabb` 等只读查询反映其新离线父链而非旧根树缓存；
     - 原根树父节点至 `root()` 的 `subtree_world_aabb` 精确收缩；
     - 若同帧内再将该离线父节点挂载到 `root()`，或跨帧后再将该离线父节点挂载到 `root()`，整棵子树须正确恢复渲染、空间索引与 `subtree_world_aabb`（零丢失）。
  2. **裁剪约束下 `rect.size()` 原地尺寸变更必报脏区不变量（闭合 `DEF-02`）**：任一已提交且非空渲染的节点在祖先裁剪下通过 `set_rect` 改变 `rect.size()`（即使 `(rect.x, rect.y)` 不变、世界矩阵 `W_self` 不变且裁剪后 `new_rendered == old_rendered`），调用 `flush_frame()` 必须返回覆盖 `new_rendered` 的脏矩形；同时对纯不可见/空渲染节点（如 `Container` 或 `visible == false` 或被完全裁空）改变 `rect.size()` 不产生伪脏区，且不破坏同帧静默短路（`slot.rect == rect`）与静态帧 `[]` 零脏区不变量。
  3. **既有 `M-01` 不变量零退化**：保持 Cycle 1 已验证成立的全部不变量（`REQ-01`、`REQ-02`、`REQ-03` 节点部分、`REQ-07`、1,000 节点单叶 `last_flush_recomputed_nodes() == 1`、滚动双矩阵分离、4K 双角微更新、双路径 `RetainedDiagnostics` 归零等）100% 成立。
- **输入范围**：`src/scene/scene_graph.mbt`、`src/scene/kinematics.mbt` 及 `src/scene/kinematics_test.mbt`（新增覆盖 `DEF-01` 单节点/多层子树离线跨父迁移+再挂回根树，以及 `DEF-02` 祖先裁剪下仅改 `rect.size()` 的确定性黑盒测试）。
- **判定标准与完成条件**：
  - `DEF-01` 与 `DEF-02` 的复现用例均先红后绿，并纳入 `src/scene/*_test.mbt` 常驻回归集；
  - `bash scripts/update-mbti.sh && bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端编译零警告且全量测试 100% 通过，`.deps/delta` 零改动，源码零 `extern`，改动仍严格限定在 `src/scene/` 与 `docs/locus-scene-graph/`；
  - 检查点提交至 `main` 并 `git push origin main` 同步远端，证据写入 `docs/locus-scene-graph/evidence/cycle-2/`；
  - 全部完成条件达成后将 `M-01` 标为 `待审` 并覆盖更新末尾「工作者提案」。
- **下一圈（Cycle 2）可二元判定的预期与预计投入**：
  1. `M-01 / Step 1` 续修闭合 `DEF-01` 与 `DEF-02` 并补充常驻回归测试，干净克隆运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 三后端零警告 100% 通过（总测试数 `>= 92`）且 `.deps/delta` 零改动、`origin/main` 同步。
  2. 独立验收复核 `DEF-01`/`DEF-02` 全部边界条件与 `M-01` 全部完成条件成立后，`M-01` 标为 `已完成`、`R-03` 标为 `已退休`、`requirements_verified(up)` 推进至 `5`、`next-step` 推进至 `M-02 / Step 1`。
  3. 预计投入：续用工作者 `~2–3 min`，Cycle 2 验收者 `~2.5 min`。

## 门禁

- **当前应红（修复后应绿）**：
  - `DEF-01` 复现用例：已提交根树节点及多层子树经 `reparent` / `append_child` / `insert_child` 迁入离线父节点后，`flush_frame()` 必覆盖旧渲染区、`spatial_index_count() == 0`、`rendered_world_aabb == Some(Rect::empty())`、`is_effectively_visible == false`、只读变换/裁剪不返回旧缓存，且后续挂回 `root()` 后正确恢复；
  - `DEF-02` 复现用例：祖先裁剪下节点仅改变 `rect.size()` 且裁剪后 `rendered_world_aabb` 不变时，`flush_frame()` 必返回覆盖该可见渲染区的脏矩形。
- **完成应绿**：
  - `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && bash scripts/update-mbti.sh && bash scripts/ci.sh`（干净克隆下传入 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta`）
  - 改动范围核查：仅 `src/scene/` 与 `docs/locus-scene-graph/`；源码零 `extern`；`.deps/delta` 零改动；`origin/main` 与本地 `main` 同步。
- **不得退化**：基线 `79` 项测试 + Cycle 1 已通过的 `11` 组 `src/scene/` 测试（合计 `90` 项）在 `native` / `js` / `wasm-gc` 三后端全部保持通过且零警告。

## 工作者提案

- **检查点提交**：`161dda8622e53566dbf535af05c11c6a91cfa65b`（`fix(scene): handle detached cross-parent moves (DEF-01) and clipped rect size redraws (DEF-02)`，分支 `main`，同步推送 `origin/main`）。
- **本步做了什么**：
  1. **先红后绿复现**：在 `src/scene/kinematics_test.mbt` 新增 2 组确定性常驻回归测试（`DEF-01` 覆盖单节点与多层子树经 `reparent`/`append_child`/`insert_child` 迁入离线父节点后的零幽灵像素墓碑、`SpatialIndex` 清空、锁存框清空、离线可见性/只读变换与裁剪查询、原父至根收缩、静态帧归零，以及跨帧与同帧挂回 `root()` 完整恢复；`DEF-02` 覆盖祖先裁剪下 `set_rect` 仅改 `rect.size()` 保持 `(x, y)` 与裁剪后 `rendered_world_aabb` 不变时必报原地脏区，以及同值短路、空 `Container` 与隐藏节点零伪脏区、静态帧 `[]`）。修复前运行 `moon test --target native ./src/scene` 实测 `11 passed, 2 failed` 精准复现 `DEF-01` 与 `DEF-02`（红测证据：`docs/locus-scene-graph/evidence/cycle-2/red-before-fix.txt`）。
  2. **修复 `DEF-01`**：
     - `src/scene/scene_graph.mbt` `insert_child` 跨父分支（同时覆盖 `reparent`、`append_child`、`insert_child` 三入口）：当 `old_parent.is_valid() && !self.is_in_root_tree(parent)` 时，将 `child` 压入 `self.pending_detached`（置 `in_pending_detached = true`），使帧中即时查询走离线实时求值且在 `flush_frame` Step 1 仍离树时递归调用 `clear_detached_subtree` 发墓碑、清 `SpatialIndex`、清锁存框并置 `synced = false`，同帧挂回根树时自然合并为 `old -> new` 过渡；
     - `src/scene/kinematics.mbt` `flush_frame` Step 2 增加兜底防御：任何离线脏节点（`d < 0`）若仍存在 `slot.synced` 或非空锁存框均调用 `clear_detached_subtree(id)`。
  3. **修复 `DEF-02`**：
     - `src/scene/scene_graph.mbt` `set_rect`：检测 `slot.rect.size() != rect.size()`，尺寸变更时标记 `DIRTY_TRANSFORM | DIRTY_VISUAL`（仅位移时仍为 `DIRTY_TRANSFORM`），在 `flush_subtree` 中使非空渲染节点即使裁剪后 `new_rendered == old_rendered` 也必报 `new_rendered` 脏区，同时空渲染节点（`Container` / 隐藏 / 裁空）因 `!new_rendered.is_empty()` 守卫零伪脏区、同值短路与静态帧 `[]` 保持不变。
- **实际投入**：~2.5 min（第 1 次续用；`bash scripts/update-mbti.sh && bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 `92/92 passed, 0 failed`、零警告、`.mbti` 零漂移）。
- **对照预期的完成情况**：
  - `DEF-01` 与 `DEF-02` 严格先红后绿并纳入常驻回归集，验收记录「下一步要达成的结果」全部 3 项不变量成立；
  - `bash scripts/update-mbti.sh && bash scripts/ci.sh` 三后端 `92/92` 全绿（基线 79 测 + Cycle 1 的 11 测零退化 + 新增 2 组回归测试），源码 `0` 处 `extern`，`.deps/delta` 零改动，改动仅限 `src/scene/` 与 `docs/locus-scene-graph/`；
  - 已重新将 `M-01` 标为 `待审`（不标 `已完成`），证据落盘至 `docs/locus-scene-graph/evidence/cycle-2/red-before-fix.txt` 与 `docs/locus-scene-graph/evidence/cycle-2/ci-and-audit.txt`。
- **进度量的本步值及来源**：`requirements_verified(up)` 拟由 `3` 推进至 `5`（`REQ-01`、`REQ-02`、`REQ-07`、`REQ-08`、`REQ-09` 全部确立，`REQ-03` 节点部分确立待 `M-02` 收口；待 Cycle 2 验收者独立复验并执行 `progress append`）。
- **下一步提案及理由**：若 Cycle 2 验收者独立复验确认 `DEF-01`/`DEF-02` 闭合、`M-01` 标为 `已完成` 并退休 `R-03`，推进至 `M-02 / Step 1`（实现 `src/scene/reactive.mbt`、`src/scene/layout_seam.mbt` 及 `reactive_test.mbt`、`layout_seam_test.mbt`、`downstream_test.mbt`，闭合 `REQ-03`–`REQ-06`、`REQ-10` 并退休 `R-04`、`R-05`）。
- **复评或换量提案**：无。
- **向主 agent 提过的问题及得到的回答**：无。
