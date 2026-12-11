# locus-hit-test-and-input 验收记录

## 未闭合缺陷

### `DEF-01`（阻塞 `M-02`｜机制：`多副本漂移` · 模块：`src/input`）
- **现象**：多指针并发下，当多个指针同时悬停或捕获同一节点且该节点被 `scene.remove_node` / `OwnerScope::dispose()` 卸载时，只要前一个指针经 `dispatch`（Scenario A/B/C）、`sync_hover_for_pointer`、`pointer_leave_viewport` 或 `sync_hover`（另一指针持有其他节点存活捕获而仍在 `hover_path` 中保留该死节点）完成自身状态同步，该死节点的监听器桶即被立即清空，导致后续另一指针派发事件或同步悬停时，其在该死节点上仍存活的 `Cancel` 与 `Leave` 监听回调被静默吞掉。
- **阻塞判断**：**阻塞（范围内）**。违反 `REQ-04`（多指针并发独立追踪）、`REQ-05`（捕获卸载自动 `Cancel` 与清理）、`REQ-06`（每活跃指针独立维护悬停祖先链）、`M-02` 完成条件（「多指针并发互不干扰」）与 Task 价值判断（残余容忍 `0`），且缺陷位于本步新建的 `src/input/router.mbt` 中。
- **当前失败证据**（详见 `docs/locus-hit-test-and-input/evidence/cycle-3/acceptance-clean-clone.txt`，于提交 `00305975e0f771dae36370341a4d8d2024c6210e` 干净克隆稳定复现，5/5 失败）：
  - `PROBE-1`（指针 0 悬停、指针 1 捕获同一节点并卸载后，指针 0 先 `dispatch(Move)` 再指针 1 `dispatch(Move)`）：期望 `[(0, Leave), (1, Cancel), (1, Leave)]`，实测 `[(0, Leave)]`（指针 1 的 `Cancel` 与 `Leave` 回调均丢失）。
  - `PROBE-2`（指针 0、1 同悬停节点卸载后依次 `sync_hover_for_pointer(scene, 0)`、`sync_hover_for_pointer(scene, 1)`）：期望 `[0, 1]`，实测 `[0]`（指针 1 的 `Leave` 回调丢失）。
  - `PROBE-3`（指针 0、1 同捕获并悬停节点卸载后，指针 0 `dispatch(Up)` 再指针 1 `dispatch(Cancel)`）：期望 `[(0, Cancel), (0, Leave), (1, Cancel), (1, Leave)]`，实测 `[(0, Cancel), (0, Leave)]`（指针 1 的 `Cancel` 与 `Leave` 回调均丢失）。
  - `PROBE-4`（指针 0、1 同悬停节点卸载后，指针 0 `pointer_leave_viewport` 再 `sync_hover`）：期望 `[0, 1]`，实测 `[0]`（指针 1 的 `Leave` 回调丢失）。
  - `PROBE-9`（指针 0、1 同悬停 `dead_item`，指针 1 另持有存活节点 `live_cap` 的捕获；卸载 `dead_item` 后先 `sync_hover`，随后指针 1 `dispatch(Up)` 释放捕获并离开 `dead_item`）：期望 `[0, 1]`，实测 `[0]`（`sync_hover` 尾部清扫过早删除了 `dead_item` 监听器桶，导致指针 1 释放时 `Leave` 回调丢失）。
- **已验证通过的其他部分（续修不需重做）**：
  - 干净克隆 `bash scripts/ci.sh` 在 `native`/`js`/`wasm-gc` 三后端全部 **`123/123 passed, 0 failed`**、零警告、`.mbti` 零漂移（耗时 `4125 ms`）；并行隔离边界、`0` 处 `extern`、`.deps/delta` 零改动全部合规；
  - `REQ-07`（无环监听器表、显式/环境 `@delta.OwnerScope` 清理、重入安全冒泡、`stop_propagation()`/`stop_immediate_propagation()`、双重 `diagnostics().is_clean()`）及对抗探针 `PROBE-5`（死子树自底向上 `Leave` 与子作用域即时释放）、`PROBE-6`（深层 LCA 与 `Leave`/`Enter` `stop_propagation` 隔离）、`PROBE-7`（`Up` 回调内转移捕获与回调内 `router.dispose()`）、`PROBE-8`（`spatial_pruned()` 脏帧自动回退）、`PROBE-10`（回调内自销毁作用域与父作用域 `on_cleanup` 交错 `off`）全部通过。

## 根因与范围

- **Cycle 3 独立验收结论**：**`不接受`**。因阻塞性实现缺陷 `DEF-01`，`M-02` 恢复为 **`开放`**（`milestones: 1/3`、`risks: 3/5`、`R-04` 保持 `开放`、`current-milestone: M-02`），进度量 `requirements_verified(up)` 实测推进至 `4`（`REQ-01`、`REQ-02`、`REQ-03`、`REQ-07`；`REQ-04`/`REQ-05`/`REQ-06` 待 `DEF-01` 闭合后计入），`cycle` 推进至 `3/4`，`next-step` 仍指向 `M-02 / Step 1`（由主 agent 续用同一步工作者定向修复）。
- **`DEF-01` 完整缺陷复盘要素**：
  - **根因机制与模块**：`多副本漂移` · `src/input`。`src/input/router.mbt` 未以「全部活跃指针的 `captured_node` 与 `hover_path` 是否仍引用该死节点」作为单一判定源统一约束死节点监听器桶清理，而是在 5 处路径产生了副本漂移：
    1. `is_node_referenced_by_later_pointers` / `cleanup_or_defer_dead_node`（L466–L509）仅检查局部快照数组 `later_pointer_ids[start_idx..]`；
    2. `dispatch` Scenario A/B/C、`sync_hover_for_pointer`、`pointer_leave_viewport`（L762–L763、L1238、L1261）均传入空数组 `empty_later = []`；
    3. `dispatch` Scenario C（L1003、L1040、L1096）与 `pointer_leave_viewport`（L1297）在 `reconcile_hover` 后无条件调用 `remove_node_listeners(cap_id)`；
    4. `sync_hover`（L1212–L1217）在循环结束后无条件清扫 `deferred_dead_nodes`，忽略了因持有其他存活节点捕获而未被 `sync_hover` 解除旧 `hover_path` 的指针。
  - **能否在任务基线上复现**：否（基线 `7228916` 尚无 `src/input/`）。
  - **逃逸证明**：在修复前提交 `0030597` 运行工作者验收命令 `bash scripts/ci.sh` 全部 `123/123` 通过；既有测试 `router_test.mbt` L447–L474 仅验证了全部指针均无捕获且同批由 `sync_hover` 清理的单一路径，缺少跨 `dispatch`、`sync_hover_for_pointer`、`pointer_leave_viewport` 及「含他节点存活捕获的 `sync_hover`」维度的用例。
  - **逃逸类别**：**B 用例不足**（验证体系正常，缺多指针入口交错与死节点引用保活维度的用例）。
  - **同类普查**：已全量检查 `src/input/router.mbt` 全部死节点监听器自动清理入口（上述 5 处），无遗漏的同类自动清理分支；显式主动销毁入口（`off`、`remove_node_listeners`、`prune_dead_nodes`、`dispose`、`OwnerScope::dispose`）按设计主动清理，不属于本缺陷范围。
  - **复现判断**：当前里程碑 `M-02` 首次出现该「机制·模块」卡片（历史同类 `0` 张），非复现；本步修复须一次性统一收敛全部 5 处同类路径。
  - **阻塞判断依据**：直接破坏 `REQ-04` / `REQ-05` / `REQ-06` / `M-02`（「多指针并发互不干扰」）与 Task 残余容忍 `0` 要求，位于当前里程碑新建源码 `src/input/router.mbt` 内，判阻塞。
- **上一圈预期（Cycle 2 写入）逐条核对**：
  1. 推进预期（工作者交付 `src/input/{events,router,router_test,downstream_test}.mbt`、更新 `moon.pkg` 与 `.mbti`、完成自查、写入 `evidence/cycle-3/`、提交推送并标 `M-02` `待审` 与「工作者提案」）→ **命中**（证据：`62e58be`、`0030597` 已推送至 `origin/locus-hit-test-and-input`，证据与提案齐全）。
  2. 门禁预期（干净克隆 `bash scripts/ci.sh` 三后端零警告 100% 通过、`> 114` 项、`.mbti` 零漂移、边界纯净、`.deps/delta` 零改动、`0` 处 `extern`、双重 `diagnostics().is_clean()` 成立）→ **命中**（干净克隆 `4125 ms`，三后端 `123/123 passed, 0 failed`，但独立对抗探针暴露阻塞实现缺陷 `DEF-01`）。
  3. 预计投入（工作者 `~6–8 min`，验收者 `~3–4 min`）→ **命中**（工作者实测 `~6 min`，验收者实测 `~4 min`）。
  4. 偏离与自查核对：工作者无偏离；双运行时负向变异自查真实有效（移除 `stop_propagation` `break` 失败 `2` 项、提前清 `cap_id` 桶失败 `1` 项）；Cycle 2 验收者 `progress append` 偏离保持连续序列有效。

## 下一步要达成的结果

- **目标里程碑与步**：续用同一步工作者完成 `M-02 / Step 1`（定向修复 `DEF-01` 并补齐全入口多指针回归单测，不重做已验证通过的部分）。
- **必须成立的不变量与输入范围**：
  - **多指针死节点监听器桶引用保活与终态归零不变量（闭合 `DEF-01`）**：
    - 对任一已被场景移除（`!scene.contains(node)`）的节点 `node`，只要 `PointerRouter` 中仍有**任意其他活跃指针**在其 `captured_node` 或 `hover_path` 中引用 `node`，任一自动清理路径（`dispatch` 全部场景 A/B/C、`sync_hover`、`sync_hover_for_pointer`、`pointer_leave_viewport`）均**不得**删除 `node` 的监听器桶；
    - 当最后一个引用 `node` 的活跃指针完成对 `node` 的 `Cancel` / `Leave` 派发并更新其 `captured_node` 与 `hover_path` 后，所有上述自动清理路径都必须**立即**清理 `node` 的死监听器桶并释放对应 `@delta` 子作用域（`listener_count(node) == 0`，且当外层无其余存活监听器时 `router.diagnostics().active_listener_scopes == 0`）；
    - 单指针路径行为不得退化（单指针离开或取消死节点时仍在其 `Cancel`/`Leave` 完成后立即清理死桶，不留残留）；
    - 显式销毁入口（`off`、`remove_node_listeners`、`prune_dead_nodes`、`dispose`、`OwnerScope::dispose()`）语义保持不变。
  - **输入范围（回归测试必须全量覆盖，涵盖全部 5 类同类入口交错）**：
    1. 指针 A 悬停、指针 B 捕获（并悬停）同一节点后卸载，指针 A 先 `dispatch(Move)`，再指针 B `dispatch(Move)`（验证 B 仍触发 `Cancel` + `Leave` 回调且结束后 `listener_count == 0`）；
    2. 指针 A、B 同悬停同一节点后卸载，依次 `sync_hover_for_pointer(scene, A)` 与 `sync_hover_for_pointer(scene, B)`（验证两者均触发 `Leave` 回调且结束后 `listener_count == 0`）；
    3. 指针 A、B 同捕获同一死节点，依次独立 `dispatch`（如 A `Up`/B `Cancel` 或 A `Cancel`/B `Move`）（验证两者均触发 `Cancel` + `Leave` 回调且结束后 `listener_count == 0`）；
    4. 指针 A、B 同悬停同一节点后卸载，A 调用 `pointer_leave_viewport` 后再 `sync_hover`（验证 B 仍触发 `Leave` 回调且结束后 `listener_count == 0`）；
    5. 指针 A、B 同悬停死节点且 B 另持有其他存活节点的捕获；先调用 `sync_hover`（A 收到 `Leave`，B 捕获锁定），随后 B `dispatch(Up)` 释放捕获离开死节点（验证 B 仍触发死节点的 `Leave` 回调且结束后 `listener_count == 0`、子作用域归零）。
- **判定标准与完成条件**：
  - 先复现 `DEF-01` 失败，再一次性闭合全部 5 处自动清理路径的单一引用保活不变量并新增覆盖全部 5 类交错场景的确定性黑盒回归单测；
  - 严格保持并行隔离边界（仅改 `src/input/` 与 `docs/locus-hit-test-and-input/`，源码 `0` 处 `extern`，`.deps/delta` 零改动），执行 `bash scripts/update-mbti.sh && bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部通过且零警告（`> 123` 项，`.mbti` 零漂移），所有生命周期测试满足 `router.diagnostics().is_clean() && rt.diagnostics().is_clean()`；
  - 完成交付前负向变异自查（验证移除跨指针引用保活检查时新增回归测试立即失败），留存输出至 `docs/locus-hit-test-and-input/evidence/cycle-4/`，提交新检查点并推送至 `origin locus-hit-test-and-input`，将 `M-02` 标为 `待审` 并更新下方「工作者提案」。
- **下一圈（Cycle 4）可二元判定的预期与预计投入**：
  1. **推进预期**：续用同一步工作者闭合 `DEF-01` 并新增覆盖全部 5 类交错场景的回归测试、完成负向变异自查、将证据写入 `docs/locus-hit-test-and-input/evidence/cycle-4/`、提交并推送检查点至 `origin locus-hit-test-and-input`、将 `M-02` 标为 `待审` 并写明「工作者提案」。
  2. **门禁预期**：验收者在最后提交干净克隆运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 三后端零警告 100% 通过（总测试数 `> 123`，`.mbti` 零漂移，边界纯净，`.deps/delta` 零改动，`0` 处 `extern`），且原 `PROBE-1`/`2`/`3`/`4`/`9` 形态全部通过、双诊断归零，允许退休 `R-04` 并将 `M-02` 标为 `已完成`。
  3. **预计投入**：工作者定向续修约 `~2–4 min`，Cycle 4 独立验收约 `~2.5–3.5 min`。

## 门禁

- **当前应红**：针对 `DEF-01` 的 5 类多指针并发死节点清理交错场景（`PROBE-1`/`2`/`3`/`4`/`9`：`dispatch`、`sync_hover_for_pointer`、双捕获分次 `dispatch`、`pointer_leave_viewport`、含他节点存活捕获的 `sync_hover`）。
- **完成应绿**：
  - `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && bash scripts/update-mbti.sh && bash scripts/ci.sh`（验收者在最后提交干净克隆透传 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta` 执行）
  - 静态与边界核查：`git diff 72289161e79072245405275792cb39c12201a26f..HEAD --name-only` 仅含 `src/input/` 与 `docs/locus-hit-test-and-input/`；源码 `0` 处 `extern`；`.deps/delta` 零改动；双重 `diagnostics().is_clean()` 全部成立。
- **不得退化**：已完成的 `M-01`（`114/114`）及本步已验证通过的 `123/123` 全量测试在 `native` / `js` / `wasm-gc` 三后端全部保持 100% 通过且零警告。

## 工作者提案

- **本步完成内容（`M-02 / Step 1` 第 1 次续用，闭合 `DEF-01`）**：
  - **先红复现**：在修复前的 `src/input/router_test.mbt` 新增覆盖 `DEF-01` 全部 5 类多指针并发交错场景的确定性回归单测（`DEF-01 regression 1..5`，分别对应 `PROBE-1`/`2`/`3`/`4`/`9`），在未修代码上实测 5/5 稳定失败（`26 tests, 21 passed, 5 failed`；证据：`docs/locus-hit-test-and-input/evidence/cycle-4/red-repro.txt`）。
  - **单一事实源结构性修复**：在 `src/input/router.mbt` 移除分散的 `is_node_referenced_by_later_pointers` / `cleanup_or_defer_dead_node` / `later_pointer_ids` / `deferred_dead_nodes` 与全部无条件 `remove_node_listeners(cap_id)` 副本，建立唯一权威的跨指针死节点引用保活门控 `is_node_referenced_by_any_pointer(node)` + `cleanup_dead_node_if_unreferenced(scene, node)`：
    - `reconcile_hover` 的 `Leave` 循环在派发完当前节点 `Leave` 后立即将其从当前指针 `state.hover_path` 弹出，随即调用 `cleanup_dead_node_if_unreferenced(scene, n)`；
    - 全部 5 类自动死节点清理路径（`reconcile_hover`、`dispatch` Scenario C `Cancel`/`Move|Down|Wheel`/`Up`、`sync_hover`、`sync_hover_for_pointer`、`pointer_leave_viewport`）全部统一收敛至 `cleanup_dead_node_if_unreferenced`，静态审计确认无任何第二条自动清理副本（证据：`docs/locus-hit-test-and-input/evidence/cycle-4/static-checks.txt`）；
    - 单指针路径与显式销毁入口（`off`、`remove_node_listeners`、`prune_dead_nodes`、`dispose`、`OwnerScope::dispose()`）零退化。
  - **全量验证与负向变异自查**：
    - `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 **`128/128 passed, 0 failed`**（基线 `102` + `M-01` `12` + `M-02` `14`），零警告、`.mbti` 零漂移、`.deps/delta` 零改动、源码 `0` 处 `extern`、改动严格限定在 `src/input/` 与 `docs/locus-hit-test-and-input/`（证据：`docs/locus-hit-test-and-input/evidence/cycle-4/ci.txt`）。
    - 负向变异自查（在 `cleanup_dead_node_if_unreferenced` 绕过 `is_node_referenced_by_any_pointer` 门控）：`router_test.mbt` 立即失败 `6` 项（含全部 5 项 `DEF-01` 回归与多指针 `sync_hover`），还原后 `26/26` 全绿（证据：`docs/locus-hit-test-and-input/evidence/cycle-4/self-check-mutation.txt`）。
  - 代码修复检查点提交 `305dc5ccd9f962540975dd005bb23b700fb97cf2`（随后补充证据与记录提交）均已推送至 `origin locus-hit-test-and-input`，已将 `M-02` 标为 `待审`。
- **实际投入**：定向续修活动墙钟约 `~3 min`（落在预计 `~2–4 min` 区间内）。
- **对照预期的完成情况**：
  - 已先红后绿闭合 `DEF-01` 全部 5 处自动清理路径并补齐 5 类多指针交错回归测试，完成负向变异自查，证据落盘 `docs/locus-hit-test-and-input/evidence/cycle-4/`，提交并推送至 `origin locus-hit-test-and-input`，标 `M-02` 为 `待审`。
- **进度量的本步值及来源**：
  - 建议 Cycle 4 验收核验通过后推进 `requirements_verified(up)` 至 `7`（闭合 `REQ-04`、`REQ-05`、`REQ-06`，叠加已验证的 `REQ-01`–`REQ-03` 与 `REQ-07`；`REQ-08` 下游消费已绿，合入 `main` 与干净克隆终验留待 `M-03`），并退休 `R-04`、将 `M-02` 标为 `已完成`。来源：`docs/locus-hit-test-and-input/evidence/cycle-4/{red-repro,ci,static-checks,self-check-mutation}.txt`。
- **下一步提案及理由**：
  - 由 Cycle 4 独立验收者在最后提交干净克隆复验 `DEF-01` 闭合与 `M-02` 全量门禁；验收通过后进入 `M-03 / Step 1`（合并最新 `origin/main`、`bash scripts/ci.sh`、推送分支、`gh pr create --fill`、`gh pr checks --watch`、`gh pr merge --merge` 及 `origin/main` 干净克隆终验）。
- **复评或换量提案**：无。
- **向主 agent 提过的问题及得到的回答**：无。
