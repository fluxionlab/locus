# locus-facade-and-parity 验收记录

## 未闭合缺陷

无（`M-01` 已于 `Cycle 1` 在干净克隆 `cf7cf46` 上通过独立验收并标为 `已完成`，风险 `R-03` 已退休，无实现缺陷或验证缺口）。

## 根因与范围

无（基线 `c1691d3` 及 `M-01` 检查点 `cf7cf46` 在 `native` / `js` / `wasm-gc` 三后端 debug 与 `--release --deny-warn` 下全部 `158/158` 通过，零既有失败与回归；工作树中 `src/README.mbt.md -> ../README.mbt.md` 软链使 `README.mbt.md` 全部 4 组 doctest 在干净克隆上真实编译与执行一次）。

## 下一步要达成的结果

- **目标步**：`M-02 / Step 1`（三大 L3 宿主端到端集成验收 + 2,048 轮 Perceus 零泄漏三后端压力门禁 + 全量同步终验）
- **覆盖要求与退休风险**：覆盖 `REQ-04`、`REQ-05`、`REQ-06`、`REQ-07`、`REQ-08`；本步验收通过后退休风险 `R-04`、`R-05` 并完成任务终验。
- **要成立的不变量与完成条件**：
  1. **链路 1（Desktop 120Hz VSync 全屏控件帧循环，`REQ-04`）**：在 `src/desktop_e2e_test.mbt` 中仅经由 `@locus` 与 `@delta`（零子包直连别名）端到端验证：
     - 集成 `@delta.QueueScheduler`、派生 `Computed` 悬停/激活材质与 `RxList` 批量 `Splice`/`Reorder`；
     - 模拟 `@layout` 64 位 `user_tag` 批量增量布局帧，验证同帧槽位销毁并复用后过期 `user_tag` 被代数校验严格拦截（ABA 安全），以及 `ShapedTextId` 替换与卸载后的退役排空完整无遗漏；
     - 滚动容器内子节点经 `local_to_world_rect` 查询桌面 IME 光标世界矩形严格符合 `W_self` / `W_children` 分离语义；
     - 4K 视口（`3840 × 2160`）下左上角 `(10, 10, 2, 18)` 闪烁光标与右下角 `(3800, 2130, 16, 16)` 状态点并发更新输出严格 `2` 个独立脏矩形且总重绘面积 `< 1000.0 px²`（不退化为全屏重绘）；
     - 脏区裁剪 `DisplayFrame` 满足 `culled_subtrees > 0`、`is_stack_balanced()`，经可复用 `WireEncoder` 编码后 `inspect_wire_layout` 逐记录 8 字节对齐（`byte_offset % 8 == 0`），`decode_frame` 无损等价往返，且后续静态帧输出 0 指令；
     - `PointerRouter` 完成拖拽捕获（含跨界移出裁剪区仍路由至捕获节点）、LCA Hover `Enter`/`Leave` 派生与 `stop_propagation` 冒泡截断全链路闭环；
     - 用例结束时 `scene.diagnostics().is_clean()`、`router.diagnostics().is_clean()`、`rt.diagnostics().is_clean()` 严格全部为 `true`。
  2. **链路 2（Web & Mobile 嵌入式自由矢量画布，`REQ-05`）**：在 `src/canvas_e2e_test.mbt` 中仅经由 `@locus` 与 `@delta`（零子包直连别名）端到端验证：
     - `1e7 px` 超大世界坐标平移+缩放往返精度不退化（误差 `< 1e-6`），高分屏 `with_pixel_snap(2.0)` 相邻半像素兄弟无缝闭合，且 Wire `f64` 编解码无损往返；
     - 多层嵌套四角独立圆角裁剪组，结合含显式 `QuadTo`/`CubicTo` 曲线段的自由贝塞尔路径（参账本注意事项 `L-01`）与 `EvenOdd`（自交中空穿透）/ `NonZero`（同向实心 vs 反向中空）填充规则，验证配对裁剪/路径 `RenderOp` 输出及精确几何轮廓、切角与中空穿透命中判定；
     - 带大模糊半径外阴影节点在同帧变更、高速跨屏位移、隐藏（`visible = false`）与卸载（`remove_node`）各阶段，上一帧含阴影外扩的完整渲染世界包围盒 `100%` 落入当帧输出脏矩形覆盖范围（零幽灵像素残影）；
     - 静止指针下方节点经动画移走、隐藏或卸载后，调用 `sync_hover` 自动派生精确 `Leave`/`Enter` 事件（且不冒泡）；
     - 每组用例结束时三重诊断严格全部为 `true`。
  3. **三后端 Perceus 零泄漏压力门禁（`REQ-06`）**：在 `src/parity_stress_test.mbt` 中仅经由 `@locus` 与 `@delta`（零子包直连别名）使用确定性伪随机序列执行不少于 `2,000` 轮（设计目标 `2,048` 轮）混合生命周期压力操作（动态父子嵌套 `OwnerScope` 创毁、深层节点增删与 `reparent`/环路拦截、响应式闭包覆盖重绑、`@delta.batch` 与 `QueueScheduler` 更新、`RxList` `Splice`/`Reorder`/`SetAt`/`Clear`、`ShapedTextId` 唯一轮换与全额退役校验、多指针事件派发与监听器/拖拽捕获中途卸载节点或销毁作用域、交替帧渲染/Wire 编解码/`sync_hover`），在 `native` / `js` / `wasm-gc` 三后端的 debug 与 `--release --deny-warn` 下全部通过，且严格断言空间索引不变量成立、`ShapedTextId` 退役总量等于分配总量、以及终态 `scene.diagnostics().is_clean()`、`router.diagnostics().is_clean()`、`rt.diagnostics().is_clean()` 全部为 `true`。
  4. **边界、零回归与远端同步（`REQ-07`、`REQ-08`）**：
     - 仅改动允许范围内的文件；若端到端测试暴露既有子包跨层真实缺陷，须按根因在对应子包最小修复（保持六子包单向无环 DAG 与既有全部子包单测零回归，并用 `bash scripts/update-mbti.sh` 同步 `.mbti`）；
     - 全仓 `src/` 保持 `0` 处 `extern`，`.deps/delta` 零改动，不修改 `prompt/locus.md` 或其它已完成任务文档目录；新增全部测试文件均无 `@math.`/`@primitive.`/`@spatial.`/`@scene.`/`@input.`/`@display_list.` 直连别名；
     - 交给验收前完成正向全量门禁与至少一次负向自查（验证漏清理/阴影漏报/Wire 篡改或 ABA 未拦截可被新套件稳定捕获后还原），证据写入 `docs/locus-facade-and-parity/evidence/cycle-2/`；提交检查点并执行 `git push origin main`（`HEAD == origin/main`），将 `M-02` 标为 `待审`。
- **判定标准**：
  - 干净克隆上 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端零警告 100% 通过（`.mbti` 零漂移、`.deps/delta` 零改动）；
  - 干净克隆上 `D-06` 三后端全包 `--release --deny-warn`（全部 7 个包 + `README.mbt.md`）零警告 100% 通过；
  - `src/{locus,desktop_e2e,canvas_e2e,parity_stress}_test.mbt` 与 `README.mbt.md` 零子包直连别名；`grep -rnE '\bextern\b' src/` 输出为空；`git diff --name-only c1691d3..HEAD` 严格在允许边界内；`git rev-parse HEAD == git rev-parse origin/main`。
- **下一圈（Cycle 2）可二元判定的预期与预计投入**：
  1. **推进预期**：`M-02 / Step 1` 交付 `src/desktop_e2e_test.mbt`、`src/canvas_e2e_test.mbt` 与 `src/parity_stress_test.mbt`（`>= 2,000` 轮），在干净克隆上通过全部 3 份契约与终验核查，`requirements_verified(up)` 由 `3` 推进至 `8`，风险 `R-04`、`R-05` 退休，任务状态达到 `已完成`。
  2. **门禁预期**：干净克隆上 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 与 `D-06` 三后端全包 `--release --deny-warn` 均 100% 零警告通过，三重诊断全部严格归零，全仓 `0` 处 `extern`，`.deps/delta` 零改动，且 `HEAD == origin/main`。
  3. **预计投入**：工作者 `M-02 / Step 1` 活动墙钟 `~6–10 min`，独立验收者 `Cycle 2` 活动墙钟 `~3–5 min`（付费验证 `0 美元`）。

## 门禁

- **当前应红（待 M-02 实现后转绿）**：
  - `test -f src/desktop_e2e_test.mbt && test -f src/canvas_e2e_test.mbt && test -f src/parity_stress_test.mbt`（三大端到端与 2,048 轮压力测试文件尚未创建）。
- **完成应绿 / 不得退化**：
  - `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（三后端 debug + `README.mbt.md` doctest + `moon fmt --check` + `.mbti` 零漂移 + `.deps/delta` 零改动）
  - 三后端全包 `--release --deny-warn`（`D-06`）：
    ```bash
    PKGS=(); while IFS= read -r f; do PKGS+=("$(dirname "$f")"); done < <(find ./src -name "moon.pkg" | sort)
    moon test --deny-warn --target native --release "${PKGS[@]}" README.mbt.md
    moon test --deny-warn --target js --release "${PKGS[@]}" README.mbt.md
    moon test --deny-warn --target wasm-gc --release "${PKGS[@]}" README.mbt.md
    ```
  - `grep -rnE '@(math|primitive|spatial|scene|input|display_list)\.' src/locus_test.mbt src/desktop_e2e_test.mbt src/canvas_e2e_test.mbt src/parity_stress_test.mbt README.mbt.md`（输出为空）
  - `grep -rnE '\bextern\b' src/`（输出为空）
  - `git -C .deps/delta diff --exit-code`（退出 0）
  - `test "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)"`（退出 0）

## 工作者提案

- **本步做了什么**（代码检查点 `f0debbab720e686ff7d9f9ab35eb7a16e1c70514`）：
  1. **`src/desktop_e2e_test.mbt`（链路 1，`REQ-04`，2 个端到端用例）**：仅通过 `@locus` 与 `@delta`（零子包直连别名）完整覆盖 Desktop 120Hz VSync 全屏控件帧循环：`@delta.QueueScheduler` 延迟调度、`Computed` 悬停/激活材质派生、`RxList` 批量 `splice` 与 `reorder`、模拟 `@layout` 64 位 `user_tag` 批量增量布局与同帧销毁槽位复用 ABA 代数拦截、`ShapedTextId` 替换与卸载退役全额排空、滚动容器 `W_self`/`W_children` 分离与桌面 IME `local_to_world_rect`、4K（`3840 × 2160`）双微脏区（`(10, 10, 2, 18)` + `(3800, 2130, 16, 16)`，严格 `2` 独立脏矩形且总重绘面积 `< 1000.0 px²`、`culled_subtrees >= 12`）、可复用 `WireEncoder` 8 字节对齐编码（`inspect_wire_layout` 逐记录校验）+ `decode_frame` 无损往返 + 静态帧 0 指令验证，以及 `PointerRouter` 跨裁剪区边界拖拽捕获、LCA Hover `Enter`/`Leave` 与 `stop_propagation` 冒泡截断闭环；两组用例结束均严格断言三重 `diagnostics().is_clean()`。
  2. **`src/canvas_e2e_test.mbt`（链路 2，`REQ-05` + `L-01`，4 个端到端用例）**：仅通过 `@locus` 与 `@delta` 完整覆盖 Web & Mobile 嵌入式自由矢量画布：`1e7 px` 超大世界坐标平移+缩放往返精度（`< 1e-6`）与 `with_pixel_snap(2.0)` 相邻半像素兄弟无缝闭合及 `f64` Wire 无损往返；双层嵌套非对称四角 `RoundedRect` 裁剪组 + 显式 `QuadTo`/`CubicTo` 闭合贝塞尔曲线路径 + `EvenOdd` 自交五角星中空穿透 + `NonZero` 同向实心/反向中空同心圆环的 `RenderOp` 输出与精确几何轮廓/切角/空洞命中；大模糊半径外阴影（`blur_radius = 24.0, spread_radius = 6.0`）同帧多变、高速跨屏位移、隐藏与卸载四阶段旧阴影外扩世界包围盒 `100%` 覆盖零幽灵像素残影；静止指针下方节点动画移走、隐藏与卸载后 `sync_hover` 自动派生非冒泡 `Leave`/`Enter`；全部用例结束均断言三重 `diagnostics().is_clean()`。
  3. **`src/parity_stress_test.mbt`（`REQ-06`，1 个 2,048 轮压力用例）**：仅通过 `@locus` 与 `@delta` 使用固定种子确定性 32 位 Xorshift PRNG 执行 `2,048` 轮混合生命周期压力循环（动态父子嵌套 `OwnerScope` 创毁、深层节点增删与 `reparent`/非法环路强制拦截、`visual`/`local_transform`/`visible`/`z_index`/`scroll_offset` 闭包覆盖重绑与解绑、`@delta.batch` + `QueueScheduler`、`RxList` `splice`/`reorder`/`set`/`clear`、唯一递增 `ShapedTextId` 分配替换与 1-to-1 全额去重退役校验、多指针 `0..3` 事件派发/作用域监听器/拖拽捕获中途卸载节点自愈、每 8 轮 `render_frame_wire`+`decode_frame`+`sync_hover`、每 64 轮空间索引不变量校验、每 256 轮阶段性全池回收校验），并断言 `cycle_rejections > 0`、`rx_list_ops > 0`、`capture_unloads > 0`、`callback_hits > 0`、`allocated_shaped >= 100`、`retired_shaped == allocated_shaped`、`scene.validate_spatial_invariants()` 及终态 `scene`/`router`/`rt` 三重 `diagnostics().is_clean()`。
  4. **未暴露跨层子包缺陷**：既有六大子包与根门面一次端到端贯通，无需修改任何子包源码或 `.mbti`。
  5. **负向自查与全量门禁**：执行 3 组负向变异探针（Probe A：`desktop_e2e_test.mbt` Wire 首字节篡改；Probe B：`canvas_e2e_test.mbt` 卸载阴影节点跳过导致残影脏区漏报；Probe C：`parity_stress_test.mbt` 注释 `session_scope.dispose()` 导致 `@delta.Runtime` 诊断泄漏），三组均稳定退出码 `2`（精准捕获失败），还原后 `bash scripts/ci.sh` 与 `D-06` 三后端全包 `--release --deny-warn` 全部 `165/165 passed, 0 failed` 零警告通过（较 `M-01` 的 `158` 项新增 `7` 项端到端与压力测试）；静态检查确认根包测试与 `README.mbt.md` `0` 处子包直连别名、全仓 `src/` `0` 处 `extern`、`.deps/delta` 零改动；已将 `M-02` 标为 `待审` 并推送同步 `origin main`。
- **实际投入**：活动墙钟 `~7 min`（符合预计投入 `~6–10 min`）；付费验证 `$0`。
- **对照预期的完成情况**：`M-02 / Step 1` 全部 4 类完成条件与门禁自查项均已达成并留存证据于 `docs/locus-facade-and-parity/evidence/cycle-2/{negative-self-check.txt,gates.txt}`，交独立验收者在干净克隆上复验判定。
- **进度量的本步值及来源**：待独立验收者复验 `REQ-04`–`REQ-08` 后核定 `requirements_verified(up)`（工作者实测 `8/8` 要求具备通过证据，来源：`docs/locus-facade-and-parity/evidence/cycle-2/gates.txt`）。
- **下一步提案及理由**：由独立验收者在最新提交的干净克隆上执行 `Cycle 2` 全量终验（`bash scripts/ci.sh`、`D-06` 三后端 `--release --deny-warn`、对抗探针、静态边界/零 `extern`/`.deps/delta`/`HEAD == origin/main` 核验）；若全部通过，将 `M-02` 标为 `已完成`、退休 `R-04` 与 `R-05`、更新 `requirements_verified(up)` 至 `8` 并将任务状态置为 `已完成`。
- **复评或换量提案**：无（进度量与既定计划 `C = 2` 完全吻合，无决定证伪或估算失准）。
- **向主 agent 提过的问题及得到的回答**：无。
