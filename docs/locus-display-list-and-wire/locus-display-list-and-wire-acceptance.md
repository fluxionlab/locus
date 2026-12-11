# locus-display-list-and-wire 验收记录

## 未闭合缺陷

无（Cycle 1 验收通过：`M-01` 已闭合、`R-03` 已退休，无阻塞或非阻塞实现缺陷与验证缺口）。

## 根因与范围

- **并行隔离范围**：仅允许新建和修改 `src/display_list/` 与 `docs/locus-display-list-and-wire/`；严禁改动 `src/math/`、`src/primitive/`、`src/spatial/`、`src/scene/`、`src/moon.pkg`、`src/locus.mbt`、只读上游 `.deps/delta` 或任何仓库根级共享文件。
- **已完成里程碑**：`M-01`（`REQ-01`–`REQ-04` 已确立，`R-03` 已退休；干净克隆 `7f29305` 三后端 `113/113` 全绿、零警告、`.mbti` 零漂移，独立对抗探针三后端 `13/13` 全绿；证据：`docs/locus-display-list-and-wire/evidence/cycle-1/acceptance-clean-clone.txt`）。
- **当前里程碑**：`M-02`（覆盖 `REQ-05`、`REQ-06`、`REQ-07` 与 `REQ-08` 下游消费/`.mbti` 部分，目标退休风险 `R-04`，并完成 `R-05` 的下游消费核验）。

## 下一步要达成的结果

- **当前步**：`M-02 / Step 1`（8 字节自然对齐小端扁平二进制编解码协议、可复用 `WireEncoder`、防御性 `decode_frame`、布局审计辅助 `inspect_wire_layout` 与下游 `Q-07` 消费核验）。
- **必须成立的不变量与判定标准**：
  1. **依赖与强隔离边界（`REQ-01`、`D-01`）**：仅在 `src/display_list/` 新增编解码源码与测试，并在 `src/display_list/moon.pkg` 主包仅按实际消费补充 `"moonbitlang/core/buffer"`；源码保持 `0` 处 `extern`；`src/display_list/pkg.generated.mbti` 由 `bash scripts/update-mbti.sh` 自动生成且零漂移；`git diff c74ef3f..HEAD --name-only` 严格限定于 `src/display_list/` 与 `docs/locus-display-list-and-wire/`，`.deps/delta` 零改动。
  2. **24 字节小端帧头、32 字节脏区与可复用 `WireEncoder`（`REQ-05`、`D-04`、`D-05`）**：
     - 导出协议常量 `WIRE_MAGIC = 0x5344434CU`（ASCII `"LCDS"` LE）、`WIRE_VERSION = 1`、`WIRE_HEADER_BYTES = 24`、`WIRE_RECT_BYTES = 32`、`WIRE_ALIGNMENT = 8`、`WIRE_FLAG_PIXEL_SNAPPED = 1`；
     - 帧头精确 24 字节 LE（`magic`/`version`/`damage_count`/`command_count`/`byte_length`/`flags`），脏矩形区每条 32 字节（`4 × f64` LE）；
     - `WireEncoder` 内部复用 `@buffer.Buffer`（连续编码大帧 → 小帧 → 静态空帧零残留污染），与便捷入口 `encode_frame(DisplayFrame) -> Bytes` 输出逐字节一致，且 `DisplayFrame` 零序列化只读结构化访问继续保持完整可用。
  3. **全记录与全 64 位字段 8 字节自然对齐铁律（`REQ-06`、`D-04`、`D-05`）**：
     - 帧头（`24 B`）、每条脏区（`32 B`）、每条指令记录偏移 `offset % 8 == 0`、记录长度 `record_bytes >= 8 && record_bytes % 8 == 0`、总字节长 `% 8 == 0`，全部 `Double`（`f64`）与 64 位字段偏移严格 `% 8 == 0`，全部填充位显式写 `0`；
     - 提供 `inspect_wire_layout(Bytes) -> Result[(WireHeader, Array[WireRecordSpan]), WireError]` 供字节级逐条对齐断言。
  4. **全变体无损解码往返与全类畸形流类型安全报错（`REQ-07`、`D-04`、`D-05`）**：
     - `decode_frame(Bytes) -> Result[DisplayFrame, WireError]` 覆盖全部 17 项 `RenderOp` 及嵌套材质（`None`/`Solid`/线性与径向多停靠点渐变）、`StrokeStyle`（全部 `Cap`/`Join`/`Alignment`）、内外多层 `BoxShadow`、含 `MoveTo`/`LineTo`/`QuadTo`/`CubicTo`/`Close` 与 `NonZero`/`EvenOdd` 的 `VectorPath`、带基线与装饰的 `TextRun`、带源矩形/适配模式/圆角的 `Image` 及离屏透明/混合层，在 `native`/`js`/`wasm-gc` 三后端实现 `decode_frame(encode_frame(frame)) == Ok(frame)` 100% 比特无损往返（含 `1e7 px` 大坐标与极值）；
     - 负向测试覆盖空流/短帧头、错误魔数、不兼容版本、非零保留标志位、总长非 8 字节对齐、`byte_length` 失配、负计数（`damage_count`/`command_count`/`stop_count`/`cmd_count`）、载荷截断、非 8 字节对齐 `record_bytes`、记录内长度失配、非零填充字节、未知 `opcode`、非法枚举标签、非法布尔标记、非有限浮点（`NaN`/`+Inf`/`-Inf`）、非法值域（参考评审账本 `L-05` 清单）、尾随多余字节、以及下溢/未闭合/交叉错配状态栈流，一律安全返回明确 `Err(WireError)` 绝不 panic。
  5. **下游 `Q-07` 零修改消费核验（`REQ-08`、`R-05`）**：新增 `src/display_list/downstream_test.mbt` 端到端演练两大跨宿主链路（Desktop 120Hz VSync 4K 双角微脏区 + `@delta.RxList` + `ShapedTextId` 编码解码往返；Web/Mobile 嵌入式 `1e7 px` 自由画布 + 圆角裁剪 + 贝塞尔路径 + 大阴影位移零序列化读取）并验证 `scene.diagnostics().is_clean() && rt.diagnostics().is_clean()`。
- **完成条件**：完成 `src/display_list/` 编解码实现、`wire_test.mbt`、`downstream_test.mbt` 与 `.mbti` 自动更新；自查通过且 `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部通过且零警告；提交检查点并推送至 `origin locus-display-list-and-wire`；将 `M-02` 标为 `待审` 并提交「工作者提案」。
- **下一圈可二元判定的预期与预计投入（供 Cycle 2 验收核对）**：
  1. `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 在检查点提交的干净克隆上于 `native` / `js` / `wasm-gc` 三后端 100% 通过、零警告、`.mbti` 零漂移，`wire_test.mbt` 与 `downstream_test.mbt` 覆盖全部 17 项 `RenderOp` 无损往返、逐记录 8 字节对齐审计、跨帧 `WireEncoder` 复用无残留、全类畸形/截断/未对齐/非有限浮点/栈失衡负例安全返回 `Err(WireError)` 及 `Q-07` 双宿主端到端链路且诊断归零。
  2. `git diff c74ef3f..HEAD --name-only` 严格限定于 `src/display_list/` 与 `docs/locus-display-list-and-wire/`，源码 `0` 处 `extern`，`.deps/delta` 零改动，检查点已推送至 `origin locus-display-list-and-wire`。
  3. 预计投入：工作者 `~6–8 min`（1 步），验收者 `~3–4 min`（含干净克隆冷运行 `ci.sh` 与二进制对抗探针）。

## 门禁

- **当前应红**：`src/display_list/` 二进制协议编解码层与 `wire_test.mbt` / `downstream_test.mbt` 尚未实现（`REQ-05`–`REQ-07` 与 `REQ-08` 下游消费未交付）。
- **完成应绿**：
  - `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（于检查点提交的干净克隆上三后端全绿、零警告、`.mbti` 零漂移）
  - 范围与隔离核查：`git diff c74ef3f..HEAD --name-only` 仅含 `src/display_list/` 与 `docs/locus-display-list-and-wire/`、`src/display_list/` 源码零 `extern`、`.deps/delta` 零改动。
- **不得退化**：仓库既有 `113` 项测试（含 `M-01` 全部 `11` 项 `builder_test.mbt`）在 `native` / `js` / `wasm-gc` 三后端全部保持 100% 通过且零警告。

## 工作者提案

- **本步做了什么（`M-02 / Step 1`）**：
  - 按 `D-01`、`D-04`、`D-05` 及评审账本 `L-05` 清单，在 `src/display_list/` 新增并交付 8 字节自然对齐小端二进制编解码协议与下游消费核验：
    - 更新 `src/display_list/moon.pkg`，主包仅补充 `"moonbitlang/core/buffer"`；
    - 新增 `src/display_list/wire_types.mbt`：导出协议常量 `WIRE_MAGIC = 0x5344434CU`（ASCII `"LCDS"` LE）、`WIRE_VERSION = 1`、`WIRE_HEADER_BYTES = 24`、`WIRE_RECT_BYTES = 32`、`WIRE_ALIGNMENT = 8`、`WIRE_FLAG_PIXEL_SNAPPED = 1`，以及 17 变体 `#derive(Eq, Debug)` `WireError`、`WireHeader` 与 `WireRecordSpan`；
    - 新增 `src/display_list/wire_encode.mbt`：实现复用内部 `@buffer.Buffer`（`@buffer.Buffer(capacity=...)` + `reset()`）的 `WireEncoder` 与便捷入口 `encode_frame(DisplayFrame) -> Bytes`，单次预计算字节长并线性写入 24 字节 LE 帧头 + 32 字节/条脏矩形 + 全记录 8 字节自然对齐（全部 `f64` 偏移 `% 8 == 0`、填充位显式写 `0`）的 17 项 `RenderOp` 指令流，写毕校验总长度与对齐不变量；
    - 新增 `src/display_list/wire_decode.mbt`：实现防御性 `decode_frame(Bytes) -> Result[DisplayFrame, WireError]` 与布局审计辅助 `inspect_wire_layout(Bytes) -> Result[(WireHeader, Array[WireRecordSpan]), WireError]`，全程使用 `Int64` 边界与计数预检防整数溢出与 OOM，校验全部非有限浮点、`L-05` 数值域不变量、枚举/布尔标签、零填充、`record_bytes` 精确匹配、尾随字节及复用 `validate_stack_balance` 执行 LIFO 状态栈平衡检查；
    - 新增黑盒测试 `src/display_list/wire_test.mbt`（9 项测试，覆盖空静态帧 24B LE 帧头与标志位、全 17 项 `RenderOp` 与全枚举/渐变/描边/阴影/贝塞尔路径/文本/图像无损往返及逐条 8 字节对齐断言、`1e7 px` 与极值 `f64` 及 `SceneGraph` 构建结果往返、`WireEncoder` 大→小→空跨帧复用无污染且不篡改旧快照、全类畸形/截断/未对齐/非零填充/非法标签/负计数与超大计数/非有限浮点/`L-05` 越界/状态栈失衡负例，以及对多指令帧每个字节前缀 `0..len-1` 截断扫描零 panic）；
    - 新增 `src/display_list/downstream_test.mbt`（2 项端到端测试，覆盖 `Q-07` Desktop 120Hz VSync 4K 双角微脏区 + `@delta.RxList` + `ShapedTextId`/`first_baseline` + 复用编码器往返与墓碑清理，以及 Web/Mobile 嵌入式 `1e7 px` 自由画布 + 圆角裁剪 + 贝塞尔路径 + 大阴影位移零序列化读取 + `2.0x` 像素对齐，均验证 `scene.diagnostics().is_clean() && rt.diagnostics().is_clean()`）；
    - 运行 `bash scripts/update-mbti.sh` 自动更新 `src/display_list/pkg.generated.mbti` 并确保零漂移。
  - 提交代码检查点 `47910b2457a4caa161c2c06cc01c1844d906d239` 并执行完整门禁与隔离核查，已将 `M-02` 标为 `待审`。
- **实际投入**：活动墙钟 `~7 min`（与预计 `~6–8 min` 吻合），用量：无。
- **对照预期的完成情况**：
  1. `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部通过（`124/124 passed, 0 failed`，含全部既有 `113` 项与新增 `11` 项测试）、零警告、`.mbti` 零漂移（证据：`docs/locus-display-list-and-wire/evidence/cycle-2/ci.txt`）。
  2. `git diff c74ef3f..HEAD --name-only` 严格限定于 `src/display_list/` 与 `docs/locus-display-list-and-wire/`，源码 `0` 处 `extern` 关键字，`.deps/delta` 工作树干净（证据：`docs/locus-display-list-and-wire/evidence/cycle-2/boundary-audit.txt`）。
  3. 交验收前已补充全字节前缀截断扫描（含与不含修补 `byte_length`）、负 `record_bytes = -8` 与 `Paint::Solid` 非零保留字负例自查，全部通过。
- **进度量的本步值及来源**：待验收者独立复验确认；若 `M-02` 复验通过，`requirements_verified(up)` 预计由 `4` 推进至 `7`（新增覆盖 `REQ-05`、`REQ-06`、`REQ-07`，并完成 `REQ-08` 的下游消费与 `.mbti` 部分；退休风险 `R-04`）。
- **下一步提案及理由**：若 Cycle 2 独立验收通过，建议进入 `M-03 / Step 1`（合并最新 `origin/main`、通过 `bash scripts/ci.sh` 后推送并创建 PR、等待 GitHub Actions 双平台 CI 全绿后 `gh pr merge --merge` 合入 `main`，最终由验收者在 `origin/main` 干净克隆上复验完成全部目标并退休 `R-05`）。
- **复评或换量提案**：无（`D-01`–`D-05` 均顺利落地且进度量准确反映剩余工作）。
- **向主 agent 提过的问题及得到的回答**：无。
