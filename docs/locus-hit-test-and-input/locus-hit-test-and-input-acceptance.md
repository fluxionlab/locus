# locus-hit-test-and-input 验收记录

## 未闭合缺陷

当前尚无实现圈运行记录，未闭合缺陷为 `0` 项。

## 根因与范围

- **首次立项评审（`d1`）结论**：**`通过`**，设计文档 `docs/locus-hit-test-and-input/locus-hit-test-and-input.md` 已满足全部四项评审条件（`d0` 阻塞项 `L-01`–`L-03` 均已闭合验证），状态头已置为 `status: 实现中`，进入 `M-01 / Step 1`。
- **运行期复评（`c1`）结论**：**`继续`**（`cycle: 1/4`，`C` 由 `3` 修正为 `4` 并保留旧值）。经独立复现验证 MoonBit 编译器将所有 `*_test.mbt` 无条件识别为黑盒测试文件的硬约束（`L-06`），已存快照 `evidence/snapshots/review-c0` 并同步修订 `D-01`、`R-03`、`M-01` 及本验收口径：生产源码文件名由 `src/input/hit_test.mbt` 改为 `src/input/hit_testing.mbt`（黑盒测试文件保持 `src/input/hit_test_test.mbt`，`D-02` 全部公开类型与函数名保持 100% 不变）。
- **强隔离范围边界**：改动严格限定在 `src/input/` 与 `docs/locus-hit-test-and-input/`；严禁修改 `src/math/`、`src/primitive/`、`src/spatial/`、`src/scene/`、`src/moon.pkg`、`src/locus.mbt`、`.deps/delta` 或仓库根级共享文件；源码 `0` 处 `extern`；`src/input/pkg.generated.mbti` 仅由 `bash scripts/update-mbti.sh` 自动生成且零漂移。

## 下一步要达成的结果

- **目标里程碑与步**：`M-01 / Step 1`（竖切：初始化 `src/input/` 子包并实现精确几何指针命中测试引擎 `hit_test` 及全量黑盒单测，目标退休风险 `R-03`）。
- **必须成立的不变量与输入范围**：
  - **独立包与合规边界（`REQ-01`）**：`src/input/moon.pkg` 仅导入允许上游集合中本步实际使用的包（`--deny-warn` 零未使用包告警），全部 `Eq` 公开类型零 `NaN` 混入，源码 `0` 处 `extern`，`git diff 7228916..HEAD --name-only` 仅含 `src/input/` 与 `docs/locus-hit-test-and-input/`，`.deps/delta` 零改动。
  - **双矩阵、裁剪门控、逆绘制序与奇异/非有限安全（`REQ-02`）**：
    - `hit_test_xy` / `hit_test_xy_with_stats` / `hit_test_xy_all` 传入原始 `NaN` / `±Infinity`（即使原点 `(0,0)` 存在可见图元）直接短路返回 `None` / `(None, 0)` / `[]`；
    - 跳过 `visible == false` 子树与 `W_self` 奇异不可逆子树（零 `NaN`）；
    - 在节点 `W_self` 局部空间先校验自身 `ClipShape`（含 `Rect`、四角独立 `RoundedRect` 切角与任意 `VectorPath`），滚出裁剪区或落于圆角切角外的子节点零误命中；
    - 通过裁剪门控后按逆绘制层叠序（`z_index` 降序支持正负交错，同 `z_index` 按子列表逆序）探测受 `W_children`（含滚动偏移）支配的子节点；
    - 可选空间索引剪枝（`use_spatial_index = true`）在干净帧经紧凑 `allowed_children` 邻接表与全树遍历 100% 等价（含 `hit_test*` / `hit_test_with_stats*` / `hit_test_all*`），千节点平坦画布单点查询访问节点数远小于 `N`（不退化为全量 `children_in_paint_order` 扫描）；脏帧（未 `flush_frame`）自动回退至全树精确遍历零陈旧误判；默认 `use_spatial_index = false` 精确命中无墨水透明热区。
  - **四种 `PointerEvents`、窄相轮廓与路径返回（`REQ-03`）**：
    - 完整实现 `Auto`、`None`、`BoxNone`、`BoxOnly`；
    - 精确窄相判定覆盖 `Container`（自身透传）、`Box`（四角独立圆角切角外透传、`Center`/`Outside` 描边外扩命中、外投影不扩大命中区）、`Path`（`NonZero`/`EvenOdd` 填充含中空圆环穿透及描边轮廓命中）、`TextRun` 与 `Image`；
    - 返回命中 `target`、`local_pos`、`world_pos` 及完整根到目标 `Array[HitTestEntry]`（每项含 `node` 与对应 `W_self` 局部坐标）。
- **判定标准与完成条件**：
  - 交付 `src/input/moon.pkg`、`src/input/hit_testing.mbt`（原规划 `src/input/hit_test.mbt`，`c1` 复评因 MoonBit `*_test.mbt` 后缀硬约束更名；`D-02` 全部公开符号不变）、`src/input/hit_test_test.mbt` 及自动生成的 `src/input/pkg.generated.mbti`；
  - `bash scripts/update-mbti.sh` 零漂移，`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部测试 100% 通过且零警告；
  - 自查覆盖设计非阻塞注意事项中的关键边界并确认通过，留存运行输出至 `docs/locus-hit-test-and-input/evidence/cycle-2/`（Cycle 1 为本次运行期复评，本次步验收为 Cycle 2），提交检查点并推送至 `origin locus-hit-test-and-input`，将 `M-01` 标为 `待审` 并在本文件末尾写明「工作者提案」。
- **下一圈可二元判定的预期与预计投入**：
  1. **推进预期**：`M-01 / Step 1` 续用工作者按修订后口径（`src/input/hit_testing.mbt` + `src/input/hit_test_test.mbt`，`D-02` 公开接口不变）完成全量黑盒测试与自查、留存运行输出至 `docs/locus-hit-test-and-input/evidence/cycle-2/`、提交检查点并推送至 `origin locus-hit-test-and-input`，将 `M-01` 标为 `待审` 并写明「工作者提案」。
  2. **门禁预期**：`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端零警告 100% 通过（总测试数 `> 102`，零失败，`.mbti` 零漂移，改动仅限 `src/input/` 与 `docs/locus-hit-test-and-input/`，`.deps/delta` 零改动，源码 `0` 处 `extern`）。
  3. **预计投入**：在途工作者续用收尾活动墙钟约 `~2–4 min`（主体源码与单测已就绪），验收者 Cycle 2 干净克隆核验约 `~3–4 min`（基于 Q-04 实测单位成本与 `3.2 s` 冷 `ci.sh` 切片）。

## 门禁

- **当前应红（尚未交付）**：`src/input/` 子包、`hit_test` 公开接口与 `src/input/hit_test_test.mbt` 覆盖 `REQ-01`–`REQ-03` 的黑盒测试。
- **完成应绿**：
  - `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && bash scripts/update-mbti.sh && bash scripts/ci.sh`（验收者在最后提交干净克隆透传 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta` 执行）
  - 边界与静态核查：`git diff 7228916..HEAD --name-only` 仅含 `src/input/` 与 `docs/locus-hit-test-and-input/`；`src/input/` 源码 `0` 处 `extern`；`.deps/delta` 工作树干净。
- **不得退化**：基线 `102/102` 项测试在 `native` / `js` / `wasm-gc` 三后端全部保持 100% 通过且零警告。

## 工作者提案

- **本步做了什么**（`M-01 / Step 1`，检查点代码提交 `b53a691d3cad9de0e08a26b1910d96a03757159d`）：
  - 初始化独立纯 MoonBit 子包 `src/input/`（`src/input/moon.pkg` 仅导入本步实际使用的 `fluxionlab/locus/{math,primitive,scene}`，测试依赖 `fluxionlab/delta` 与 `moonbitlang/core/math`；`0` 处 `extern`；`0` 处改动非归属文件）。
  - 在 `src/input/hit_testing.mbt` 实现 `D-02` 定义的全部公开类型与入口：`HitTestEntry`、`HitTestResult`、`HitTestOptions`（非有限或 `<= 0` 的 `tolerance` 规范化为 `None`，保证零 `NaN` `Eq`）、`hit_test`、`hit_test_xy`、`hit_test_with_stats`、`hit_test_xy_with_stats`、`hit_test_all`、`hit_test_xy_all`。
  - 完整实现：原始 `Double` 非有限坐标（`NaN`/`±Infinity`）短路拒绝、`visible == false` 与奇异不可逆 `W_self` 安全跳过、`W_self` 局部空间后代 `ClipShape` 门控（`Rect`、四角独立 `RoundedRect` 切角、`VectorPath`；不裁断自身 `Outside` 描边）、逆绘制层叠序（正负 `z_index` 溢出安全降序 + 同 `z_index` 子列表逆序）、`Auto`/`None`/`BoxNone`/`BoxOnly` 四种穿透语义、五类 `VisualKind` 精确窄相轮廓判定、根到目标完整 `Array[HitTestEntry]` 防御拷贝返回，以及干净帧基于紧凑 `allowed_children` 邻接表的 `O(log N + k * depth)` 空间索引剪枝与脏帧自动全树精确回退。
  - 在 `src/input/hit_test_test.mbt` 交付 12 组全量黑盒测试（覆盖 `REQ-01`–`REQ-03`、`R-03`、`L-05` 非阻塞注意事项及零尺寸负坐标 `Path`、嵌套裁剪、离树节点、极值 `Int32` `z_index`、`-0.0` 规范化等对抗边界），并经 `bash scripts/update-mbti.sh` 自动生成 58 行零漂移 `src/input/pkg.generated.mbti`。
  - 完成交付前自查：通过临时移除 `ClipShape` 门控做负向变异检验，确认黑盒单测立即失败（`10 passed, 2 failed, exit 2`，证据 `evidence/cycle-2/self-check-mutation.txt`），还原后全量 `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 **`114/114 passed, 0 failed`** 且零警告（证据 `evidence/cycle-2/ci.txt`），静态边界检查 100% 合规（证据 `evidence/cycle-2/static-checks.txt`）。已将 `M-01` 标为 `待审`。
- **实际投入**：活动墙钟约 `~6 min`（不含等待 `c1` 独立复评时间；复评回复后收尾约 `~2 min`），费用 `0 美元`，用量「无」。
- **对照预期的完成情况**：
  1. 推进预期：已完成 `src/input/{moon.pkg,hit_testing.mbt,hit_test_test.mbt,pkg.generated.mbti}` 交付、自查、`evidence/cycle-2/` 证据留存、检查点提交推送至 `origin locus-hit-test-and-input`，并标 `M-01` 为 `待审`。
  2. 门禁预期：`bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 `114/114 passed, 0 failed`（`> 102`）、零警告、`.mbti` 零漂移、改动仅限 `src/input/` 与 `docs/locus-hit-test-and-input/`、`.deps/delta` 零改动、源码 `0` 处 `extern`。
- **进度量的本步值及来源**：`requirements_verified` 候选值 `3`（覆盖 `REQ-01`、`REQ-02`、`REQ-03`；来源：`evidence/cycle-2/ci.txt` 与 `evidence/cycle-2/static-checks.txt`，最终数值由 Cycle 2 独立验收者复验并记账）。
- **下一步提案及理由**：待 Cycle 2 独立验收者核验 `M-01` 通过并退休 `R-03` 后，进入 `M-02 / Step 1`（按 `D-03`–`D-05` 实现 `src/input/events.mbt`、`src/input/router.mbt`、`src/input/router_test.mbt`、`src/input/downstream_test.mbt` 并更新 `src/input/moon.pkg` 引入 `fluxionlab/delta/core`）。
- **复评或换量提案**：无（`c1` 运行期复评已闭合 `hit_test.mbt -> hit_testing.mbt` 命名约束，当前进度量 `requirements_verified(up)` 准确反映剩余工作）。
- **向主 agent 提过的问题及得到的回答**：
  - 问题：MoonBit 编译器将所有 `*_test.mbt` 文件识别为黑盒测试文件，导致 `src/input/hit_test.mbt` 无法作为库源码导出 `.mbti`；申请更名为 `src/input/hit_testing.mbt`（公开 API 与测试文件名不变）。
  - 回答：经主 agent 提请 `c1` 运行期独立复评（结论 `继续`，账本 `L-06`）正式批准修订 `D-01`、`R-03`、`M-01` 及验收记录，确认使用 `src/input/hit_testing.mbt` 并将本步证据写入 `docs/locus-hit-test-and-input/evidence/cycle-2/`。
