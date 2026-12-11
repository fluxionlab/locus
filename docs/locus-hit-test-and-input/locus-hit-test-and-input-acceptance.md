# locus-hit-test-and-input 验收记录

## 未闭合缺陷

当前未闭合缺陷为 `0` 项（`M-01` 独立验收与对抗探针未发现阻塞或非阻塞实现缺陷）。

## 根因与范围

- **Cycle 2 独立验收结论**：**`接受`**。`M-01`（`src/input/` 子包初始化与 `hit_test` 精确几何指针命中测试引擎）标为 **`已完成`**（`milestones: 1/3`），风险 `R-03` 标为 **`已退休`**（`risks: 3/5`），进度量 `requirements_verified(up)` 实测推进至 `3`（覆盖 `REQ-01`、`REQ-02`、`REQ-03`），`current-milestone` 推进至 `M-02`，`cycle` 推进至 `2/4`。
- **Cycle 2 独立复验与对抗审查证据**（详见 `docs/locus-hit-test-and-input/evidence/cycle-2/acceptance-clean-clone.txt`）：
  - 在最后提交 `ccf143e0c6e869a7e8d548a5035211df05be181a`（代码检查点 `b53a691d3cad9de0e08a26b1910d96a03757159d`，已推送至 `origin/locus-hit-test-and-input`）的临时干净克隆执行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`：`native` / `js` / `wasm-gc` 三后端全部 **`114/114 passed, 0 failed`**，零编译警告，`.mbti` 零漂移（耗时 `4134 ms`）。
  - 静态与隔离边界核查：`git diff 72289161e79072245405275792cb39c12201a26f..HEAD --name-only` 严格限定在 `src/input/` 与 `docs/locus-hit-test-and-input/`；`src/input/moon.pkg` 仅导入 `fluxionlab/locus/{math,primitive,scene}`；源码 `0` 处 `extern`；`.deps/delta` 工作树干净。
  - 独立对抗探针（`13/13` 跨三后端全绿）：额外验证根节点 `ClipShape` 与 `scroll_offset`、45° 旋转裁剪与溢出子节点、镜像反射 `scale(-1, 1)` 不对称圆角切角、空裁剪盒 `ClipShape::rect(Rect::empty())`、部分 `z_index` 平局与动态重排（脏帧与刷新帧）、封闭路径填充+`Outside` 描边、负 `z_index` 子节点优先于父节点、`spatial_pruned()` 仅命中根节点 `visited == 1`、根节点 `PointerEvents::None` 以及响应式 `@delta.Atom` 滚动偏移脏帧自动回退，零漏判、零 `NaN`、双诊断归零。
- **上一圈预期（`c1` 写入）逐条核对**：
  1. 推进预期（工作者按 `src/input/hit_testing.mbt` 修订口径完成全量黑盒测试与自查、写入 `evidence/cycle-2/`、提交并推送至 `origin locus-hit-test-and-input`、标 `M-01` `待审` 并写明「工作者提案」）→ **命中**。
  2. 门禁预期（`bash scripts/ci.sh` 三后端零警告 100% 通过、总测试数 `> 102`、`.mbti` 零漂移、改动合规、`.deps/delta` 零改动、`0` 处 `extern`）→ **命中**（`114/114`）。
  3. 预计投入（工作者续用收尾 `~2–4 min`，验收者 Cycle 2 核验 `~3–4 min`）→ **命中**（工作者续用收尾 `~2 min`，验收者核验 `~3.5 min`）。
  4. 偏离与自查核对：无偏离（`hit_test.mbt -> hit_testing.mbt` 经 `c1` 独立复评正式批准；负向变异自查证实移除 `ClipShape` 门控后测试集立即失败 `2` 项）。
- **强隔离范围边界（`M-02` 持续适用）**：改动严格限定在 `src/input/` 与 `docs/locus-hit-test-and-input/`；严禁修改 `src/math/`、`src/primitive/`、`src/spatial/`、`src/scene/`、`src/moon.pkg`、`src/locus.mbt`、`.deps/delta` 或仓库根级共享文件；源码 `0` 处 `extern`；`src/input/pkg.generated.mbti` 仅由 `bash scripts/update-mbti.sh` 自动生成且零漂移。

## 下一步要达成的结果

- **目标里程碑与步**：`M-02 / Step 1`（实现 `PointerRouter` 有状态多指针事件路由、指针捕获、LCA Hover 差分与静止 `sync_hover`、无环监听器表与 `@delta.OwnerScope` 幂等清理，以及黑盒单测与下游消费集成测试，目标退休风险 `R-04`）。
- **必须成立的不变量与输入范围**：
  - **独立包与零 `NaN` 值模型（`REQ-01`、`REQ-04`、`D-03`）**：
    - 更新 `src/input/moon.pkg` 生产依赖仅新增实际消费的 `"fluxionlab/delta/core" @delta_core`（零未使用包告警，源码 `0` 处 `extern`）；
    - 支持多指针并发独立状态（`pointer_id : Int32`）、`MouseButton`（`None`/`Left`/`Right`/`Middle`/`Back`/`Forward`）、`KeyModifiers`（`shift`/`ctrl`/`alt`/`meta`）、`click_count : Int32`（负值规范化为 `0`）、滚轮增量 `Wheel(delta_x, delta_y)`（非有限与 `-0.0` 规范化为 `0.0`）与 7 类 `PointerEventKind`（`Down`/`Move`/`Up`/`Wheel`/`Cancel`/`Enter`/`Leave`，其中仅 `Down`/`Up`/`Move`/`Wheel` 冒泡）；
    - 全部实现 `Eq` 的公开类型严禁混入 `NaN` 或 `-0.0`；直接传入 `Enter`/`Leave` 为输入事件必须安全无副作用（返回空 `DispatchResult`）。
  - **指针捕获与卸载自愈（`REQ-05`、`D-04`）**：
    - 支持 `set_pointer_capture(pointer_id, node_id)`（拒绝无效句柄）、`release_pointer_capture(pointer_id)`、`captured_node(pointer_id)` 及 `Up`/`Cancel` 后自动释放；
    - 存活捕获期间保持 Hover 锁定，指针越出目标几何边界或祖先裁剪区后 `Move`/`Down`/`Wheel`/`Up` 仍定向派发至捕获节点并沿 `[cap_id] + ancestors` 冒泡（`is_captured = true`），实时经 `world_to_local_point` 换算局部坐标（奇异矩阵安全降级为零向量、零 `NaN`）；`Up` 派发并释放捕获后立即重算当前位置 Hover；
    - 捕获节点在拖拽中途被 `remove_node` 或 `OwnerScope::dispose()` 卸载时，严格按 `D-04` 场景 C 执行自愈：清捕获 → 向 `cap_id` 派发非冒泡 `Cancel`（保留 `last_world_pos` / `captured_last_local_pos`，不提前清桶）→ `Cancel` 输入时以 `hit_opt = None` 清空 Hover（绝不调用 `hit_test`、绝不误发 `Enter` 或重复 `Cancel`），`Move`/`Down`/`Wheel`/`Up` 输入时重算 Hover（确保 `old_path` 中 `cap_id` 先有序触发 `Leave` 再随死桶清理）→ 补清不在 `old_path` 中的 `cap_id` 死桶；其中死捕获遇 `Up` 不向底下新露出节点误派发 `Up`。
  - **LCA 增量 Hover 差分与静止指针 `sync_hover`（`REQ-06`、`D-04`）**：
    - 多指针各自维护独立悬停祖先链；指针移动、非捕获 `Down`/`Up`/`Wheel`、离窗 `pointer_leave_viewport` 以及静止指针下方场景发生滚动、动画位移、显隐切换、`z_index` 变更、节点卸载后调用 `sync_hover(SceneGraph)`（按 `pointer_id` 升序确定性遍历）时，精确计算新旧路径 LCA；
    - `Leave` 严格自底向上（从旧目标至 LCA 子级）且不冒泡，死节点在派发完其 `Leave` 后即时清桶；`Enter` 严格自顶向下（从 LCA 子级至新目标）且不冒泡。
  - **无环监听器表、`@delta.OwnerScope` 幂等清理与重入安全冒泡（`REQ-07`、`D-05`）**：
    - `PointerRouter` 不持有 `SceneGraph` 或 `OwnerScope` 强引用（零 Perceus 强引用环）；
    - `on(node, kind, handler, scope?)` 拒绝无效节点句柄与已销毁 `!scope.is_alive()` 作用域（零计数污染），有效显式 `scope` 或环境 `rt.current_scope()` 挂靠独立轻量级子作用域；手动 `off`、`remove_node_listeners`、`prune_dead_nodes`、`dispose()` 与外层 `OwnerScope::dispose()` 双路径均幂等释放监听器与 `@delta` 子作用域；
    - `Down`/`Up`/`Move`/`Wheel` 自底向上沿快照祖先链冒泡，逐层提供该层 `local_pos` 与 `target_local_pos`，支持任意层级 `stop_propagation()` 与 `stop_immediate_propagation()`，且在回调内重入调用 `on`/`off`/`set_pointer_capture`/`release_pointer_capture` 安全不崩溃不误调已注销监听器；
    - 暴露 `RouterDiagnostics` 与 `is_clean() -> Bool`，作用域销毁后严格满足 `router.diagnostics().is_clean() && rt.diagnostics().is_clean()`。
  - **下游消费契约（`REQ-08` 下游消费部分）**：
    - 通过 `src/input/downstream_test.mbt` 端到端演练 `SceneGraph` 响应式绑定变更 + `flush_frame` + `hit_test` + `PointerRouter` 拖拽捕获/滚轮/静止 `sync_hover`/作用域卸载双诊断归零，验证下游 `Q-07` 根门面零修改消费闭环。
- **判定标准与完成条件**：
  - 交付 `src/input/events.mbt`、`src/input/router.mbt`、`src/input/router_test.mbt`、`src/input/downstream_test.mbt`，更新 `src/input/moon.pkg` 与自动生成的零漂移 `src/input/pkg.generated.mbti`；
  - `bash scripts/update-mbti.sh` 零漂移，`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部测试 100% 通过且零警告（`> 114` 项，保留全部既有测试不退化）；
  - 完成交付前负向变异自查，留存运行输出至 `docs/locus-hit-test-and-input/evidence/cycle-3/`，提交检查点并推送至 `origin locus-hit-test-and-input`，将 `M-02` 标为 `待审` 并在本文件末尾写明「工作者提案」。
- **下一圈（Cycle 3）可二元判定的预期与预计投入**：
  1. **推进预期**：工作者完成 `M-02 / Step 1`（交付 `src/input/{events,router,router_test,downstream_test}.mbt`、更新 `src/input/{moon.pkg,pkg.generated.mbti}`、完成负向变异自查、留存证据至 `docs/locus-hit-test-and-input/evidence/cycle-3/`、提交检查点并推送至 `origin locus-hit-test-and-input`），将 `M-02` 标为 `待审` 并写明「工作者提案」。
  2. **门禁预期**：验收者在最后提交的干净克隆运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`，`native` / `js` / `wasm-gc` 三后端零警告 100% 通过（总测试数 `> 114`，零失败，`.mbti` 零漂移，改动仅限 `src/input/` 与 `docs/locus-hit-test-and-input/`，`.deps/delta` 零改动，源码 `0` 处 `extern`，全部生命周期测试满足 `router.diagnostics().is_clean() && rt.diagnostics().is_clean()`）。
  3. **预计投入**：`M-02 / Step 1` 工作者活动墙钟约 `~6–8 min`，Cycle 3 验收者干净克隆核验与对抗审查约 `~3–4 min`（基于本任务 Cycle 2 实测单位成本与 `4.1 s` 干净克隆 `ci.sh`）。

## 门禁

- **当前应红（尚未交付）**：`src/input/events.mbt`、`src/input/router.mbt`、`src/input/router_test.mbt`、`src/input/downstream_test.mbt` 及 `PointerRouter` 相关公开符号与状态机/生命周期测试。
- **完成应绿**：
  - `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && bash scripts/update-mbti.sh && bash scripts/ci.sh`（验收者在最后提交干净克隆透传 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta` 执行）
  - 边界与静态核查：`git diff 72289161e79072245405275792cb39c12201a26f..HEAD --name-only` 仅含 `src/input/` 与 `docs/locus-hit-test-and-input/`；`src/input/` 源码 `0` 处 `extern`；`.deps/delta` 工作树干净；无对象强引用环；双重 `diagnostics().is_clean()` 全部成立。
- **不得退化**：已完成的 `M-01` 全部 `114/114` 项测试（基线 `102` + `M-01` `12`）在 `native` / `js` / `wasm-gc` 三后端全部保持 100% 通过且零警告。

## 工作者提案

- **本步完成内容（`M-02 / Step 1`）**：
  - 更新 `src/input/moon.pkg`（生产依赖仅新增实际消费的 `"fluxionlab/delta/core" @delta_core`），保持 100% 纯 MoonBit 零 `extern` 与强隔离边界。
  - 实现 `src/input/events.mbt`（`MouseButton`、`KeyModifiers`、`PointerEventKind` 及 `bubbles()`、`PointerInput` 含非有限/`-0.0`/负 `click_count` 规范化、`PointerEvent`、`PointerEventContext`、`DispatchResult`、`#valtype` 不透明 `ListenerHandle`、`RouterDiagnostics` 及 `is_clean()`）。
  - 实现 `src/input/router.mbt`（`PointerRouter`：零 `SceneGraph`/`OwnerScope` 强引用环、多指针并发状态、完整 7×3 捕获/死捕获自愈状态机、LCA 自底向上非冒泡 `Leave` / 自顶向下非冒泡 `Enter` 与静止 `sync_hover` / `sync_hover_for_pointer` / `pointer_leave_viewport`、多指针同死节点 `Leave` 后统一清桶、`@delta.OwnerScope` 显式与环境子作用域双路径幂等清理、重入安全快照冒泡与 `stop_propagation()` / `stop_immediate_propagation()`）；同时在 `src/input/hit_testing.mbt` L501 补充显式 `HitTestResult?` 标注以消除同包 `MouseButton::None` 与 `Option::None` 歧义。
  - 新增 `src/input/router_test.mbt`（8 组确定性黑盒单测，覆盖 `REQ-04`–`REQ-07` 与全部 `D-03`/`D-04`/`D-05` 正负向边界）与 `src/input/downstream_test.mbt`（端到端 Q-07 下游响应式消费测试，覆盖 `REQ-08` 下游消费闭环）。
  - 执行 `bash scripts/update-mbti.sh` 自动生成零漂移 `src/input/pkg.generated.mbti`（189 行），全量执行 `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 **`123/123 passed, 0 failed`**（基线 `102` + `M-01` `12` + `M-02` `9`），零警告、`.mbti` 零漂移、`.deps/delta` 零改动。
  - 完成交付前双运行时负向变异自查（变异 1：移除 `dispatch_bubbling` 中 `stop_propagation()` 后的 `break` → `router_test.mbt` 与 `downstream_test.mbt` 立即失败 `2` 项；变异 2：在死捕获场景 C `Move` 中将 `remove_node_listeners(cap_id)` 提前到 `reconcile_hover` 之前 → `router_test.mbt` 立即失败 `1` 项；还原后 `21/21` 全绿）。
  - 代码检查点提交 `62e58be3c9359540ca5ef0b568bf9ca4026ef4bf`（随后补充证据与记录提交）均已推送至 `origin locus-hit-test-and-input`，已将 `M-02` 标为 `待审`。
- **实际投入**：活动墙钟约 `~6 min`（落在预计 `~6–8 min` 区间内）。
- **对照预期的完成情况**：
  - 全部交付物（`src/input/{events,router,router_test,downstream_test}.mbt`、`src/input/{moon.pkg,pkg.generated.mbti}`、`docs/locus-hit-test-and-input/evidence/cycle-3/{ci,static-checks,self-check-mutation}.txt`）已落盘，检查点已提交并推送至 `origin locus-hit-test-and-input`，`M-02` 已标为 `待审`。
- **进度量的本步值及来源**：
  - 建议本圈验证通过后由验收者核实 `requirements_verified(up)` 推进至 `7`（新增覆盖 `REQ-04`、`REQ-05`、`REQ-06`、`REQ-07`；`REQ-08` 下游消费部分已完成，合入 `main` 与 `origin/main` 干净克隆终验留待 `M-03`），来源：`docs/locus-hit-test-and-input/evidence/cycle-3/ci.txt`（三后端 `123/123`）、`docs/locus-hit-test-and-input/evidence/cycle-3/static-checks.txt` 与 `docs/locus-hit-test-and-input/evidence/cycle-3/self-check-mutation.txt`。
- **下一步提案及理由**：
  - 由 Cycle 3 独立验收者在最后提交干净克隆上核验 `M-02` 与退休风险 `R-04`；验收通过后进入 `M-03 / Step 1`（执行 `git fetch origin && git merge origin/main`、`bash scripts/ci.sh`、`git push -u origin locus-hit-test-and-input`、`gh pr create --fill`、`gh pr checks --watch`、`gh pr merge --merge`，采集 PR 与双平台 CI 证据至 `evidence/cycle-4/`）。
- **复评或换量提案**：无（当前进度量 `requirements_verified(up)` 准确反映剩余里程碑工作，所有决定 `D-01`–`D-06` 均成立，估算 `C = 4` 准确）。
- **向主 agent 提过的问题及得到的回答**：无（本步无阻塞问题）。
