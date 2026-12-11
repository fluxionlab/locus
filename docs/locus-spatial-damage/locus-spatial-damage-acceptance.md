# locus-spatial-damage 验收记录

## 未闭合缺陷

无（Cycle 1 独立验收已通过 `M-01`，退休 `R-03`，无阻塞实现缺陷与验证缺口）。

## 根因与范围

无（本里程碑无缺陷卡片）。

## 下一步要达成的结果

- **目标里程碑与步**：`M-02 / Step 1`（实现 `DamageConfig` / `DamageTracker` 有界多矩形脏区合并与下游 `Q-04`/`Q-05`/`Q-06` 黑盒消费核验，覆盖 `REQ-04`、`REQ-05` 及 `REQ-06` 下游消费与 `.mbti` 部分，并为 `R-04` 提供下游消费完备性证据）。
- **要成立的不变量与判定标准**：
  1. **隔离边界与纯 MoonBit（`REQ-01` 保持不退化）**：仅新建或修改 `src/spatial/` 与 `docs/locus-spatial-damage/`；`src/spatial/moon.pkg` 仍仅依赖 `fluxionlab/locus/math`，零 `extern`；严禁修改 `src/math/`、`src/moon.pkg`、`src/locus.mbt`、`.deps/delta` 及根级共享文件。
  2. **`DamageConfig` 参数净化与 `DamageTracker` 帧内收集语义（`REQ-04`、`D-04`、`L-02`）**：
     - `DamageConfig` 派生 `Eq`（及 `Debug`），构造边界将 `max_rects < 1` 钳制为 `1`、将非有限或 `< 1.0` 的 `bloat_limit` 规范为 `1.0`、将非有限或 `<= 0.0` 的 `slack` 规范为 `0.0`（零 `NaN`、零 `-0.0` 污染），提供 `default`、`new`、`with_*` 及只读访问器；默认值满足 `max_rects >= 8`（设计 `D-04` 为 `16`）。
     - `DamageTracker` 提供 `new(config?)`、`config`、`is_empty`、`is_full_viewport`、`pending_count`、`clear`、`record_dirty_rect`、`record_removal`、`record_transition`、`mark_full_viewport`。
     - 关键不变量：空矩形输入被忽略；`record_transition(old, new)` 将 `None` 规范为 `Rect::empty()`，相等时零记录，位移/缩放/显隐变化时同时覆盖有效旧包围盒与有效新包围盒；`record_removal` 记录非空卸载墓碑区；`mark_full_viewport()` 置全屏标记且 `is_empty()` 返回 `false`（同时保留已有 `pending` 以便无 `viewport` 调用 `flush()` 时不丢脏区）。
  3. **`flush(viewport?)` 裁剪、确定性受控膨胀合并与有界全覆盖（`REQ-05`、`D-05`）**：
     - 静态帧（无变更、新旧包围盒相等、全部变更位于视口外）与空视口（`viewport = Some(empty)`）严格返回 `[]`。
     - 给定非空 `viewport` 时：全屏标记直接返回 `[vp]`；其余候选脏矩形全部裁剪至视口内，屏外变更丢弃，部分越界矩形仅保留视口内交集。
     - 4K（`3840 × 2160`）视口下并发更新左上角 `(10, 10, 2, 18)` 与右下角 `(3800, 2130, 16, 16)` 严格保持为 `2` 个独立脏矩形且总重绘面积 `< 1000 px²`。
     - 受控膨胀合并对重叠/包含/满足 `union_area <= (area_a + area_b) * bloat_limit + slack` 的矩形确定性合并，结果与记录顺序无关；超过 `max_rects` 时通过最小面积浪费贪心合并收敛至 `<= max_rects`（并在单帧海量离散脏矩形输入下保持稳定耗时与确定性）。
     - **全覆盖不变量**：对每一份非空（及裁剪后的）视口内输入脏矩形，输出结果中必存在矩形将其完全包含（`contains_rect`），零像素漏报。
     - `flush` 在任何路径返回后（含空视口、全屏、静态帧、常规合并）均清空内部 `pending` 与 `full_viewport` 状态（`is_empty() == true`、`is_full_viewport() == false`、`pending_count() == 0`）。
  4. **下游零修改消费与接口零漂移（`REQ-06`、`R-04` 下游部分）**：
     - `src/spatial/downstream_test.mbt` 端到端黑盒演练 `Q-04`（帧提交增量 `SpatialIndex` 更新 + `DamageTracker` 新旧双区/移除联动）、`Q-05`（指针空间剪枝查询）与 `Q-06`（脏矩形消费与静态帧零绘制）。
     - 运行 `bash scripts/update-mbti.sh` 自动更新 `src/spatial/pkg.generated.mbti` 并确保零漂移；输出证据至 `docs/locus-spatial-damage/evidence/cycle-2/`；自查通过后提交检查点并推送至 `origin locus-spatial-damage`；全部条件满足时将 `M-02` 标为 `待审` 并填写末尾「工作者提案」与 `retro.md`。
- **下一圈可二元判定的预期（Cycle 2）**：
  1. **推进预期**：`M-02 / Step 1` 交付 `src/spatial/{damage_tracker.mbt,damage_tracker_test.mbt,downstream_test.mbt}` 并更新 `src/spatial/pkg.generated.mbti`，测试覆盖 `DamageConfig` 净化、静态帧/空视口/屏外返回 `[]`、位移/缩放/显隐/卸载新旧双区、4K 双角保持 2 矩形且面积 `< 1000 px²`、超 `max_rects` 有界压缩与 100% 全覆盖不变量、海量离散输入、`flush` 后状态清零及 `Q-04`/`Q-05`/`Q-06` 下游联动，落盘证据至 `evidence/cycle-2/` 并将 `M-02` 标为 `待审`。
  2. **门禁预期**：在最后一次提交的干净克隆上运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 100% 通过且零警告，`.mbti` 零漂移，`git diff 9cada3f..HEAD --name-only` 仅含 `src/spatial/` 与 `docs/locus-spatial-damage/`，`.deps/delta` 零改动，分支已推送至 `origin locus-spatial-damage`。
- **预计投入**：工作者 `~5–7 min`，验收者 `~2–3 min`。

## 门禁

- **当前应红（尚未创建）**：`src/spatial/damage_tracker.mbt`、`src/spatial/damage_tracker_test.mbt`、`src/spatial/downstream_test.mbt`（`REQ-04`、`REQ-05`、`REQ-06` 下游消费部分）。
- **完成应绿**：
  - `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（干净克隆下 `native` / `js` / `wasm-gc` 三后端全量零警告通过，含 `src/spatial/` 全部 `SpatialIndex`、`DamageTracker` 与下游消费测试）
  - 静态边界核查：`src/spatial/moon.pkg` 仅依赖 `fluxionlab/locus/math`；无 `extern`；`git diff 9cada3f..HEAD --name-only` 仅限 `src/spatial/` 与 `docs/locus-spatial-damage/`；已推送 `origin locus-spatial-damage`。
- **不得退化**：已完成里程碑 `M-01` 的 `src/spatial/` 既有 `11/11` 测试与基线 `src/math/` 全部 `29/29` 测试在三后端保持 100% 通过，`.deps/delta` 零改动。

## 工作者提案

- **本步做了什么（`M-02 / Step 1`）**：
  - 实现 [`src/spatial/damage_tracker.mbt`](src/spatial/damage_tracker.mbt)：
    - `#valtype #derive(Eq, Debug)` 结构体 `DamageConfig`（全部字段 `priv`，默认 `max_rects = 16`、`bloat_limit = 1.25`、`slack = 64.0`；构造与 `with_*` 边界将 `max_rects < 1` 钳制为 `1`、非有限或 `< 1.0` 的 `bloat_limit` 规范为 `1.0`、非有限或 `<= 0.0` 的 `slack` 规范为 `+0.0`，杜绝 `NaN` 与 `-0.0` 污染）。
    - `DamageTracker` 帧内脏区收集与提交：`new(config?)`、`config`、`is_empty`（`mark_full_viewport()` 后返回 `false`，满足 `L-02`）、`is_full_viewport`、`pending_count`、`clear`、`record_dirty_rect`、`record_removal`、`record_transition`（`None` 与 `Some(Rect::empty())` 统一规范，相等零记录，位移/缩放/显隐覆盖新旧双区）、`mark_full_viewport`（保留已有 `pending` 以便无视口 `flush()` 不丢脏区）。
    - `flush(viewport?) -> Array[Rect]`：入口立即接管并清空帧内 `pending` 与 `full_viewport`；空视口直接返回 `[]`；非空视口且 `full_viewport` 直接返回 `[vp]`；按视口交集裁剪并丢弃屏外与空矩形；静态帧返回 `[]`；排序去重后执行确定性受控膨胀合并（`intersects || contains_rect || union_area <= (area_a + area_b) * bloat_limit + slack`，无序依赖）与超 `work_cap`（防 `Int32` 溢出与 `O(K^3)` 退化）及超 `max_rects` 的最小浪费贪心压缩，每次合并级联吸收满足受控条件的矩形，保持输出有序、两两不相交且 100% 覆盖全部视口内原始脏矩形。
  - 实现黑盒测试 [`src/spatial/damage_tracker_test.mbt`](src/spatial/damage_tracker_test.mbt)（7 个测试组，覆盖参数净化与 `+0.0` 符号位检验、静态帧/空输入/空视口/屏外裁剪与可选参数转发 `viewport?=`、位移/缩放/显隐/卸载墓碑/非零原点视口与 `mark_full_viewport`、4K 双角 `(10, 10, 2, 18)` 与 `(3800, 2130, 16, 16)` 保持 2 矩形且总面积 `292 < 1000 px²` 以及左上 32 突增仍隔离右下角、严格零膨胀与边界阈值、40 水平条 + 晚到竖条跨 `work_cap` 级联收敛、正序/倒序/重复/洗牌顺序无关性、最小浪费选对与 `cap ∈ {1, 2, 4, 8, 16}` 随机全覆盖压测、单帧 1,200 离散矩形、`Int32` 上限 `max_rects`、负坐标画布与 `±1e308` 溢出容错）以及 [`src/spatial/downstream_test.mbt`](src/spatial/downstream_test.mbt)（3 个端到端黑盒下游消费测试组，分别演练 `Q-04` 帧提交增量 `SpatialIndex` + `DamageTracker` 联动与 ABA 复用防护、`Q-05` 指针空间剪枝 + 滚裁 + 圆角 + 穿透命中及框选、`Q-06` 静态帧零绘制与 4K 双角局部 HiDPI 像素对齐重绘裁剪）。
  - 通过 `bash scripts/update-mbti.sh` 自动更新 [`src/spatial/pkg.generated.mbti`](src/spatial/pkg.generated.mbti) 并纳入提交 `873b3fb07fb7eef9e835b655e50c90d8ab2b344b`；本地全量 `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 `50/50` 全绿零警告、`.mbti` 零漂移、隔离边界与 `.deps/delta` 零改动核查通过（证据见 `docs/locus-spatial-damage/evidence/cycle-2/`）；此外完成了两项负向变异自查（强制合并导致 7 个测试立即变红、漏记 `old_r` 导致 3 个测试立即变红，还原后全绿）。
- **实际投入**：活动墙钟 `~5 min`（预计 `5–7 min`）；用量：无。
- **对照预期的完成情况**：
  1. 推进预期：已交付 `src/spatial/{damage_tracker.mbt,damage_tracker_test.mbt,downstream_test.mbt}` 并更新 `src/spatial/pkg.generated.mbti`，全部 `REQ-04`、`REQ-05` 及 `REQ-06`（下游消费与 `.mbti` 部分）测试通过，证据落盘 `docs/locus-spatial-damage/evidence/cycle-2/`，`M-02` 已标为 `待审`。
  2. 门禁预期：本地 `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 `50/50` 通过零警告（含 `M-01` 既有 `11/11` 与基线 `src/math/` `29/29` 零退化），`.mbti` 零漂移，`git diff 9cada3f..HEAD --name-only` 仅含 `src/spatial/` 与 `docs/locus-spatial-damage/`，零 `extern`，`.deps/delta` 零改动，已推送至 `origin locus-spatial-damage`（待验收者于最后提交的干净克隆独立复验）。
- **进度量的本步值及来源**：待验收者复验后推进 `requirements_verified(up)` 至 `5`（本步覆盖 `REQ-04`、`REQ-05`；`REQ-06` 下游消费与 `.mbti` 部分已自查就绪，最终合入 `main` 与 `origin/main` 干净克隆核验归 `M-03`；来源：`evidence/cycle-2/ci-three-targets.txt`、`evidence/cycle-2/boundary-and-static-check.txt`）。
- **下一步提案及理由**：若 Cycle 2 独立验收通过 `M-02`，推进至 `M-03 / Step 1`（执行 `git fetch origin && git merge origin/main`、`bash scripts/ci.sh`、`git push -u origin locus-spatial-damage`、`gh pr create --fill`、`gh pr checks --watch`、`gh pr merge --merge`，采集 PR 与 CI 证据至 `evidence/cycle-3/` 并标 `M-03` 为 `待审`）。理由：`src/spatial/` 核心功能、测试与下游消费均已完备，剩余工作仅为与最新 `origin/main` 合并、PR CI 合入及 `origin/main` 干净克隆终验以退休 `R-04`。
- **复评或换量提案**：无（设计决定、估算与进度量均与实测吻合）。
- **向主 agent 提过的问题及得到的回答**：无（设计 `D-04`、`D-05` 与验收标准完备无歧义）。
