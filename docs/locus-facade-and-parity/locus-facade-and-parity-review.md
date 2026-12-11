# 设计评审账本

跨轮追加，不覆盖。类别：blocking（阻塞）、note（注意事项）、out-of-scope（范围外）。状态：open、closed、rebutted、note。

| id | 轮次 | 类别 | 攻击对象 | 后果或内容 | 状态 | 处置说明 |
|---|---|---|---|---|---|---|
| L-01 | d0 | note | D-05（链路 2 贝塞尔路径覆盖） | D-05 第 2(b) 项描述了自交五角星（折线）与同心圆环（add_circle 底层使用 CubicTo），实现 src/canvas_e2e_test.mbt 时宜同时显式构造含 QuadTo/CubicTo 曲线段的自由贝塞尔路径并验证其 RenderOp 往返与轮廓命中，使 REQ-05 对贝塞尔矢量路径的覆盖一目了然。 | note | |
| L-02 | d0 | note | 契约:1（src/pkg.generated.mbti 符号核验口径） | moon info 会将 pub using 类型输出到 // Type aliases、将重导出的 pub fn/pub const 与根包自有函数输出到 // Values，且因 scene_graph/pointer_router 签名使用 @core.Runtime 而在 import 块列出 fluxionlab/delta/core。M-01 自查与独立验收脚本须同时解析 // Values 与 // Type aliases 并对照六子包 .mbti 并集核对全部 66 类型 + 12 重导出函数 + 6 WIRE_* 常量 + 7 根包自有函数（共 91 个公开符号），0 漏导且 0 私有槽位结构暴露。 | note | |
| L-03 | d0 | note | D-03（render_frame_wire 编码器复用测试） | 经核实 src/display_list/wire_encode.mbt 中 WireEncoder::encode 在每次编码入口调用 self.buf.reset()，跨帧复用同一 WireEncoder 安全；建议在 src/locus_test.mbt 中显式覆盖脏帧后接静态 0 指令帧复用同一 encoder 的 render_frame_wire 路径，验证 last_byte_length() 正确收缩且两帧均 8 字节对齐可无损解码。 | note | |


## 评审结论（d0 — 首次立项的评审）

- **结论**：`通过`（`status` 已置为 `实现中`，`next-step` 已置为 `M-01 / Step 1`）
- **独立核验证据**：
  - 基线与纯净性：独立核验 `HEAD == origin/main == c1691d308b774e5aab24d9ad166e8404782f855f`、`.deps/delta` 工作树干净、`grep -rnE '\bextern\b' src/` 为空、`moon 0.1.20261207`，并实跑 `bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端全部 `150/150 passed, 0 failed` 零警告通过。
  - 六大子包符号与 API 签名核验：独立解析全部 6 份 `src/*/pkg.generated.mbti`，确认共 `66` 个公开类型/枚举（`math` 10、`primitive` 27、`spatial` 3、`scene` 3、`input` 13、`display_list` 10）、`12` 个顶层公开函数（`input` 6、`display_list` 6）与 `6` 个 Wire 常量（`display_list` 6），跨包命名冲突为 `0`，无任何内部私有槽位结构暴露（`RetainedDiagnostics` / `RouterDiagnostics` 仅含只读诊断计数，其余结构体均为私有字段）；核对 `D-03` 6 个顶层便捷函数与 `SceneGraph::new`/`flush_frame`、`PointerRouter::new`、`WireEncoder::new`/`encode`、`build_display_list*`/`encode_frame` 签名完全匹配，且 `WireEncoder::encode` 入口自动 `reset()`；核对 `.deps/delta/src/{moon.pkg,facade.mbt}` 确认根包 `for "test"` 黑盒隔离与 `pub using` 机制与上游一致。
  - 历史单位成本核验：独立核对 `docs/locus-scene-graph/retro.md`、`docs/locus-hit-test-and-input/retro.md` 与 `docs/locus-display-list-and-wire/retro.md` 终止总结，确认 `§6`/`§7` 所引用的工作者步成本（`~6.0–7.0 min/步`）、验收圈成本（`~3.0–4.0 min/圈`）与复评频率（`0.0` 次/圈）与历史实测吻合。
- **四项评审条件核验**：
  1. **无未反驳阻塞问题**：满足 — 0 项阻塞问题；记录 `3` 项非阻塞注意事项（`L-01`–`L-03`）留存于账本供实现与验收参考。
  2. **验收契约字段与编号要求确立方式**：满足 — 3 条核心目标各有完整 A 类契约，字段齐全，残余容忍为 `0` 与 Task「价值判断」一致；`REQ-01`–`REQ-08` 均在 `§2` 写明确立方式并映射至里程碑。
  3. **真实切片运行、单位成本与估算**：满足 — 三份契约均附 `d0` 真实切片计数与实测耗时（`ci.sh` `3261 ms`，干净克隆全套含三后端 `--release --deny-warn` `11293 ms`，6 个子包全量符号审计），未验证部分已列为 `R-03`–`R-05`；`C = 2` 引用实测单位成本、假设明确，且 `$0` 硬预算与估算独立列明。
  4. **风险清单与竖切**：满足 — 立项期义务 `R-01`、`R-02` 已通过源码审计、`pub using` 三后端实验与干净克隆基线实测退休；`R-03`–`R-05` 消除方式与触发分支清晰；`M-01` 为端到端可运行的竖切片，且两步划分符合「步的大小」成本权衡。
- **下一步**：进入实现期，派发工作者执行 `M-01 / Step 1`（完成条件、预期与预计投入已写入 `docs/locus-facade-and-parity/locus-facade-and-parity-acceptance.md`）。
