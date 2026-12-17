# 设计评审账本

跨轮追加，不覆盖。类别：blocking（阻塞）、note（注意事项）、out-of-scope（范围外）。状态：open、closed、rebutted、note。

| id | 轮次 | 类别 | 攻击对象 | 后果或内容 | 状态 | 处置说明 |
|---|---|---|---|---|---|---|
| L-01 | d0 | note | D-04 | 复合畸形帧（同时含早段栈下溢/错配与后段载荷或尾字节错误）中，现有 decode_frame 先遍历全指令并校验 TrailingBytes 后才调用 validate_stack_balance；若 validate_frame_view 在遍历中途即早退返回 UnbalancedStack，二者在二元接受/拒绝与单故障错误码上 100% 一致，仅多故障叠加时具体 Err 变体次序可能不同（或在校验器中延后报告首个栈错误以实现多故障错误码亦一致）。实现与单测应明确断言口径。 | note | |
| L-02 | d0 | note | D-01 | WireEncoder::new(capacity=0 或负值) 初始化后首次 encode_view 时 ensure_capacity 需避免 0*2 死循环并至少扩容至 max(256, required)；倍增计算在 Int64 上限 MAX_ALIGNED_WIRE_BYTES_I64 截断，且 encode_view 扩容时无需 preserve_len blit 旧字节。 | note | |
| L-03 | d0 | note | D-06 | scripts/ensure-deps.sh 匹配陈旧构建目录软链时建议同时覆盖相对路径模式 _build/*\|_build（防止指向 _build 的失效相对软链无法 pwd -P），scripts/ci.sh 校验前同时确认 README.mbt.md 与 src/README.mbt.md 均存在为可读普通文件。 | note | |


## 评审结论（d0 — 首次立项的评审）

- **结论**：**`通过`**（`0` 项阻塞问题、`3` 项非阻塞注意事项 `L-01`–`L-03`、`0` 项范围外问题）。
- **四项评审条件核验结果**：
  1. **无未反驳的阻塞问题**：独立核验全部 7 条决定（`D-01`–`D-07`）及对应源码（`src/display_list/{wire_types,wire_encode,wire_decode,types,moon.pkg,pkg.generated.mbti}`、`src/{facade.mbt,pkg.generated.mbti}`、`README.mbt.md`、`src/README.mbt.md`、`scripts/{ci.sh,ensure-deps.sh}`、`.github/workflows/ci.yml`）、只读参考（`layout/main/src/wire/encode.mbt`、`basis/main/src/ui_wire/{types,codec}.mbt`、`headless/main/.github/workflows/ci.yml`）与跨仓契约 `docs/l2-architecture-and-seam-contract.md`：
     - 权威魔数确认 `WIRE_MAGIC = 0x5344434CU`（`"LCDS"`）与 `basis/src/ui_wire/types.mbt` 一致，符合 `REQ-01` 100% 向后兼容；
     - `FixedArray[Byte]::unsafe_write_uint32_le` / `unsafe_write_uint64_le`、`Bytes::from_array(ArrayView[Byte])`、`BytesView` 切片 API 及 `@buffer` 仅在 `wire_encode.mbt` 内使用均已在本地 `moonc v1.0.0-rc2+ca74ebe6d` 标准库与源码核实；
     - `D-02` `Int64` 受检算术、`D-03` `BytesView` 单一权威读核、`D-04` 2×`UInt64` 寄存器打包 64 层 LIFO 栈与溢流回退、`D-05` CI 锁定模板（含本地 `moon version --all` 字符串格式实测匹配）及 `D-06` 门禁/自愈方案均无返工风险或规则冲突。
  2. **核心目标契约与编号要求完备**：3 条核心目标各有对应 A 类契约（`C-01`–`C-03`），字段齐全且残余容忍均为 `0`（与 Task 价值判断一致）；全部 8 项承重编号要求（`REQ-01`–`REQ-08`）均写明可执行的确立方式。
  3. **真实切片运行与估算分离**：独立复跑 `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 `182/182 passed, 0 failed`（零警告、`.mbti` 零漂移、`.deps/delta` 指向 `7a803b7c` 且只读未改）；复核 `evidence/d0/{baseline-env,contract-slice-ci,seam-probes}.txt` 与历史实测来源 `docs/locus-facade-and-parity/retro.md`、`docs/locus-display-list-and-wire/retro.md` 均准确；估算 `C = 3` 与硬预算（付费验证上限 `0 美元`）清晰分离。
  4. **风险清单与首个里程碑竖切**：`R-01`–`R-06` 均有明确消除方式与分支；按返工检验属于立项期义务的 `R-01` 已在 `d0` 退休；`M-01` 完整竖切 `[Seam-P1-9]` 核心能力并退休最高技术风险（`R-02`–`R-04`）。
- **状态头与下一步**：通过 runner 将 `status` 置为 `实现中`、`next-step` 置为 `M-01 / Step 1`，并在验收记录 `docs/locus-wire-view-and-ci-hardening/locus-wire-view-and-ci-hardening-acceptance.md` 写入 `M-01 / Step 1` 的「下一步要达成的结果」、预期与预计投入。
