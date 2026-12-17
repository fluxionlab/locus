```text
status: 已完成
design-round: 0/3
cycle: 3/3
current-milestone: M-03
milestones: 3/3
risks: 6/6
progress: requirements_verified(up): 0, 5, 7, 8
reentries: 0
next-step: 无（已完成）
```

# 设计文档：零拷贝 Wire View 编解码校验、Int64 长度防护与 CI 门禁加固（`locus-wire-view-and-ci-hardening`）

## 1. 背景与基线

- **Git 基线**：分支 `locus-wire-view-and-ci-hardening`（隔离 worktree `/Users/draco/Work/fluxionlab/locus/locus-wire-view-and-ci-hardening`），基线提交 `86bb2d8474acc2eb1a07abc5231d6258119be721`（与 `origin/main` 一致）；初始化任务文档外工作树干净。
- **工具链与上游基线**（证据：`evidence/d0/baseline-env.txt`）：
  - `moon 0.1.20261207 (454d7df 2026-12-07)`、`moonc v1.0.0-rc2+ca74ebe6d (2026-12-04)`、`moonrun 0.1.20261207`。
  - `.deps/delta -> /Users/draco/Work/fluxionlab/delta`（只读上游），HEAD `7a803b7c2da4c4f4e5f927fd14d47aaf78712b8e`。
  - `gh auth status` 已认证（`github.com` 账号 `sskyy`，具备 `repo` 权限）。
- **既有测试基线**（证据：`evidence/d0/contract-slice-ci.txt`）：
  - `bash scripts/ci.sh` 在 `native`、`js`、`wasm-gc` 三后端全部通过（`182/182 passed, 0 failed`，零警告，`.mbti` 零漂移，`.deps/delta` 零改动；热态总耗时 `901 ms`，冷态 `~3.6 s`）。
  - `src/display_list` 单包聚焦单测 `22/22 passed`（三后端一致，5 次 native 实测耗时 `73/72/75/70/70 ms`，中位 `72 ms`）。
- **现状问题实测核实**（证据：`evidence/d0/seam-probes.txt`）：
  1. `src/display_list/wire_encode.mbt` 仍使用 `@buffer.Buffer` + `to_bytes()` 拷贝，缺少 `WireEncoder::encode_view`；`paint_wire_bytes` / `path_wire_bytes` / `op_record_bytes` 与 `expected_total` 均以 `Int32` 累加存在 32 位溢出隐患。
  2. `src/display_list/wire_decode.mbt` 的 `WireReader` 仅接受 `Bytes`，缺少 `decode_frame_view(BytesView)` 与零对象分配的 `validate_frame_view(BytesView) -> Result[Int, WireError]`。
  3. 权威魔数核实：`src/display_list/wire_types.mbt` 与下游只读参考 `fluxionlab/basis/src/ui_wire/types.mbt` 的魔数常量均为 `WIRE_MAGIC = 0x5344434CU`（ASCII `"LCDS"`），版本 `WIRE_VERSION = 1`；所有新增 API 以 `WIRE_MAGIC` 为唯一权威常量。
  4. `.github/workflows/ci.yml` 缺少 `delta` 固定 SHA、`FLUXIONLAB_READ_TOKEN || github.token` 与 `MOONBIT_INSTALL_VERSION`；`scripts/ci.sh` 缺少 `src/README.mbt.md` 一致性断言；`scripts/ensure-deps.sh` 对预置的 `.deps/delta -> .../_build/stale_delta` 软链实测未重链（已复现确认缺陷）。

## 2. 目标与完成定义

| Task 项 | 对应核心目标 | 确立方式 | 承重 |
|---|---|---|---|
| **核心目标 1** | 零拷贝 Wire View 编解码、零分配校验器与 `Int64` 长度防护 | A 类契约 `C-01`（三后端确定性单测 + 17 类指令正反例与畸形变异 100% 穷举 + `.mbti` 向后兼容核对） | 核心目标 1 |
| **核心目标 2** | CI 锁定、`src/README.mbt.md` 门禁与 `ensure-deps.sh` 陈旧软链自愈 | A 类契约 `C-02`（静态字段校验 + 正负向脚本探针 + 远端双平台 CI 实跑） | 核心目标 2 |
| **核心目标 3** | 三后端零警告全绿与 `PR + CI` 合入 `main` | A 类契约 `C-03`（`bash scripts/ci.sh` + `gh pr checks --watch` + `origin/main` 干净克隆终验） | 核心目标 3 |
| `REQ-01` | 100% 保持既有公开类型、常量与 `Bytes` 签名行为不变 | `git diff` 核对 `src/display_list/pkg.generated.mbti` 与 `src/pkg.generated.mbti` 仅纯增量新增、无删除或签名变更 + 全部既有 182 项单测零修改通过 | 承重：核心目标 1 |
| `REQ-02` | `WireEncoder::encode_view` 与 `render_frame_wire_view` | `src/display_list/wire_test.mbt` 与 `src/locus_test.mbt` 验证零拷贝 `ArrayView[Byte]`、多帧大/小/空切换复用零残影、`encode` 快照独立性、与 `encode_frame` 逐字节一致 | 承重：核心目标 1 |
| `REQ-03` | `WireEncoder` `Int64` 受检长度累加 | 白盒测试 `src/display_list/wire_encode_wbtest.mbt` 验证 `damage_count` 乘法溢出、单记录超限及多记录累加超 `0x7FFF_FFF8L` 被 `Int64` 受检逻辑精确拦截且正常路径无回绕 | 承重：核心目标 1 |
| `REQ-04` | `decode_frame_view(BytesView)` 与单一权威解码 | 单测覆盖父报文非零起始偏移（如前导魔数/填充字节 + 中间子切片 + 尾部噪声）零拷贝解码与错误偏移相对性，并与 `decode_frame` 100% 一致 | 承重：核心目标 1 |
| `REQ-05` | 零对象分配 `validate_frame_view(BytesView) -> Result[Int, WireError]` | 单测覆盖全部 `1..=17` 类 opcode 合法帧返回 `Ok(op_count)`，以及头/对齐/长度/魔数/版本/标志/非零填充/全部枚举/全部值域/非有限浮点/变长边界/尾部字节/LIFO 跨类型与深度 >64 栈平衡畸形变异 100% 拦截且与 `decode_frame_view` 接受/拒绝判定完全一致；源码审查确认 `Ok` 热路径零堆对象构造 | 承重：核心目标 1 |
| `REQ-06` | `.github/workflows/ci.yml` 版本与 token 锁定 | 静态断言锁定 SHA `7a803b7c2da4c4f4e5f927fd14d47aaf78712b8e`、`FLUXIONLAB_READ_TOKEN \|\| github.token`、`MOONBIT_INSTALL_VERSION: '1.0.0-rc2+ca74ebe6d'` 及版本核验命令，并经 M-03 远端双平台 GitHub Actions 实跑通过 | 承重：核心目标 2 |
| `REQ-07` | `scripts/ci.sh` README 同步门禁与 `scripts/ensure-deps.sh` 自愈 | 正负向脚本探针验证：① 删除/篡改 `src/README.mbt.md` 时 `scripts/ci.sh` 非零退出；② `.deps/delta -> .../_build/...` 陈旧软链被 `scripts/ensure-deps.sh` 自动重链到真实同级检出；③ CI 非软链真实 `.deps/delta` 目录与 `DELTA_DIR` 覆盖不被破坏 | 承重：核心目标 2 |
| `REQ-08` | `README.mbt.md` 更新、`.mbti` 零漂移与 `PR + CI` 合入 `main` | `bash scripts/update-mbti.sh` + `bash scripts/ci.sh` + `gh pr merge` + `origin/main` 干净克隆冷运行全绿 | 承重：核心目标 3 |

**完成定义**：全部 3 份核心目标契约（`C-01`–`C-03`）通过，全部 6 项风险（`R-01`–`R-06`）退休，全部 3 个里程碑（`M-01`–`M-03`）均为 `已完成`，无未闭合阻塞缺陷。

## 3. 决定登记

- **D-01：`WireEncoder` 底层切换为 `FixedArray[Byte]` 实现零拷贝 `encode_view` 并移除 `@buffer` 依赖**
  - **结论**：将 `WireEncoder` 内部字段改为 `priv mut buf : FixedArray[Byte]` 与 `priv mut len : Int32`（倍增扩容，参考 `fluxionlab/layout/src/wire/encode.mbt`），移除 `src/display_list/moon.pkg` 中未使用的 `"moonbitlang/core/buffer"` 导入；新增 `pub fn WireEncoder::encode_view(self : WireEncoder, frame : DisplayFrame) -> ArrayView[Byte]` 返回 `self.buf[0:self.len]`；既有 `WireEncoder::encode` 复用 `self.encode_view(frame)` 并通过 `Bytes::from_array(view)` 返回独立不可变 `Bytes` 快照；`src/facade.mbt` 重导出新符号并新增 `pub fn render_frame_wire_view(scene : SceneGraph, viewport? : Rect, config? : DisplayListConfig, encoder? : WireEncoder) -> ArrayView[Byte]`。
  - **理由**：`@buffer.Buffer` 不提供零拷贝 `ArrayView[Byte]` 视图，且与 `@layout` 保持一致的 `FixedArray[Byte]` + `unsafe_write_uint32_le` / `unsafe_write_uint64_le` 方案可在三后端实现零稳态拷贝；移除无用 `@buffer` 导入可满足 `--deny-warn`。
  - **证据位置**：`evidence/d0/seam-probes.txt`（已核实同版本 `moonc v1.0.0-rc2+ca74ebe6d` 下 `layout/src/wire/encode.mbt` 与 stdlib 支持 `FixedArray::unsafe_write_uint32_le` / `unsafe_write_uint64_le` / `blit_to` / `Bytes::from_array(view)`）。
  - **被否的替代方案**：在 `@buffer.Buffer` 外再套一层 `Array[Byte]` 拷贝——仍存在每帧一次全量拷贝，违背零拷贝目标。
  - **错了的返工后果**：若某后端 `FixedArray::unsafe_write_uint64_le` 存在对齐或语义差异，需在 M-01 改为纯字节移位写入 `FixedArray[Byte]`（影响仅限于 `wire_encode.mbt` 内部辅助，不改变公开签名）。

- **D-02：`WireEncoder` 全链路 `Int64` 受检长度累加**
  - **结论**：将 `paint_wire_bytes`、`stroke_wire_bytes`、`path_wire_bytes`、`op_record_bytes` 与帧总长计算升级为 `Int64`（上限 `MAX_ALIGNED_WIRE_BYTES_I64 : Int64 = 0x7FFF_FFF8L`，即最大 8 字节对齐正 `Int32`）；抽离包内纯函数 `checked_add_wire_bytes_i64` / `checked_frame_byte_length_i64` 用于编码前校验与白盒溢出边界测试，超限时 `abort(...)` 阻断而非静默 32 位整数回绕。
  - **理由**：现有 `Int32` 累加在超大渐变停止点、路径命令或绘制指令列表下可能静默回绕为负值或截断长度，导致写入越界或生成错误头长；将受检算术抽为纯函数可在无需分配 2GB 内存的情况下确定性测试全部溢出边界。
  - **证据位置**：`src/display_list/wire_encode.mbt#L74-L164`、`src/display_list/wire_encode.mbt#L483-L486`。
  - **被否的替代方案**：仅把 `expected_total` 改为 `Int64` 而保留子函数 `Int32`——单条超大路径或渐变仍可能在 `path_wire_bytes` / `paint_wire_bytes` 内部提前回绕。
  - **错了的返工后果**：局部限于 `wire_encode.mbt` 与其白盒测试，无跨里程碑接口返工。

- **D-03：`WireReader` 统一升级为 `BytesView` 单一权威内核**
  - **结论**：将 `src/display_list/wire_decode.mbt` 中 `WireReader`、`read_u32_le_at`、`read_u64_le_at`、`parse_header` 统一改为读取 `BytesView`；新增 `pub fn decode_frame_view(bytes : BytesView) -> Result[DisplayFrame, WireError]`；既有 `pub fn decode_frame(bytes : Bytes)` 直接委托 `decode_frame_view(bytes[:])`；`inspect_wire_layout(bytes : Bytes)` 同步复用 `parse_header(bytes[:])` 与同一 `BytesView` 读取辅助。
  - **理由**：MoonBit `BytesView` 自带相对下标 `0..view.length()`，天然支持父 `Bytes` 的非零偏移切片且零拷贝；单一权威实现杜绝 `decode_frame` 与 `decode_frame_view` 漂移。
  - **证据位置**：`src/display_list/wire_decode.mbt`、`evidence/d0/seam-probes.txt`。
  - **被否的替代方案**：复制一份面向 `BytesView` 的 `WireViewReader`——制造多副本漂移风险。
  - **错了的返工后果**：无；公开签名 `decode_frame(Bytes)` 与 `decode_frame_view(BytesView)` 均稳定。

- **D-04：零对象分配权威校验器 `validate_frame_view` 与寄存器打包 LIFO 栈**
  - **结论**：新增 `pub fn validate_frame_view(bytes : BytesView) -> Result[Int32, WireError]`（MoonBit 1.0 中 `Int` 即 `Int32`，与任务要求的 `Result[Int, WireError]` 等价），成功返回 `Ok(header.command_count)`，魔数严格校验权威常量 `WIRE_MAGIC`（`0x5344434CU` / `"LCDS"`）。
    - **零对象分配**：复用 `WireReader` 与抽离出的零分配基础校验函数（校验 rect/corner/rounded_rect/transform/color/paint/stroke/box_shadow/vector_path/enums/padding/finite-float/record-bounds），热路径不构造任何 `DisplayFrame`、`Array` 或图元结构体。
    - **严格 LIFO 嵌套栈（热路径零堆分配）**：用两个值类型 `UInt64`（`lo`、`hi`，每层 2 bit：`1=Transform`、`2=Clip`、`3=OpacityLayer`）加 `depth : Int32` 保存 `0..64` 层嵌套栈（覆盖全部常见场景且 `Ok` 路径严格零堆分配）；深度 `>= 64` 时才按需溢出至 `overflow : Array[StackKind]?` 以支持无上界合法深度；仅在帧末非空返回 `Err(WireError::UnbalancedStack(StackBalanceError::Unclosed(...)))` 冷路径构造 `remaining : Array[StackKind]`。
    - **与 `decode_frame_view` 语义一致**：接受/拒绝二元判定 100% 一致；校验覆盖 `1..=17` 全指令及 `basis/src/ui_wire/codec.mbt` 中 `validate_locus_wire_v1` 的全部畸形拦截类别（且保持 `locus` 既有的更强约束，如 damage rect 非空、miter_limit `>= 1.0`、空矩形圆角为零）。
  - **理由**：既满足 Q-01 要求的「零对象分配」与完整 `1..=17` 校验，又保持严格 LIFO 交叉嵌套失配拦截（避免 3 个独立深度计数器放过 `PushTransform -> PushClip -> PopTransform`）。
  - **证据位置**：`src/display_list/wire_decode.mbt`、`src/display_list/types.mbt#L467-L509`、只读参考 `basis/src/ui_wire/codec.mbt#L482-L778`。
  - **被否的替代方案**：① 用 3 个独立深度计数——会放过交叉嵌套 `PushTransform -> PushClip -> PopTransform`，破坏 LIFO 不变量；② 内部直接调用 `decode_frame_view`——会分配整个 `DisplayFrame` 与所有数组对象，违背零对象分配要求；③ 每次校验都新建 `Array[StackKind]`——在热路径产生堆分配。
  - **错了的返工后果**：局部限于 `wire_decode.mbt` 内部栈实现，不影响函数签名 `validate_frame_view(BytesView) -> Result[Int32, WireError]`。

- **D-05：`.github/workflows/ci.yml` 对齐 `headless` 锁定模板**
  - **结论**：更新 `.github/workflows/ci.yml`，增加 `workflow_dispatch.inputs.upstream_main`（默认 `false`），`fluxionlab/delta` checkout 的 `ref` 为 `${{ inputs.upstream_main && 'main' || '7a803b7c2da4c4f4e5f927fd14d47aaf78712b8e' }}`，`token` 为 `${{ secrets.FLUXIONLAB_READ_TOKEN || github.token }}`；MoonBit 安装步骤固定 `MOONBIT_INSTALL_VERSION: '1.0.0-rc2+ca74ebe6d'` 并执行 `"$HOME/.moon/bin/moon" version --all | grep -F "moonc v$MOONBIT_INSTALL_VERSION "` 校验。
  - **理由**：完全对齐只读参考 `/Users/draco/Work/fluxionlab/headless/main/.github/workflows/ci.yml` 与 `Q-01` 要求。
  - **证据位置**：`/Users/draco/Work/fluxionlab/headless/main/.github/workflows/ci.yml`、`evidence/d0/baseline-env.txt`（实测本地 `moonc v1.0.0-rc2+ca74ebe6d` 与 `delta` SHA `7a803b7c2da4c4f4e5f927fd14d47aaf78712b8e` 完全一致）。
  - **被否的替代方案**：硬编码无 `workflow_dispatch` 开关或省略安装后版本断言——可能静默安装错误版本 MoonBit。
  - **错了的返工后果**：在 M-03 PR CI 实跑时即时暴露，无需重做 M-01 代码。

- **D-06：`scripts/ci.sh` README 同步断言与 `scripts/ensure-deps.sh` 陈旧 `*/_build/*` 软链自愈**
  - **结论**：
    - 在 `scripts/ci.sh` 执行 `moon check` 前显式断言：`[[ -f src/README.mbt.md ]] && ([[ src/README.mbt.md -ef README.mbt.md ]] || cmp -s src/README.mbt.md README.mbt.md)`，否则向 stderr 输出明确错误信息并 `exit 1`。
    - 在 `scripts/ensure-deps.sh` 中，当 `$TARGET_ROOT/.deps/delta` 为符号链接（`-L`）时，检查 `readlink "$TARGET_ROOT/.deps/delta"` 及其物理路径 `cd "$TARGET_ROOT/.deps/delta" 2>/dev/null && pwd -P`：若任一匹配 `*/_build/*` 或 `*/_build`，视为陈旧构建目录链接而不提前返回，继续解析同级检出目录并执行 `ln -sfn "$DELTA_SRC" "$TARGET_ROOT/.deps/delta"`；候选解析时同时跳过物理路径位于 `*/_build/*` 内的候选；保留 `DELTA_DIR` 显式覆盖与 CI 真实非软链目录（`! -L`）的快速返回语义。
  - **理由**：既根治 `*/_build/*` 临时构建目录污染 `.deps/delta` 的历史隐患，又兼容 GitHub Actions 直接 checkout 真实目录到 `.deps/delta` 的场景；同时杜绝 `src/README.mbt.md` 缺失或漂移导致 doctest 静默跳过。
  - **证据位置**：`evidence/d0/seam-probes.txt`（复现了旧版 `ensure-deps.sh` 对 `*/_build/*` 软链未重链的缺陷）。
  - **被否的替代方案**：在 `ensure-deps.sh` 中无条件覆盖 `.deps/delta`——会破坏 GitHub Actions 中 `actions/checkout` 检出的真实 `.deps/delta` 目录。
  - **错了的返工后果**：在 M-02 负向探针与 M-03 远端 CI 即可发现，不影响 M-01。

- **D-07：`README.mbt.md` Doctest 与 `.mbti` 维护纪律**
  - **结论**：在 `README.mbt.md` 第 3 节 doctest 中增量覆盖 `WireEncoder::encode_view`、`render_frame_wire_view`、`validate_frame_view` 及非零偏移子切片 `decode_frame_view`（保留原有断言不删减），所有源码改动后仅运行 `bash scripts/update-mbti.sh` 更新 `.mbti`。
  - **理由**：确保 `README.mbt.md`（及软链 `src/README.mbt.md`）作为可执行文档在三后端持续回归，并严格遵守 `.deps/delta` 只读纪律。
  - **证据位置**：`AGENTS.md`、`README.mbt.md#L138-L206`。
  - **被否的替代方案**：仅更新注释不加入 `mbt check` doctest——无法阻止文档示例漂移。
  - **错了的返工后果**：低（仅影响文档测试段）。

## 4. 风险清单

| 编号 | 不确定的量 | 依赖它的决定 | 状态 | 消除方式与分支 |
|---|---|---|---|---|
| `R-01` | 权威魔数在 `locus` 与 `basis` 中为 `"LCDS"`（`0x5344434CU`）而非 `Q-01` 口语叙述的 `"LCUS"` | `D-04` | **已退休（立项期）** | `d0` 已通过源码核实 `src/display_list/wire_types.mbt`、`src/pkg.generated.mbti` 与 `basis/src/ui_wire/types.mbt` 均为 `0x5344434CU`（`"LCDS"`），并与 `REQ-01` 向后兼容铁律一致；采用 `WIRE_MAGIC` 为唯一权威常量（证据：`evidence/d0/seam-probes.txt`）。 |
| `R-02` | `FixedArray[Byte]::unsafe_write_uint32_le` / `unsafe_write_uint64_le` 在 `native` / `js` / `wasm-gc` 三后端上的字节序、零警告与 `ArrayView[Byte]` 跨帧复用行为 | `D-01` | **已退休（Cycle 1）** | `M-01` 已在干净克隆上通过 `bash scripts/ci.sh` 与 `--release --deny-warn` 三后端 `188/188` 全绿及零拷贝跨帧复用/隔离验证（证据：`evidence/cycle-1/acceptance-clean-clone.txt`）。 |
| `R-03` | `validate_frame_view` 与 `decode_frame_view` 在 17 类指令与全量畸形变异（含深度 >64 嵌套栈溢出路径、跨类型栈失配、非零偏移子切片）上的 100% 语义等价性与热路径零分配 | `D-03`, `D-04` | **已退休（Cycle 1）** | `M-01` 已通过 17 类指令正反例、深度 `1/32/63/64/65/80` 混排与回卷波次及独立对抗探针（`Int32::MIN`/非活跃槽/复合畸形），双 `UInt64` 寄存器栈热路径零堆分配经源码审阅与三后端单测确认（证据：`evidence/cycle-1/acceptance-clean-clone.txt`）。 |
| `R-04` | `Int64` 长度受检算术在不分配超大内存条件下对各类溢出路径的可测试性与正确性 | `D-02` | **已退休（Cycle 1）** | `M-01` 已通过 `wire_encode_wbtest.mbt` 三后端确定性验证 `0x7FFF_FFF8L` 上限、`damage_count` 32 位乘法回绕陷阱、梯度停止点与多记录累加溢出拦截（证据：`evidence/cycle-1/acceptance-clean-clone.txt`）。 |
| `R-05` | `scripts/ensure-deps.sh` 陈旧 `*/_build/*` 自愈与 `scripts/ci.sh` README 同步断言在临时隔离目录、CI 真实目录和软链场景下的边界兼容性 | `D-06` | **已退休（Cycle 2）** | `M-02` 已在干净克隆与隔离临时目录通过全套 19 项正负向对抗探针（`scripts/ci.sh` 缺失/目录/悬空/漂移/不可读/副本端到端与 `scripts/ensure-deps.sh` 绝对/相对/悬空/链式 `_build` 软链自愈、`_build` 候选跳过、非 `_build` 软链与 CI 非软链真实目录保护、`DELTA_DIR` 覆盖及含空格路径），全部通过（证据：`evidence/cycle-2/acceptance-clean-clone.txt`）。 |
| `R-06` | 远端 GitHub Actions（`ubuntu-latest` + `macos-latest`）使用固定 `delta` SHA、`FLUXIONLAB_READ_TOKEN \|\| github.token` 与 `MOONBIT_INSTALL_VERSION: '1.0.0-rc2+ca74ebe6d'` 实跑成功 | `D-05` | **已退休（Cycle 3）** | PR [#6](https://github.com/fluxionlab/locus/pull/6)（Run `50025461561`）与合入后 `main` push（Run `50028702909`，`2af908ee23f46a9a5c8d982a7c8afef2cdb8cb73`）的双平台 `ubuntu-latest` 与 `macos-latest` 均实跑全绿，日志确认检出 `delta` SHA `7a803b7c2da4c4f4e5f927fd14d47aaf78712b8e`、安装校验 `moonc v1.0.0-rc2+ca74ebe6d` 且三后端 `188/188` 全绿（证据：`evidence/cycle-3/acceptance-origin-main.txt`）。 |

## 5. 验收契约

### 契约 C-01（核心目标 1：`[Seam-P1-9]` 零拷贝 Wire View 编解码、零分配校验器与 `Int64` 长度防护）

- **类型**：A 类（确定性三后端单元测试 + `.mbti` 兼容性检查）
- **适用条件、应有结果与结束依据**：适用于 `src/display_list/`、`src/facade.mbt`、`README.mbt.md` 与对应 `.mbti`；要求 `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 零警告全绿，全部 `REQ-01`–`REQ-05` 确定性断言通过（17 类 opcode 100% 往返与全维度畸形变异穷举、非零偏移 `BytesView` 解码与校验等价、`encode_view` 跨帧复用零残影、`Int64` 溢出边界白盒全绿、既有 `.mbti` 零破坏性变更、源码零 `extern`），无未决阻塞缺陷即结束。
- **人口的权威来源**：仓库全部 `moon.pkg` 包集合（`find ./src -name "moon.pkg"`）及 `README.mbt.md`；`src/display_list/wire_types.mbt` 定义的全部 `1..=17` 类 opcode、`WireError` 全部 17 个变体与 `src/display_list/pkg.generated.mbti` 既有公开签名全集。
- **信任基**：MoonBit 1.0 官方工具链（`moonc v1.0.0-rc2+ca74ebe6d` / `moon` / `moonrun`）、Node.js 运行时与仓库既有门禁 `scripts/ci.sh`。
- **未知即失败**：任何测试失败、编译警告、`.mbti` 漂移、未覆盖 opcode 或异常 panic 均判失败。
- **残余容忍**：`0`（抄录自 Task 价值判断）。
- **资格化方式**：既有测试套件 + 新增正反例单测（每次修复或新增检验先确认畸形输入被拒绝、合法输入通过）。
- **立项期真实切片运行**（证据：`evidence/d0/contract-slice-ci.txt`）：
  - 命令：`bash scripts/ci.sh` 与 5 次 `moon test --target native ./src/display_list`
  - 计数：全仓 `182` 通过 / `0` 失败 / `0` 未知；`display_list` 子包 `22` 通过 / `0` 失败 / `0` 未知
  - 实际处理成员数：全仓 `7` 个包 + `README.mbt.md`（`182` 项测试），聚焦切片 `5` 次重复运行
  - 测得单位成本：`display_list` native 聚焦测试中位 `72 ms`（`73/72/75/70/70 ms`）；全仓三后端热态 `bash scripts/ci.sh` `901 ms`（冷态 `~3.6 s`）。

### 契约 C-02（核心目标 2：`[Seam-P1-4]` CI 锁定、README 同步门禁与 `ensure-deps.sh` 自愈）

- **类型**：A 类（确定性脚本正负向探针 + YAML 静态断言 + 远端 CI 实跑）
- **适用条件、应有结果与结束依据**：适用于 `.github/workflows/ci.yml`、`scripts/ci.sh`、`scripts/ensure-deps.sh`；要求 5 项脚本/静态断言全部通过（① `ci.yml` 锁定 `delta` SHA + `FLUXIONLAB_READ_TOKEN || github.token` + `MOONBIT_INSTALL_VERSION: '1.0.0-rc2+ca74ebe6d'` + 版本断言；② `ensure-deps.sh` 自动重链 `*/_build/*` 软链；③ `ensure-deps.sh` 保留真实非软链目录与 `DELTA_DIR`；④ `ci.sh` 正常通过；⑤ 临时目录中缺失/篡改 `src/README.mbt.md` 时 `ci.sh` 显式报错非零退出），且无未决阻塞缺陷即结束。
- **人口的权威来源**：`.github/workflows/ci.yml`、`scripts/ci.sh`、`scripts/ensure-deps.sh` 三份门禁文件。
- **信任基**：POSIX `bash`、macOS/Linux 核心工具与 GitHub Actions runner。
- **未知即失败**：探针未触发预期非零退出或软链仍指向 `*/_build/*` 即判失败。
- **残余容忍**：`0`（抄录自 Task 价值判断）。
- **资格化方式**：立项期已对当前基线执行负向探针，确认旧版 `ensure-deps.sh` 放过 `*/_build/*` 软链、旧版 `ci.yml` 与 `ci.sh` 均缺失对应门禁（证明探针可拒绝未修复基线）。
- **立项期真实切片运行**（证据：`evidence/d0/seam-probes.txt`）：
  - 计数：基线探测 `3/3` 预期缺陷命中（`ensure-deps.sh` 未自愈 `*/_build/*`、`ci.yml` 缺少锁定字段、`ci.sh` 缺少 `src/README.mbt.md` 断言），`0` 未知
  - 实际处理成员数：`3` 个脚本/配置文件（5 项检查点）
  - 测得单位成本：单次全套探针 `< 1 s`。

### 契约 C-03（核心目标 3：三后端全绿与 `PR + CI` 合入 `main`）

- **类型**：A 类（GitHub PR Checks + `origin/main` 干净克隆全量门禁）
- **适用条件、应有结果与结束依据**：适用于最终合入 `main` 里程碑；要求合并最新 `origin/main` 后 `bash scripts/ci.sh` 通过、PR 双平台（`ubuntu-latest` + `macos-latest`）GitHub Actions Checks 全绿并 `gh pr merge --merge` 合入 `main`，且验收者在 `origin/main` 的干净克隆上运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh` 退出码 `0`、`.deps/delta` 零改动、改动面零越界。
- **人口的权威来源**：`origin/main` 干净克隆仓库全集及 GitHub PR 检查列表（`ubuntu-latest`、`macos-latest`）。
- **信任基**：GitHub Actions、`gh` CLI、`git` 及 `scripts/ci.sh`。
- **未知即失败**：任一平台 CI 检查未注册、失败、超时或干净克隆有脏文件/越界文件即判失败。
- **残余容忍**：`0`（抄录自 Task 价值判断）。
- **资格化方式**：`gh pr view` / `gh pr checks` 状态核对 + 干净克隆冷运行 `bash scripts/ci.sh`。
- **立项期真实切片运行**（证据：`evidence/d0/baseline-env.txt`、`evidence/d0/contract-slice-ci.txt`）：
  - 计数：`gh auth status` 通过、`origin/main` 对齐 `86bb2d84`、基线 `bash scripts/ci.sh` `182/182` 通过
  - 测得单位成本：本地干净克隆全量 `ci.sh` `~3.6 s`；参考历史任务 `docs/locus-display-list-and-wire/retro.md`，远端 GitHub Actions 双平台等待耗时 `~3–6 min`。

## 6. 圈计划

进度量：`requirements_verified(up)`（已由独立验收者验证通过的编号要求数，范围 `0..8`，立项初值 `0`）。

### M-01：`[Seam-P1-9]` 零拷贝 Wire View 编解码、零分配校验器与 `Int64` 长度防护竖切（状态：`已完成`）

- **可观察结果**：
  1. `WireEncoder` 切换至 `FixedArray[Byte]` 实现零拷贝 `encode_view(Self, DisplayFrame) -> ArrayView[Byte]` 与根门面 `render_frame_wire_view`，全链路采用 `Int64` 受检长度累加，既有 `encode` / `encode_frame` / `render_frame_wire` 100% 兼容。
  2. `WireReader` 升级为单一权威 `BytesView` 内核，新增 `decode_frame_view(BytesView) -> Result[DisplayFrame, WireError]` 与零对象分配 `validate_frame_view(BytesView) -> Result[Int32, WireError]`（含寄存器打包 LIFO 嵌套栈），经根门面 `src/facade.mbt` 完整重导出。
  3. 同步更新 `README.mbt.md`（软链 `src/README.mbt.md`）与 `pkg.generated.mbti`；新增完整黑盒/白盒单测覆盖非零偏移 `BytesView` 子切片、17 类指令往返与全维度畸形变异、`encode_view` 跨帧复用、深度 >64 嵌套栈及 `Int64` 溢出边界。
- **覆盖的 Task 要求**：`REQ-01`、`REQ-02`、`REQ-03`、`REQ-04`、`REQ-05`、`REQ-08`（代码与文档部分）
- **前置里程碑**：无（第一个里程碑，竖切交付产品核心功能并退休最高技术风险）
- **验收命令**：
  - `bash scripts/ci.sh`
  - `git diff 86bb2d84 -- src/display_list/pkg.generated.mbti src/pkg.generated.mbti`（确认仅纯增量、无既有公开签名删除/破坏）
- **退休的风险**：`R-02`、`R-03`、`R-04`
- **进度量**：`requirements_verified(up)`（目标由 `0` 推进至 `5`）
- **估算圈数及依据**：`1` 圈（参考历史同规模任务 `docs/locus-facade-and-parity/retro.md` 实测 `~6 min/步`、`~4 min/圈`，全套代码与单测改动面高度内聚于 `src/display_list/` 与 `src/facade.mbt`，单步可完整闭环且避免重复建干净克隆验收固定成本）。
- **量反映不了的完成条件**：
  - `src/display_list/moon.pkg` 已移除未使用的 `"moonbitlang/core/buffer"` 导入且全仓源码 `0` 处 `extern`；
  - 独立检查确认 `validate_frame_view` 热路径（`Ok` 与非 `Unclosed` 路径，深度 `<= 64`）无堆对象分配；
  - 既有全部 182 项测试未经削弱全部通过。
- **初始步划分**：
  - `M-01 / Step 1`：完成 `wire_encode.mbt`（`FixedArray[Byte]` + `encode_view` + `Int64` 受检长度）、`wire_decode.mbt`（`BytesView` 内核 + `decode_frame_view` + 零分配 `validate_frame_view`）、`src/facade.mbt` 重导出与 `render_frame_wire_view`、`README.mbt.md` 更新、`bash scripts/update-mbti.sh` 及全量黑盒/白盒单测，通过 `bash scripts/ci.sh` 并提交检查点推送至 `origin locus-wire-view-and-ci-hardening`。

### M-02：`[Seam-P1-4]` CI 锁定、`src/README.mbt.md` 同步门禁与 `scripts/ensure-deps.sh` 自愈（状态：`已完成`）

- **可观察结果**：
  1. `.github/workflows/ci.yml` 锁定 `fluxionlab/delta` SHA `7a803b7c2da4c4f4e5f927fd14d47aaf78712b8e`（含 `workflow_dispatch.inputs.upstream_main`）、`token: ${{ secrets.FLUXIONLAB_READ_TOKEN || github.token }}`、`MOONBIT_INSTALL_VERSION: '1.0.0-rc2+ca74ebe6d'` 与版本核验。
  2. `scripts/ci.sh` 显式断言 `src/README.mbt.md` 存在且与根 `README.mbt.md` 一致。
  3. `scripts/ensure-deps.sh` 自动检测并重链指向 `*/_build/*` 的陈旧 `.deps/delta` 符号链接，且保留 CI 非软链真实目录与 `DELTA_DIR` 覆盖行为。
- **覆盖的 Task 要求**：`REQ-06`、`REQ-07`
- **前置里程碑**：`M-01`
- **验收命令**：
  - `bash scripts/ci.sh`
  - 契约 `C-02` 的 5 项正负向脚本/静态探针（隔离临时目录运行，零污染工作树）
- **退休的风险**：`R-05`
- **进度量**：`requirements_verified(up)`（目标由 `5` 推进至 `7`）
- **估算圈数及依据**：`1` 圈（仅涉及 3 个脚本/YAML 文件与正负向探针，预计工作者 `~3–4 min`、验收者 `~2–3 min`）。
- **量反映不了的完成条件**：
  - `.deps/delta` 零改动；临时探针目录执行后彻底清理，工作树零残留文件。
- **初始步划分**：
  - `M-02 / Step 1`：修改 `.github/workflows/ci.yml`、`scripts/ci.sh`、`scripts/ensure-deps.sh`，运行正负向探针并保存输出到 `evidence/cycle-<c+1>/`，通过 `bash scripts/ci.sh` 并提交检查点推送至 `origin locus-wire-view-and-ci-hardening`。

### M-03：合入 `main` 与 `origin/main` 干净克隆终验（状态：`已完成`）

- **可观察结果**：
  1. 分支合并最新 `origin/main`（`git fetch origin && git merge --no-edit origin/main`，不用 rebase），`bash scripts/ci.sh` 全绿。
  2. 推送分支并创建 PR（`gh pr create --base main --head locus-wire-view-and-ci-hardening --fill`），等待双平台 GitHub Actions Checks（`ubuntu-latest` + `macos-latest`）注册并全绿后以 `gh pr merge locus-wire-view-and-ci-hardening --merge`（不传 `--delete-branch`）合入 `main`。
  3. 独立验收者在 `origin/main` 的干净克隆上执行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh` 全部通过且改动面严格在任务边界内。
- **覆盖的 Task 要求**：`REQ-08`（合入与双平台远端 CI 终验部分）
- **前置里程碑**：`M-02`
- **验收命令**：
  - `gh pr view locus-wire-view-and-ci-hardening --json state,mergeCommit,statusCheckRollup`
  - `git fetch origin && git merge-base --is-ancestor <pr_head> origin/main`
  - 临时干净克隆 `origin/main` 上执行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ensure-deps.sh && bash scripts/ci.sh`
- **退休的风险**：`R-06`
- **进度量**：`requirements_verified(up)`（目标由 `7` 推进至 `8`）
- **估算圈数及依据**：`1` 圈（参考历史任务 `docs/locus-display-list-and-wire/retro.md` M-03 实测：本地操作 `~2–3 min` + 远端双平台 GitHub Actions 排队执行 `~3–6 min`，验收者 `~2.5–3.5 min`）。
- **量反映不了的完成条件**：
  - `git diff 86bb2d84..origin/main --name-only` 全部文件位于任务允许边界内（零越界、零修改 `docs/locus-v2/locus-v2.md`、零修改 `.deps/delta`）；
  - 本地 worktree 仍保留在 `locus-wire-view-and-ci-hardening` 分支，便于主 agent 终态收口。
- **初始步划分**：
  - `M-03 / Step 1`：合并 `origin/main`、运行 `bash scripts/ci.sh`、推送分支、创建 PR、轮询并 `--watch` 全部 GitHub Actions Checks 全绿、执行 `gh pr merge --merge`（不传 `--delete-branch`），保存证据并交验收者在 `origin/main` 干净克隆上终验。

## 7. 估算与硬预算

- **预计总圈数 `C`**：`3` 圈（`M-01` 1 圈 + `M-02` 1 圈 + `M-03` 1 圈）。
- **单位成本依据（来自本项目历史实测，非假设）**：
  - 来源 1：`docs/locus-facade-and-parity/retro.md` 实测工作者 `~6.0 min / 步`、验收者 `~4.0 min / 圈`、运行期复评比 `0/2 = 0.0`。
  - 来源 2：`docs/locus-display-list-and-wire/retro.md` M-03（含 GitHub Actions 双平台排队与合并）实测工作者 `~9 min`（其中远端 runner 排队 `~5 min`）、验收者 `~2.5 min`。
  - 来源 3：本任务 `d0` 实测本地 `bash scripts/ci.sh` 热态 `901 ms` / 冷态 `~3.6 s`，`display_list` 单包聚焦单测中位 `72 ms`。
  - 预计总墙钟投入：工作者 3 步合计 `~16–22 min`（含远端 CI 等待），验收者 3 圈合计 `~9–11 min`，独立评审 1 次 `~2–3 min`；下一次核对点：`Cycle 1` 独立验收结束。
- **用户明确的硬预算（独立于估算，不得上调）**：
  - **付费验证上限**：`0 美元`（来源：Task 价值判断与队列「各项共同约定」；当前已用量：`0 美元`）。
  - **时间/圈数硬限额**：用户未设定硬限额（`C = 3` 仅作进度参照）。
