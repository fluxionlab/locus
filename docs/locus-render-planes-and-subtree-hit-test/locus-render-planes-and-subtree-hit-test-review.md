# 设计评审账本

跨轮追加，不覆盖。类别：blocking（阻塞）、note（注意事项）、out-of-scope（范围外）。状态：open、closed、rebutted、note。

| id | 轮次 | 类别 | 攻击对象 | 后果或内容 | 状态 | 处置说明 |
|---|---|---|---|---|---|---|
| L-01 | d0 | note | D-02 | insert_child 跨父挂载时须沿新父祖先链向上 OR cslot.subtree_plane_mask \| plane_bit(new_eff_plane(child))（而非仅 OR child 自身平面位），以免脏态未 flush 时漏掉已带子孙平面覆盖的挂载子树；set_plane(id, None) 亦须将继承自父节点的新有效平面位向上 OR。 | note | |
| L-02 | d0 | note | D-02 | kinematics.mbt Step 3b 中 DIRTY_SUBTREE_PLANES 的自底向上刷新不可耦合在 new_sub != old_sub（AABB 变化）分支内，否则无墨水节点（Container 或 Paint::None 的 DismissScrim）改平面或增删时无法将 subtree_plane_mask 收缩/传播至 root()。 | note | |
| L-03 | d0 | note | D-01 | flush_subtree 中须对纯改平面过渡（old_committed_plane != new_effective_plane 且 new_rendered == old_rendered）仍向 old_committed_plane 记移除墓碑、向 new_effective_plane 记脏区并锁存 committed_plane；SceneGraph::dispose() 须同步清理 root_slot.bind_plane、plane_damages、full_viewport_all_planes 并重置 root_slot.subtree_plane_mask 与 committed_plane。 | note | |
| L-04 | d0 | note | D-06 | build_pruned_adjacency_scoped 须验证每个空间候选的 path_from_root 包含 subtree_root（定位 root_idx）且仅沿 k > root_idx 建边，确保 cid == subtree_root 时返回 Some(空表) 正常命中自身且不越界污染祖先边。 | note | |

## 评审结论（d0 · 首次立项评审）

- **结论**：`通过`
- **账本统计**：`blocking = 0`、`note = 4`（`L-01`–`L-04`）、`out-of-scope = 0`。
- **四项评审条件核验结果**：
  1. **无未反驳的阻塞问题（概念 6）**：通过。已独立核读 `src/scene/{types,scene_graph,kinematics,reactive}.mbt`、`src/display_list/{types,builder,wire_types}.mbt`、`src/input/{hit_testing,router}.mbt`、`src/primitive/visual.mbt`、`src/facade.mbt`、`scripts/ci.sh` 及全部子包 `.mbti`，`D-01`–`D-08` 与 `REQ-01`–`REQ-09` 完整对应且无跨里程碑返工或违背约束的设计缺陷；4 项实现期边界提醒已记为 `note`（`L-01`–`L-04`），不阻塞放行。
  2. **核心目标契约字段齐全且残余容忍一致**：通过。`C-01`–`C-03` 覆盖全部 3 条核心目标，性质（A+B 类，零 C 类）、人口权威来源、信任基、未知即失败、残余容忍（`0`）、适用条件与探索边界、资格化方式与验收命令均齐备，第 2 节完整映射 `REQ-01`–`REQ-09` 的确立方式。
  3. **真实切片实测与估算/硬预算分离**：通过。已独立重跑 `bash scripts/ci.sh` 复验基线（7 包全人口、`188/188` × 3 后端 = `564/564` 通过、0 失败、0 未知、`.deps/delta` 零改动），核实 `evidence/d0/unit-cost-samples.log` 7 个样本中位 `68 ms` 与历史任务实测单位成本；估算 `C = 4` 标明假设与下次核对点，并与用户硬预算（付费验证 `0 美元`）分离列明。
  4. **风险清单与首个竖切里程碑**：通过。`R-00` 经基线实测与源码核验已真实退休，`R-01`–`R-04` 均限定于各自里程碑内消除且写明分支；`M-01` 为可运行、可全仓门禁验收的首个竖切里程碑并退休最高风险（`R-01`、`R-02`）。
- **状态头与快照动作**：置 `status: 实现中`、`next-step: M-01 / Step 1`，写入 `approved-d0` 快照并在验收记录落盘 `M-01 / Step 1` 的完成条件、可核对预期与预计投入。
