# 设计评审账本

跨轮追加，不覆盖。类别：blocking（阻塞）、note（注意事项）、out-of-scope（范围外）。状态：open、closed、rebutted、note。

| id | 轮次 | 类别 | 攻击对象 | 后果或内容 | 状态 | 处置说明 |
|---|---|---|---|---|---|---|
| L-01 | d0 | note | D-03 | 建议在 M-01 单测中补充大量完全重叠 AABB 压测以验证 SAH 高度决胜与 AVL 旋转退化防护，并核验 remove() 同样保持次线性访问计数与 free_list 零槽位泄漏（非阻塞） | note | |
| L-02 | d0 | note | M-03 | M-03 合并 origin/main 引入并行分支提交后，边界核查应使用三点差异 git diff origin/main...<pr_head> --name-only 而非从初始基线 9cada3f 起的二点差异，以避免误将并行合入文件判为越界；同时确认 DamageTracker::is_empty() 在 mark_full_viewport() 后返回 false（非阻塞） | note | |


## d0 · 独立评审结论（首次立项的评审）

- **结论**：`通过`
- **核验摘要**：
  1. **阻塞问题检查（条件 1）**：逐项核验 `D-01`–`D-05` 与 `docs/l2-architecture-and-seam-contract.md`、`AGENTS.md`、`scripts/ci.sh`、`prompt/locus.md`（Q-03 及下游 Q-04/Q-05/Q-06 消费需求），无未反驳阻塞问题（仅记录 2 条非阻塞注意事项 `L-01`、`L-02`）。亲自核查 `src/math/pkg.generated.mbti`、`src/math/rect.mbt`、`src/math/handle.mbt`（确认 `SceneNodeId` `#valtype` + `Eq`/`Hash`/`Debug` 与 `Rect` 半开点包含/严格开区间相交/空矩形单位元语义完备）、`docs/locus-math-geometry/retro.md`（实测单位成本一致），并独立运行 `bash scripts/ci.sh` 与 `gh auth status` 复核基线 `9cada3f` 三后端 `29/29` 全绿零警告及 GitHub 认证就绪。
  2. **验收契约与编号要求（条件 2）**：核心目标 1–3 均建有字段齐全的 A 类验收契约，残余容忍为 `0` 与 Task「价值判断」一致；`REQ-01`–`REQ-06` 逐项写明确立方式。
  3. **真实切片运行与估算（条件 3）**：3 份契约共享基线真实切片运行（`evidence/d0/clean-clone-ci.txt`，`29/29` × 3 后端 = `87` 次测试执行全部通过、`0` 失败、`0` 未知，干净克隆冷运行 `1908 ms`、工作树热运行 `289 ms`）；未验证项（`R-03`、`R-04`）均列为开放风险；估算 `C = 3` 复用前序任务与本轮实测单位成本、写明假设并与硬预算（`0 美元`）分开。
  4. **风险与竖切片（条件 4）**：立项期义务 `R-01`、`R-02` 已以真实证据退休；`R-03` 排入首个里程碑 `M-01`（纯数组无环 BVH + `10,000+` 节点次线性断言 + `.mbti` + 三后端门禁的完整端到端竖切片），`R-04` 排入 `M-02`/`M-03`；各风险均写明消除方式与分支。
- **进入实现**：状态头已更新为 `status: 实现中`，`next-step` 设为 `M-01 / Step 1`，预期与预计投入已写入 `docs/locus-spatial-damage/locus-spatial-damage-acceptance.md`。
