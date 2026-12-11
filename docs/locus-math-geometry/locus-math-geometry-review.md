# 设计评审账本

跨轮追加，不覆盖。类别：blocking（阻塞）、note（注意事项）、out-of-scope（范围外）。状态：open、closed、rebutted、note。

| id | 轮次 | 类别 | 攻击对象 | 后果或内容 | 状态 | 处置说明 |
|---|---|---|---|---|---|---|
| L-01 | d0 | note | D-03 | Vec2::length/distance 建议优先采用 @core_math.hypot 规避大坐标平方溢出；Edges 负值/非负边界与 Vec2 标量运算有限值边界应在 M-01 文档与单测中显式覆盖（非阻塞） | note | |
| L-02 | d0 | note | D-04 | Color::from_u32_rgba 与 to_u32_rgba 建议明确锁定 0xRRGGBBAA 字节序，便于下游 Q-06 二进制编解码直接消费（非阻塞） | note | |


## d0 · 独立评审结论（首次立项的评审）

- **结论**：`通过`
- **核验摘要**：
  1. **阻塞问题检查（条件 1）**：逐项核验 `D-01`–`D-07` 与 `docs/l2-architecture-and-seam-contract.md`、`AGENTS.md` 及 `prompt/locus.md`（Q-01..Q-06），无未反驳阻塞问题（仅记录 2 条非阻塞注意事项 `L-01`、`L-02`）。亲自核查 `.deps/delta/src/core/ids.mbt`、`moonbitlang/core/int` (`@int.MAX_VALUE : Int32`)、`moonbitlang/core/math`、`moonbitlang/core/double`、`double_round_nonjs.mbt` 与 `double_round_js.mbt`（三后端均实现 round-half-towards-+∞ 且 `[-0.5, 0)` 返回 `-0.0`），并独立运行 `bash scripts/ci.sh` 复核基线三后端全绿。
  2. **验收契约与编号要求（条件 2）**：核心目标 1–3 均建有完整 A 类验收契约，残余容忍为 `0` 与 Task「价值判断」一致；`REQ-01`–`REQ-08` 逐项写明确立方式。
  3. **真实切片运行与估算（条件 3）**：3 份契约共享真实基线干净克隆与本地运行实测（`evidence/d0/clean-clone-ci.txt`，3/3 后端通过、0 失败、0 未知；冷运行 `2789 ms`、热运行 `268 ms`）；未验证项（`R-03`、`R-04`）均列入风险；`C = 2` 标明假设并与硬预算（`0 美元`）分离。
  4. **风险与竖切片（条件 4）**：立项期义务 `R-01`、`R-02` 已以真实证据退休；`R-03` 排入首个里程碑 `M-01` 且不触及已完成里程碑返工或跨层接口破坏；`R-04` 排入 `M-02`；`M-01` 为覆盖代码、黑盒测试、`.mbti` 与三后端门禁的完整端到端竖切片。
- **进入实现**：状态头更新为 `status: 实现中`，`next-step` 设为 `M-01 / Step 1`，预期与预计投入已写入 `docs/locus-math-geometry/locus-math-geometry-acceptance.md`。
