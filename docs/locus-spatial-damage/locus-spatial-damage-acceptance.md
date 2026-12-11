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

（待 `M-02 / Step 1` 工作者填写）
