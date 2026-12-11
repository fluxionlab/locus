# locus-facade-and-parity 验收记录

## 未闭合缺陷

无（首次立项评审已通过，尚未进入实现圈）。

## 根因与范围

无（基线 `c1691d3` 三后端 `150/150` 全绿，零既有失败）。

## 下一步要达成的结果

- **目标步**：`M-01 / Step 1`（统一根门面 `fluxionlab/locus` + 可执行 `README.mbt.md` 竖切片）
- **覆盖要求与退休风险**：覆盖 `REQ-01`、`REQ-02`、`REQ-03`（及 `REQ-07`、`REQ-08` 在本里程碑的增量成立）；本步验收通过后退休风险 `R-03`。
- **要成立的不变量与完成条件**：
  1. 根包 `src/` 聚合重导出 `math`（10 类型）、`primitive`（27 类型/枚举）、`spatial`（3 类型）、`scene`（3 类型）、`input`（13 类型/枚举 + 6 命中函数）、`display_list`（10 类型/枚举 + 6 管线/编解码函数 + 6 `WIRE_*` 常量）全部 `84` 个子包公开符号（零命名冲突），保留 `version() -> String`，并提供 `D-03` 定义的 `6` 个顶层便捷函数（`scene_graph`、`pointer_router`、`wire_encoder`、`render_frame`、`render_frame_with_stats`、`render_frame_wire`）；`src/pkg.generated.mbti` 由 `bash scripts/update-mbti.sh` 自动生成、零漂移、全部 `91` 个公开符号在列且无任何内部私有槽位结构暴露。
  2. `src/locus_test.mbt` 仅经由 `@locus` 与 `@delta`（零子包直连别名）黑盒覆盖六大子包全部重导出类型/枚举/函数/常量及 `6` 个顶层便捷入口（含多帧 `WireEncoder` 复用与静态 0 指令帧验证），测试结束时相关诊断严格归零。
  3. `README.mbt.md` 包含覆盖响应式场景构建与 `@delta` 绑定、滚动圆角裁剪容器与 IME `local_to_world_rect` 查询、脏区显示列表生成/8 字节对齐二进制编解码往返与静态帧 0 指令、以及 `hit_test` + `PointerRouter` 事件路由的 `4` 组可执行 `mbt check` doctest，且每组校验清理后诊断归零。
  4. 保持六大子包单向无环 DAG 与既有全部 `150` 项单测零回归；全仓 `src/` 保持 `0` 处 `extern`；`.deps/delta` 零改动；未改动 `prompt/locus.md` 或其它已完成任务文档目录；所有新增源码文件名不以 `_test.mbt` / `_wbtest.mbt` 结尾（测试文件除外）。
  5. 交给验收前完成至少一次正向 + 负向自查（例如临时破坏某项重导出或 doctest 断言确认门禁变红后还原），输出证据至 `docs/locus-facade-and-parity/evidence/cycle-1/`，全量门禁通过后提交检查点并执行 `git push origin main`（`HEAD == origin/main`），将 `M-01` 标为 `待审`。
- **判定标准**：
  - `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端零警告 100% 通过（含 `README.mbt.md` doctest、`.mbti` 零漂移、`.deps/delta` 零改动）；
  - 三后端全包 `--release --deny-warn`（按 `D-06` 显式枚举全部 7 个包 + `README.mbt.md`）零警告 100% 通过；
  - `src/pkg.generated.mbti` 静态符号脚本核验覆盖全部 `91` 个公开符号（`66` 类型 + `12` 重导出函数 + `6` `WIRE_*` 常量 + `7` 根包自有函数）、`0` 缺失、`0` 私有槽位结构泄漏；
  - `src/locus_test.mbt` 与 `README.mbt.md` 无 `@math.`/`@primitive.`/`@spatial.`/`@scene.`/`@input.`/`@display_list.` 直接子包引用；`grep -rnE '\bextern\b' src/` 输出为空；`git rev-parse HEAD == git rev-parse origin/main`。
- **下一圈（Cycle 1）可二元判定的预期与预计投入**：
  1. **推进预期**：`M-01 / Step 1` 交付统一根门面、`src/pkg.generated.mbti`、`src/locus_test.mbt` 与 `4` 组 `README.mbt.md` 可执行 doctest，在干净克隆上一次性通过 `M-01` 全部验收条件，`requirements_verified(up)` 由 `0` 推进至 `3`，风险 `R-03` 退休。
  2. **门禁预期**：干净克隆上 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 与 `D-06` 三后端全包 `--release --deny-warn` 均 100% 零警告通过，`src/` 保持 `0` 处 `extern`，`.deps/delta` 零改动，且 `HEAD == origin/main`。
  3. **预计投入**：工作者 `M-01 / Step 1` 活动墙钟 `~5–8 min`，独立验收者 `Cycle 1` 活动墙钟 `~3–4 min`（付费验证 `0 美元`）。

## 门禁

- **当前应红（待 M-01 实现后转绿）**：
  - `src/pkg.generated.mbti` 全量 `91` 公开符号完整性脚本核验（当前仅导出 `version()`）。
- **完成应绿 / 不得退化**：
  - `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（三后端 debug + `README.mbt.md` doctest + `moon fmt --check` + `.mbti` 零漂移 + `.deps/delta` 零改动）
  - 三后端全包 `--release --deny-warn`：
    ```bash
    PKGS=(); while IFS= read -r f; do PKGS+=("$(dirname "$f")"); done < <(find ./src -name "moon.pkg" | sort)
    moon test --deny-warn --target native --release "${PKGS[@]}" README.mbt.md
    moon test --deny-warn --target js --release "${PKGS[@]}" README.mbt.md
    moon test --deny-warn --target wasm-gc --release "${PKGS[@]}" README.mbt.md
    ```
  - `grep -rnE '\bextern\b' src/`（输出为空）
  - `git -C .deps/delta diff --exit-code`（退出 0）
  - `test "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)"`（退出 0）

## 工作者提案

- **本步（`M-01 / Step 1`）完成内容**：
  - 更新 `src/moon.pkg`：按 `D-01` 导入 `fluxionlab/delta/core` 与六大内部子包（`math`、`primitive`、`spatial`、`scene`、`input`、`display_list`），保留 `import { "fluxionlab/delta" } for "test"`。
  - 新增 `src/facade.mbt`：按 `D-02` 通过 `pub using` 全量重导出六大子包全部 `66` 个公开类型/枚举、`12` 个顶层公开函数与 `6` 个 `WIRE_*` 常量（零命名冲突、零内部私有槽位结构暴露）；按 `D-03` 新增 6 个零逻辑拷贝、纯委托顶层便捷入口（`scene_graph`、`pointer_router`、`wire_encoder`、`render_frame`、`render_frame_with_stats`、`render_frame_wire`），保留 `src/locus.mbt` 的 `version() -> String`。
  - 通过 `bash scripts/update-mbti.sh` 自动生成 `src/pkg.generated.mbti`（`91` 个公开符号：`66` 类型别名 + `19` 函数 + `6` 常量，`0` 根包自有结构体）。
  - 扩展 `src/locus_test.mbt`：新增 5 组仅导入 `@locus` 与 `@delta`（零子包直连别名）的黑盒测试，全量覆盖六大子包 84 个重导出符号 + 7 个根包自有函数，并按评审注意事项 `L-03` 显式覆盖脏帧后接静态 0 指令帧复用同一 `WireEncoder` 的 `render_frame_wire` 路径（校验 `last_byte_length()` 正确收缩至 `WIRE_HEADER_BYTES = 24` 且两帧 8 字节对齐无损解码），所有测试结束验证相关诊断归零。
  - 重写 `README.mbt.md` 并参照上游 `.deps/delta/src/README.mbt.md` 建立软链 `src/README.mbt.md -> ../README.mbt.md`（根因发现：因 `moon.mod` 设置 `source = "src"`，原先仓库缺少 `src/README.mbt.md` 软链导致 `moon test ... README.mbt.md` 静默跳过根目录 `README.mbt.md`；建立该软链后 `bash scripts/ci.sh` 与三后端 `--release` 门禁真实编译、格式检查并执行全部 4 组 `mbt check` doctest，总测试数从基线 `150` 增至 `158` = `149` 既有子包测试 + `5` 根包黑盒测试 + `4` `README.mbt.md` 可执行 doctest）。
  - 完成正向全量门禁与两项负向自查（A：临时移除 `WIRE_MAGIC` 重导出触发编译失败；B：临时篡改 `README.mbt.md` 首条 doctest 断言触发 `moon test` 失败，证明 doctest 真实执行；还原后均全绿），全部证据存入 `docs/locus-facade-and-parity/evidence/cycle-1/`，已将 `M-01` 标为 `待审`。
- **检查点提交标识**：代码检查点 `0fc92a30379210d38434c67899af03af87d5de76`（`feat(facade): add unified root facade, black-box tests, and executable README doctests`），随后提交流程文档/证据并执行 `git push origin main`。
- **实际投入**：活动墙钟 `~5 min`（预计 `5–8 min`）；付费验证 `0 美元`；用量：无。
- **对照预期的完成情况**：
  1. `src/pkg.generated.mbti` 91/91 符号完整性审计通过（`66` 类型 + `12` 重导出函数 + `6` `WIRE_*` 常量 + `7` 根包自有函数，`0` 缺失、`0` 额外、`0` 私有槽位泄漏；证据：`evidence/cycle-1/mbti-symbol-audit.txt`）。
  2. `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 在 `native`/`js`/`wasm-gc` 三后端全部 `158/158 passed, 0 failed`，零警告，`.mbti` 零漂移，`.deps/delta` 零改动；三后端全包 `--release --deny-warn` 全部 `158/158 passed, 0 failed`（证据：`evidence/cycle-1/gates.txt`）。
  3. 静态纯净性核验：`src/` `0` 处 `extern`，`src/locus_test.mbt` 与 `README.mbt.md` `0` 处子包直连别名，负向自查 A/B 均按预期拦截并还原全绿（证据：`evidence/cycle-1/negative-self-check.txt`）。
- **进度量的本步值及来源**：待独立验收者在干净克隆上复验后由验收者实测并更新 `requirements_verified(up)`（本步已备齐 `REQ-01`、`REQ-02`、`REQ-03` 全部证据及 `REQ-07`/`REQ-08` 本里程碑增量门禁，预期由 `0` 推进至 `3`）。
- **下一步提案及理由**：建议 `Cycle 1` 验收通过并关闭 `M-01`、退休 `R-03` 后，推进至 `M-02 / Step 1`（实现 `src/desktop_e2e_test.mbt` 链路 1、`src/canvas_e2e_test.mbt` 链路 2 与 `src/parity_stress_test.mbt` 2,048 轮 Perceus 零泄漏压力测试，覆盖 `REQ-04`–`REQ-08` 并退休 `R-04`/`R-05`）。
- **复评或换量提案**：无（当前方案、估算与进度量均成立；`src/README.mbt.md -> ../README.mbt.md` 为使 `REQ-03` 既有门禁真实执行 `README.mbt.md` doctest 的必要补齐，完全处于 `REQ-07` 允许的 `src/` 范围内且与上游 `.deps/delta` 一致）。
- **向主 agent 提过的问题及得到的回答**：无。
