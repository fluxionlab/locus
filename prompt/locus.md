# 任务

status: 进行中

会话后端：Antigravity（独立顶层会话；编排任务内部子角色使用 Antigravity 原生 `invoke_subagent` 隔离执行）
会话启动：`/Users/draco/Work/fluxionlab/locus/main/prompt/skill/new-antigravity-session.md`（执行 `bash /Users/draco/Work/fluxionlab/locus/main/prompt/skill/new_antigravity_session.sh -w <执行目录> --model gemini-4-neon-high "<prompt>"`）
会话启动参数：`-w /Users/draco/Work/fluxionlab/locus/main --model gemini-4-neon-high`
主仓库根：`/Users/draco/Work/fluxionlab/locus/main`（检出主分支 `main`，远端 `origin`）
hub：`/Users/draco/Work/fluxionlab/locus`（隔离 worktree 建在 `<hub>/<任务名>`）
并发上限：2（同时处于`修复中`的行数上限）
模型放置（编排项）：主 agent Gemini 4 Neon / High；独立评审 Gemini 4 Neon / High；工作者 Gemini 4 Neon / High；验收者 Gemini 4 Neon / High

我们在全局有生成任务的 skill，它们能自动启动新 session，用主从编排或循环的方式解决问题。每个任务一次只处理一个问题；本文按`依赖`列与`并发上限`同时运行多个互不依赖的任务，`隔离`=`worktree` 的任务各在自己的 worktree 与分支上运行，完成时由任务自己合入 `main`。队列项分三类：`编排`项派发一个主从编排任务（新 session 生成任务文件并作为主 agent 运行到终态，终态后接力回本文）；`循环`项派发单个循环任务；`并列`项派发一个并行批次（由新 session 建立并行监督，汇合完成后接力回本文）。

你的任务是：检查一次本文「队列」表，并按下面的分支执行。处理完即结束，不要向用户提问。

你只做队列调度、改本文「队列」表中的状态、按「建立 worktree」与「收尾 worktree」执行 git 命令、按第 0 步同步本文的改动、按模板启动新 session。不要自己调用任务生成 skill，不要自己当主 agent，不要自己建立并行监督或执行汇合，不要自己执行 Task 1，不要自己修复代码。不要修改来源文档。不要改写队列项的范围或正文。

## 分支

0. 在主仓库根执行 `git pull --ff-only`，然后读本文「队列」表。本文的每次改动在标记后立即同步。下文的「同步」指：在主仓库根提交本文的改动并 `git push origin main`；推送被拒绝时 `git pull --ff-only`，从第 0 步重新执行一次。

1. 如果本文开头 status 为`已解除`或`已完成`，直接结束，不启动新 session。

2. 如果全部任务都已经结束（没有`未修复`也没有`修复中`）：将本文开头 status 改为`已完成`，直接结束。

3. 对每一个`修复中`的任务，按该行`类型`检查进度：`编排`项与`循环`项读任务方案文档 `<执行目录>/docs/${任务名}/${任务名}.md`，按 3.1–3.3 执行；`并列`项读并列文档 `prompt/${任务名}.md`，按 3.4–3.6 执行。`执行目录`由该行`隔离`列决定：`main` 为主仓库根，`worktree` 为 `/Users/draco/Work/fluxionlab/locus/${任务名}`。

   3.1. 如果 status 为`已完成`：`隔离`=`worktree` 时先按「收尾 worktree」执行；收尾成立后（或`隔离`=`main`）将该行状态改为`已修复`，同步。收尾不成立时该行保持`修复中`，在结束前报告。

   3.2. 如果 status 为`停止尝试`、`不可实现`或`协议失败`：将该行状态改为`已终止`，同步。worktree 与分支保留给用户，本文不处理。

   3.3. 如果没有该文件，或 status 为`立项中`或`实现中`：该行不动。

   3.4. 如果 status 为`已完成`：将该行状态改为`已修复`，同步。

   3.5. 如果 status 为`部分完成`或`已解除`：将该行状态改为`已终止`，同步。汇合残留的 worktree 与分支保留给用户，本文不处理。

   3.6. 如果没有该文件，或 status 为`进行中`或`汇合中`：该行不动。

4. 当`修复中`的行数少于`并发上限`时派发：按优先级（相同则取表中更靠前的一行）选取一个`未修复`、且`依赖`列中每个 id 的状态都为`已修复`（`依赖`为`无`视为满足）的任务；`隔离`=`main` 的行只在没有其它`隔离`=`main` 的`修复中`行时可派发；先把该行状态改为`修复中`并同步；`隔离`=`worktree` 时按「建立 worktree」执行；再按该行`类型`选模板作为 prompt：`编排`用「编排派发模板」，`循环`用「循环派发模板」，`并列`用「并列派发模板」。把模板中的`${任务名}`换成该行的任务名、`${范围}`换成该行范围的原文、`${执行目录}`换成该行的执行目录；`隔离`=`worktree` 的`编排`项保留模板第 6 条，其它情况删去第 6 条。用「会话启动」中的方法启动新 session（必须执行 `new_antigravity_session.sh` 创建独立顶层会话，不得用当前会话的 `invoke_subagent` 代替），启动参数为「会话启动参数」中的参数并把 `-w` 改为该行的执行目录，prompt 为填好的模板。重复本步直到`修复中`的行数达到`并发上限`或没有可派发的任务。`依赖`中含`已终止`任务的行不可派发，在结束前报告。

5. 结束前报告：本轮改动的行、启动的 session、因依赖未满足或收尾不成立而未处理的行。本轮没有任何改动时只报告一句。

## 建立 worktree

在主仓库根执行；`git status --porcelain` 非空时先 `git add -A && git commit -m "queue: 派发前提交" && git push origin main`。

```bash
git worktree add -b ${任务名} /Users/draco/Work/fluxionlab/locus/${任务名} main
bash /Users/draco/Work/fluxionlab/locus/${任务名}/scripts/ensure-deps.sh /Users/draco/Work/fluxionlab/locus/${任务名}
```

## 收尾 worktree

在主仓库根执行。成立条件：`git fetch origin && git merge-base --is-ancestor ${任务名} origin/main` 退出 0（任务的分支已合入 `main`）。成立时（远端分支已不存在时跳过最后一条）：

```bash
git worktree remove /Users/draco/Work/fluxionlab/locus/${任务名}
git branch -d ${任务名}
git push origin --delete ${任务名}
```

不成立时不执行任何删除，该行保持`修复中`。

## 编排派发模板

```
生成主从编排任务并执行：
使用全局 skill orchestrated-task（SKILL 路径：`/Users/draco/.codex/skills/orchestrated-task/SKILL.md`）生成任务文件，然后在本 session 里作为主 agent 执行它。需求：${范围}，以其中描述的事项为任务需求。

注意：
1. 一定使用 ${任务名} 作为任务 slug（任务文件 docs/${任务名}/${任务名}-task.md）。范围中的「本文」指队列文档 `/Users/draco/Work/fluxionlab/locus/main/prompt/locus.md`。
2. 模型放置：主 agent Gemini 4 Neon / High；独立评审 Gemini 4 Neon / High；工作者 Gemini 4 Neon / High；验收者 Gemini 4 Neon / High。在 Antigravity 内派发子角色时使用 `invoke_subagent`（`TypeName: "self"`, `Model: "inherit"`）继承主会话模型，并用 `send_message` 实现同一步续用与双工问答。
3. 本任务属于队列 `/Users/draco/Work/fluxionlab/locus/main/prompt/locus.md`。生成任务文件时，在「任务」一节的「任务特定说明」里写入下面这段接力条款（原文），并在 retro.md 的运行标题之后重复一次：「本任务属于队列 `/Users/draco/Work/fluxionlab/locus/main/prompt/locus.md`。主 agent 在任何终止出口（状态头 status 为 已完成、停止尝试、不可实现 或 协议失败）向用户报告之后，使用 `/Users/draco/Work/fluxionlab/locus/main/prompt/skill/new-antigravity-session.md` 中的方法启动一个新的 chat（执行 `bash /Users/draco/Work/fluxionlab/locus/main/prompt/skill/new_antigravity_session.sh -w /Users/draco/Work/fluxionlab/locus/main --model gemini-4-neon-high "Please execute /Users/draco/Work/fluxionlab/locus/main/prompt/locus.md"`），只要启动并确认输出 conversationId 就可以结束，不要自己执行队列文档。主会话中断后恢复的主 agent 到终态时同样执行本条。」
4. 生成后不要停下等待用户：立即按任务文件「主 agent」段的「首次进入」开始立项，并全程作为主 agent 运行到终态，终态后按第 3 条接力。若 docs/${任务名}/${任务名}-task.md 已经存在（上一个主会话中断），不要重新生成，按「主会话中断后的恢复」继续。
5. 生成阶段无法完成（准入分类或价值判断写不出、前置资源不满足等需要用户决定的情况）时不要向用户提问：把原因写进 docs/${任务名}/retro.md（目录不存在则创建；不要写任务文件和方案文档），到队列文档 `/Users/draco/Work/fluxionlab/locus/main/prompt/locus.md`「队列」表中把任务名为 ${任务名} 的一行状态改为`已终止`，提交并推送改动，然后用第 3 条的方法启动 `Please execute /Users/draco/Work/fluxionlab/locus/main/prompt/locus.md`，启动即结束。重新派发时沿用同一 slug 与目录（只留下 retro.md、没有任务文件的目录不算已有任务），不改用 -v2 等新 slug。
6. 本任务在隔离 worktree `${执行目录}`（分支 `${任务名}`，从 `main` 切出）上执行，不直接改动 `main`：检查点提交推送到 `origin ${任务名}`。生成任务文件时把本条写进「任务特定说明」，并把「合入 main」作为最后一个里程碑的完成条件：工作者把最新 `origin/main` 合并进分支（`git merge origin/main`，不用 rebase；冲突按仓库规则解决，共享的台账与清单取并集），`bash scripts/ci.sh` 通过后先 `git push -u origin ${任务名}`，再执行 `gh pr create --fill`，`gh pr checks --watch` 全绿后 `gh pr merge --merge`（不要传 `--delete-branch` 以免 worktree 内切回 `main` 报错）；验收者在 `origin/main` 的干净克隆上运行 `bash scripts/ci.sh` 核验该里程碑。终态之后、接力之前，主 agent 把终态的记录提交合入 `main`：`git fetch origin && git merge --no-edit origin/main`，然后 `git push origin HEAD:main`（若因并发推送被拒绝则重做 `git fetch origin && git merge --no-edit origin/main && git push origin HEAD:main`；此时分支领先 `main` 的只有 `docs/${任务名}/` 的记录提交，不重跑合入前检查）。`.deps/delta` 是指向同级只读上游 `fluxionlab/delta` 的工作区符号链接，严禁修改 `.deps/delta` 内任何文件，亦严禁不带路径裸跑 `moon info`（更新 `.mbti` 统一执行 `bash scripts/update-mbti.sh`）；全部测试均为纯内存确定性计算，多个 worktree 可完全独立并行运行 `bash scripts/ci.sh`。队列文档本身只在主仓库根改动，不在本 worktree 改动。
```

## 循环派发模板

```
生成循环任务：
${范围}，深度求证其中指出的所有问题，如果问题存在就进行修复。

注意：
1. 一定使用 ${任务名} 作为任务名.
2. 启动新 session 的部分使用 `/Users/draco/Work/fluxionlab/locus/main/prompt/skill/new-antigravity-session.md` 的版本（参数 `-w <目录> --model gemini-4-neon-high`）.
3. 如果正常生成任务，完成后应该直接启动新 session 执行 Task 1.
4. 本循环任务属于队列 `/Users/draco/Work/fluxionlab/locus/main/prompt/locus.md`。生成任务文件时必须把该路径写入任务文件头部 `queue:` 字段，并把所有终止出口写成启动 `Please execute /Users/draco/Work/fluxionlab/locus/main/prompt/locus.md`（不要写成「终止，不启动新的 chat」）。
```

## 并列派发模板

```
建立并行监督（队列内嵌模式）：
使用全局 skill parallel-supervisor 的队列内嵌模式建立并行监督。${范围}，按该正文小节中的子项表建立，不要重新拆分、不要合并子项，也不要重新判定改动面。

注意：
1. 一定使用 ${任务名} 作为监督名，并列文档为 prompt/${任务名}.md。范围中的「本文」指队列文档 `/Users/draco/Work/fluxionlab/locus/main/prompt/locus.md`。
2. 本批次属于队列 `/Users/draco/Work/fluxionlab/locus/main/prompt/locus.md`：建立时必须把 `queue: /Users/draco/Work/fluxionlab/locus/main/prompt/locus.md` 写入并列文档头部，汇合终止句写成启动 `Please execute /Users/draco/Work/fluxionlab/locus/main/prompt/locus.md`；队列接力使用 `/Users/draco/Work/fluxionlab/locus/main/prompt/skill/new-antigravity-session.md`，启动参数 `-w /Users/draco/Work/fluxionlab/locus/main --model gemini-4-neon-high`。
3. 全部扇出即完成，不要等待，不要自己执行 Task 1，也不要自己执行「分支」或「汇合」一节。
```

## 队列

来源：依据仓库权威画像 `docs/agent-project-profile.md`、跨仓接缝规范 `docs/l2-architecture-and-seam-contract.md`、`AGENTS.md` 及只读上游 `@delta` 接口契约（`.deps/delta/src/**/pkg.generated.mbti`），在 MoonBit 1.0 下完整构建 FluxionLab L2 保留模式响应式 2D 矢量场景图代数内核 `fluxionlab/locus`（覆盖 2D 几何线性代数底座、视觉图元与路径几何层、动态空间加速索引与有界多矩形脏区域合并层、Arena 保留场景树与 `@delta` 响应式及跨仓布局/文本塑形接缝层、精确几何指针命中与有状态事件路由层、脏区裁剪状态栈显示列表与 8 字节对齐扁平二进制序列化层，以及统一根门面与三后端 Perceus 零泄漏综合门禁）。

| id | 优先级 | 状态 | 类型 | 任务名 | 依赖 | 隔离 | 范围 |
|---|---|---|---|---|---|---|---|
| Q-01 | P0 | 已修复 | 编排 | locus-math-geometry | 无 | main | 阅读本文 Q-01 正文 |
| Q-02 | P0 | 已修复 | 编排 | locus-visual-primitives | Q-01 | worktree | 阅读本文 Q-02 正文 |
| Q-03 | P0 | 已修复 | 编排 | locus-spatial-damage | Q-01 | worktree | 阅读本文 Q-03 正文 |
| Q-04 | P0 | 未修复 | 编排 | locus-scene-graph | Q-02, Q-03 | main | 阅读本文 Q-04 正文 |
| Q-05 | P0 | 未修复 | 编排 | locus-hit-test-and-input | Q-04 | worktree | 阅读本文 Q-05 正文 |
| Q-06 | P0 | 未修复 | 编排 | locus-display-list-and-wire | Q-04 | worktree | 阅读本文 Q-06 正文 |
| Q-07 | P0 | 未修复 | 编排 | locus-facade-and-parity | Q-05, Q-06 | main | 阅读本文 Q-07 正文 |

### 各项共同约定

每一项 `Q-01`–`Q-07` 正文均以本节为共同前提与默认价值判断；各项正文补充该项特有的目标、单向依赖包边界与验收约束。

- **权威画像、前置资源与环境**：
  - `docs/agent-project-profile.md`、`docs/l2-architecture-and-seam-contract.md` 与 `prompt/skill/cycle.mjs` 均已在仓库就绪（生成编排任务时直接逐字嵌入画像，无需停下等待人工确认）。
  - 执行任何 shell 命令前设置 `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH"`；前置资源 `moon`（v0.1.20261207 / MoonBit 1.0）、`node`（v26.13.0）、`gh`（已登录 GitHub）均已就绪。
- **跨仓铁律与生成文件纪律**：
  - 100% 纯 MoonBit 实现（核心包零 `extern "js"`、零平台专有 `extern "C"`）；标量统一使用 `Int32`（集合索引/长度/计数/UTF-16 偏移）与 `Double`（逻辑像素几何坐标/尺寸/滚动偏移，左上角原点 `(0.0, 0.0)`，`+X` 向右、`+Y` 向下，顺时针弧度）；任何实现 `Eq` 的样式或几何类型严禁混入 `NaN`（缺省值用 `Option` 或枚举表达，数值边界构造入参做有限值校验或规范化）。
  - 所有 `pkg.generated.mbti` 统一通过 `bash scripts/update-mbti.sh` 自动生成并纳入 Git 提交，严禁手工编辑 `.mbti`，严禁不带路径裸跑 `moon info` 触碰只读上游 `.deps/delta`（上游 `fluxionlab/delta` 严格只读）。
- **统一门禁与远端同步**：
  - 每个工作步检查点与里程碑验收均须通过 `bash scripts/ci.sh`（覆盖 `.deps/delta` 链接检查、`moon fmt --check`、全子包 `.mbti` 零漂移且无未跟踪残留、`native` / `js` / `wasm-gc` 三后端 `moon check --deny-warn` 与 `moon test` 100% 通过，以及 `.deps/delta` 零改动）。
  - `隔离`=`main` 的任务（`Q-01`、`Q-04`、`Q-07`）在里程碑收口及终态记录提交后均须执行 `git push origin main`，确保 `origin/main` 始终与本地 `main` 同步（供后续干净克隆验收及下游 worktree 分支切出使用）。
- **准入分类与价值判断通用口径（无人值守生成必填项）**：
  - **准入分类**：全部为 **A 类**（所有核心目标与架构不变量均由仓库内纯内存确定性单元/不变量/压力测试及 `bash scripts/ci.sh` 三后端门禁直接判定；无不可自动判定的 B/C 类语义目标）。
  - **残余容忍**：`0`（Perceus 双向强引用泄漏、作用域销毁或节点移除后的 `RetainedDiagnostics` 存活残留、帧间幽灵像素漏报、伪增量全树重算、奇异矩阵 `NaN`/`Infinity` 坐标污染、编译警告与测试失败容忍度均为 `0`）。
  - **抽样策略**：不适用（A 类确定性契约，每次在 `native` / `js` / `wasm-gc` 三后端 100% 全量执行）。
  - **付费验证上限**：`0 美元`（纯本机内存确定性几何、响应式与二进制编解码验证，不调用任何外部付费服务）。
  - **范围判定**：严格遵守各任务「边界」指定的子包目录与 `docs/<任务名>/`；非本子包职责的扩展想法登记入设计风险项或 `retro.md`，严禁跨界修改非归属子包或根包 `src/moon.pkg`，保障并行 worktree 合并零冲突。
  - **降级分支**：跨仓契约不变量（双矩阵 `W_self`/`W_children` 运动学分离、帧锁存 `rendered_world_aabb` 零残影、有界多矩形脏区不退化全屏重绘、8 字节自然对齐二进制协议、双重 `RetainedDiagnostics` 归零、三后端零警告全绿）无降级分支；仅在不改变复杂度与跨仓语义的内部辅助构造器命名上，可按 MoonBit 1.0 类型系统选择最清晰的正交签名并登记设计决定 `D-n`。

### Q-01 正文

目标：
1. 在独立子包 `src/math/`（包路径 `fluxionlab/locus/math`，零内部包依赖）建成跨层代数句柄与无环泛型代数槽位容器：
   - `#valtype` 场景节点句柄 `SceneNodeId`（派生 `Eq`、`Hash`、`Debug`）：严禁对外暴露裸 `(index, gen)` 构造器防止伪造句柄；提供空哨兵 `none()`（`gen == 0`）、`is_valid() -> Bool` / `is_none() -> Bool`，以及与跨仓 `user_tag : UInt64` 无损互转的 64 位打包接口 `to_u64() -> UInt64` 与 `from_u64(UInt64) -> SceneNodeId`（32 位代数 `gen` + 32 位槽位 `index`，根除同帧槽位销毁复用的 ABA 悬垂误写）。
   - 配套泛型代数槽位池 `GenArena[T]`：支持 `new`、`alloc(T) -> SceneNodeId`、`alloc_with((SceneNodeId) -> T) -> SceneNodeId`、`get(SceneNodeId) -> T?`、`set(SceneNodeId, T) -> Bool`、`remove(SceneNodeId) -> T?`、`contains(SceneNodeId) -> Bool`、`active_count() -> Int32`、`clear` 与受控遍历；释放槽位时递增代数且永不发出 `gen == 0`，对过期代数句柄或越界句柄的一切读写安全返回 `None` / `false`。
2. 在 `src/math/` 实现严格遵守 `docs/l2-architecture-and-seam-contract.md` 第 2 节度量衡与坐标系不变量的 2D 几何、线性代数与色彩原语（所有带 `Eq` 的结构保证无 `NaN` 污染）：
   - 基础几何量：`Vec2`（加减、数乘、点积、叉积、模长、距离、线性插值、有限值判定）、`Size`、`Edges`（四边外扩/内缩量）以及 `Color`（RGBA8 / 直通与预乘 Alpha 换算、不透明度因子叠乘、全透明判定）。
   - 空安全矩形 `Rect`（左上角原点，`+X` 向右，`+Y` 向下）：`width <= 0.0 || height <= 0.0`（及非有限输入规范化）统一视为**空矩形**；`union` 必须将空矩形作为严格单位元（绝不将有效包围盒拉向 `(0.0, 0.0)`）；半开区间点包含 `contains_point`（`[x, x + width) × [y, y + height)`，空矩形恒为 `false`）、`intersection`、`intersects`、`contains_rect`、`inflate` / `outset(Edges)` / `inset(Edges)`，以及**高分屏累积边缘像素网格对齐**函数 `snap_to_pixel_grid(scale_factor : Double) -> Rect`（先对绝对左/上/右/下四边分别按 `round(edge * scale_factor) / scale_factor` 舍入再反推宽高，彻底消除相邻 `50.5px` 兄弟节点在 `1x`/`2x` 下的 `1px` 裂缝或溢出）。
   - 四角独立圆角矩形 `CornerRadii` 与 `RoundedRect`：支持按 CSS Backgrounds-3 规范在相邻圆角半径之和超过边长时做等比例缩放钳制（`effective_radii`），实现精确的四分之一椭圆/圆角切角几何点命中判定 `contains_point(Vec2) -> Bool` 以及同心内外扩 `outset`/`inset`。
   - 2D 仿射变换矩阵 `Transform2D`（`Double` 精度 3×2 矩阵）：支持单位阵、`translate`、`scale`、`rotate`（顺时针弧度为正）、`skew`、矩阵复合 `compose`/`mul`、绕任意锚点变换 `around_origin(origin : Vec2, local : Transform2D)`、平移快路径识别 `is_identity`/`is_translation_only`、**奇异安全求逆 `inverse() -> Transform2D?`**（行列式接近 0 或非有限时返回 `None`，严禁产出 `NaN`/`Infinity`）、点变换 `transform_point`，以及保持空矩形不变性的轴对齐包围盒变换 `transform_rect_aabb(Rect) -> Rect`。
边界：只在 `src/math/` 与 `docs/locus-math-geometry/` 新增和修改文件；不动根包 `src/moon.pkg` 与 `src/locus.mbt`。必须确保 `src/math/` 的公开接口完整支撑下游并行子包 `src/primitive/`（Q-02）与 `src/spatial/`（Q-03）零修改直接消费。
验收约束：`bash scripts/ci.sh` 在 `native`、`js`、`wasm-gc` 三后端零警告全绿；单测完整覆盖 `GenArena` 槽位高频复用 ABA 拦截、空矩形与负坐标包围盒 `union` 单位元性质、相邻半像素兄弟节点累积边缘对齐闭合零裂缝、圆角半径超限缩放与切角内外边界点命中、旋转+缩放+错切复合矩阵与逆矩阵往返精度、奇异退化矩阵求逆返回 `None` 且零 `NaN`，以及 `1e7 px` 大坐标平移缩放精度不退化；完成后推送 `origin main`。
价值判断：遵循「各项共同约定」；A 类确定性契约；`NaN` 污染、ABA 误命中与像素裂缝容忍度均为 `0`；付费上限 `0 美元`。

### Q-02 正文

目标：
1. 在独立子包 `src/primitive/`（包路径 `fluxionlab/locus/primitive`，仅依赖 `fluxionlab/locus/math`）定义跨层外部资源句柄与完整 2D 材质/画刷描述代数（全部带 `Eq` 类型严禁存入 `NaN`）：
   - 外部资源代数包装句柄（`#valtype`，派生 `Eq`、`Hash`、`Debug`）：已塑形文本句柄 `ShapedTextId`（`none()` 对应 `<= 0`，`from_raw(Int32)`、`to_raw() -> Int32`、`is_valid() -> Bool`）与外部图像句柄 `ImageId`。
   - 材质与画刷：`GradientStop`、`Paint`（`None`、`Solid(Color)`、`LinearGradient`、`RadialGradient`）、`BlendMode`、`StrokeCap`（`Butt`、`Round`、`Square`）、`StrokeJoin`（`Miter`、`Round`、`Bevel`）、`StrokeAlignment`（`Center`、`Inside`、`Outside`）、`StrokeStyle`（线宽、画刷、端点、连接、斜接上限 `miter_limit`、对齐方式）以及多层 `BoxShadow`（偏移 `offset`、模糊半径 `blur_radius`、扩展半径 `spread_radius`、颜色与内外阴影标志 `inset`）。
2. 在 `src/primitive/` 实现矢量路径 `VectorPath` 与精确曲线/绕数/描边几何算法：
   - 路径命令 `PathCommand`（`MoveTo`、`LineTo`、`QuadTo` 二次贝塞尔、`CubicTo` 三次贝塞尔、`Close`）与填充规则 `FillRule`（`NonZero` 非零环绕数、`EvenOdd` 奇偶规则）。
   - 自适应曲率细分展平（De Casteljau 细分，带平坦度容差与最大递归深度保护，兼容极端大坐标与退化控制点）、紧致空安全局部包围盒 `bounds() -> Rect`。
   - 精确几何填充命中 `contains_fill(pt : Vec2, tolerance? : Double) -> Bool`（同时正确处理 `NonZero` 与 `EvenOdd`、凹多边形、自交五角星、带孔圆环及水平边/顶点射线穿过边界不重不漏）与精确描边几何命中 `contains_stroke(pt : Vec2, stroke : StrokeStyle, tolerance? : Double) -> Bool`（准确覆盖线宽、三种端点 Cap、三种转角 Join 及斜接超限退化为斜切 Bevel 的命中轮廓）。
3. 在 `src/primitive/` 定义裁剪形状、指针穿透策略与节点视觉图元描述 `NodeVisual`：
   - `ClipShape`（`None`、`Rect(Rect)`、`RoundedRect(RoundedRect)`、`Path(VectorPath)`，提供统一的局部点裁剪判定 `contains_local_point(Vec2) -> Bool` 与局部裁剪包围盒 `local_aabb() -> Rect?`）与 `PointerEvents`（`Auto`、`None`、`BoxNone` 容器自身透传但子级可命中、`BoxOnly` 仅自身响应不入子级）。
   - `VisualKind`（`Container`、`Box` 圆角边框阴影盒、`Path` 矢量路径、`TextRun` 文本颜色与装饰样式、`Image` 图像裁剪与填充模式——注意：**严禁在 `VisualKind::TextRun` 内重复存储 `ShapedTextId` 或 `first_baseline`**，保证下游 `SceneGraph` 几何槽位为文本塑形句柄的唯一事实源）与 `NodeVisual`（聚合 `kind`、钳制在 `[0.0, 1.0]` 的 `opacity`、`blend_mode`、`clip`、`pointer_events`）。
   - **精确墨水外扩包围盒计算**：提供 `visual_outset() -> Edges` 与 `local_ink_bounds(box_size : Size) -> Rect`，精确计入描边对齐/斜接外扩、外投影 `BoxShadow`（偏移 + `spread` + 模糊核覆盖半径）以及超出局部盒的自由矢量路径包围盒，从根源上保证下游脏矩形追踪覆盖全部阴影与描边像素。
边界（并行 worktree 强隔离）：**只允许新建与修改 `src/primitive/` 及 `docs/locus-visual-primitives/`**；严禁修改 `src/math/`、`src/moon.pkg` 或仓库根级共享文件，确保与并行运行的 Q-03（`src/spatial/`）合并零冲突。
验收约束：`bash scripts/ci.sh` 三后端零警告全绿；单测完整覆盖 `NonZero` vs `EvenOdd` 自交/中空路径命中差分、贝塞尔曲线紧致包围盒与描边端点/斜接转角命中边界、多层外阴影+外描边墨水外扩 `local_ink_bounds` 无漏算；完成 PR+CI 合入 `main` 并在 `origin/main` 干净克隆核验通过。
价值判断：遵循「各项共同约定」；A 类确定性契约；路径绕数误判与阴影/描边墨水外扩漏算容忍度均为 `0`；付费上限 `0 美元`。

### Q-03 正文

目标：
1. 在独立子包 `src/spatial/`（包路径 `fluxionlab/locus/spatial`，仅依赖 `fluxionlab/locus/math`）实现零引用环、纯数组槽位驱动的增量动态空间加速索引 `SpatialIndex`（如基于表面积启发式 SAH 与平衡旋转的 Dynamic AABB Tree / BVH 或 R-Tree）：
   - 支持 `new`、`upsert(id : SceneNodeId, world_aabb : Rect) -> Bool`、`remove(id : SceneNodeId) -> Bool`、`get_aabb(SceneNodeId) -> Rect?`、`clear` 与 `active_count() -> Int32`；当传入空矩形或无效句柄时自动移除旧叶节点（或忽略）且绝不将空矩形插入树中污染祖先包围盒；当节点新旧包围盒未变时 `O(1)` 短路跳过。
   - 支持空间点查询 `query_point(pt : Vec2) -> Array[SceneNodeId]`、矩形区域相交查询 `query_rect(region : Rect) -> Array[SceneNodeId]`（空查询矩形立即返回空数组）、树结构完整性自检 `validate_invariants() -> Bool`，并暴露最近一次查询或更新的内部节点访问计数诊断接口，用于测试直接证明海量节点下的次线性复杂度。
2. 在 `src/spatial/` 实现拒绝全屏退化的**有界多矩形脏区域追踪与合并器** `DamageTracker`（含可配置策略 `DamageConfig`）：
   - 提供帧内脏区收集接口：`record_transition(old_aabb : Rect?, new_aabb : Rect?)`（新旧包围盒完全相同时零脏区记录；发生位移、缩放或显隐变化时同时覆盖旧包围盒与新包围盒以彻底擦除旧像素）、`record_removal(old_aabb : Rect)`（卸载墓碑脏区）、`record_dirty_rect(Rect)` 与 `mark_full_viewport()`。
   - 提供帧提交输出接口 `flush(viewport? : Rect) -> Array[Rect]`：自动过滤空矩形，若给定 `viewport` 则将所有候选脏矩形裁剪至视口内（完全在视口外的屏外变更直接丢弃，输出 `0` 脏区）；对视口内脏矩形执行面积膨胀受控的确定性多矩形合并——仅当两矩形重叠或合并后外接矩形面积不超过各自面积之和的受控膨胀阈值（如 `union_area <= (area_a + area_b) * bloat_limit + slack`）时才合并，且在超出最大脏矩形数上限 `max_rects`（默认不少于 8–16）时仅贪心合并面积浪费最小的一对；`flush` 后自动清空帧内累积队列。
   - **关键不变量**：静态帧（无变更、新旧包围盒相等、或变更全部位于视口外）`flush` 必须严格返回空数组 `[]`；在 `3840 × 2160`（4K）视口中同时更新左上角 `(10, 10, 2, 18)` 闪烁光标与右下角 `(3800, 2130, 16, 16)` 状态指示器时，必须保持为两个独立微小脏矩形（总重绘面积 `< 1000 px²`，绝不可退化合并为百万像素全屏重绘）。
边界（并行 worktree 强隔离）：**只允许新建与修改 `src/spatial/` 及 `docs/locus-spatial-damage/`**；严禁修改 `src/math/`、`src/moon.pkg` 或仓库根级共享文件，确保与并行运行的 Q-02（`src/primitive/`）合并零冲突。
验收约束：`bash scripts/ci.sh` 三后端零警告全绿；构造不少于 `10,000` 个分布在画布上的节点验证局部单节点 `upsert` 与 `64 × 64` 局部视口 `query_rect` 的树节点访问次数远小于 `N`（次线性 `O(log N + k)` 实测断言）且 `validate_invariants()` 恒成立；完整验证 4K 双角微更新不退化、跨帧位移新旧双区全覆盖、屏外变更零脏区及静态帧零输出；完成 PR+CI 合入 `main` 并在 `origin/main` 干净克隆核验通过。
价值判断：遵循「各项共同约定」；A 类确定性契约；全屏退化合并、旧区漏报与 `O(N)` 全表扫描退化容忍度均为 `0`；付费上限 `0 美元`。

### Q-04 正文

目标：
1. 在独立子包 `src/scene/`（包路径 `fluxionlab/locus/scene`，依赖 `fluxionlab/delta`、`src/math`、`src/primitive`、`src/spatial`）建成无环 Arena 保留场景树 `SceneGraph` 与 `@delta.OwnerScope` 确定性生命周期体系：
   - 树拓扑管理：依托 `GenArena` 管理根节点与场景节点槽位，支持 `create_node`、`append_child`、`insert_child`、`remove_child`、带祖先环路检测拦截的 `reparent`、`remove_node`（递归卸载子树）、`z_index : Int32` 层叠序（同 `z_index` 保持子列表稳定插入序）、父节点/子节点/祖先链查询 `ancestors(SceneNodeId) -> Array[SceneNodeId]`（支撑 Desktop 焦点与快捷键冒泡祖先查询）。
   - 环境与显式作用域自动挂靠（遵循 `docs/l2-architecture-and-seam-contract.md` 第 3.5 节）：未显式传入 `scope?` 时自动检测 `rt.current_scope()` 挂靠清理钩子；显式传入已销毁 `!scope.is_alive()` 作用域时拒绝分配或立即回收，绝不污染存活计数；槽位自身持有 `@delta.EffectHandle?` 与 `@patch.PatchSubscription?`，确保手动提前 `remove_node`、重复调用 `bind_*` 覆盖旧绑定、或外层 `OwnerScope::dispose()` 任意路径均幂等释放全部 `@delta` 订阅，暴露本库 `RetainedDiagnostics`（含 `active_nodes`、`active_value_bindings`、`active_list_bindings` 及 `is_clean() -> Bool`）。
2. 在 `src/scene/` 实现完整的 `@delta` 响应式绑定与跨仓布局/文本塑形句柄接缝（遵循跨仓契约第 3.1、3.2、3.3 节）：
   - 单值响应式闭包绑定（统一接收可追踪读取闭包 `() -> T` 及可选 `scheduler? : &@core.Scheduler`，无缝兼容 `Atom`、`Computed` 与内联派生表达式）：支持绑定 `NodeVisual`、局部仿射变换 `Transform2D`、变换锚点 `Vec2`、未滚动父相布局盒 `Rect`、滚动偏移 `Vec2`、显隐 `visible : Bool` 与 `z_index : Int32`。
   - 动态子图层列表增量绑定 `bind_children_list(parent, children : @delta.RxList[SceneNodeId], scheduler? : &@core.Scheduler)`：通过 `RxList::on_change` 消费 `ListPatch`（`Splice`、`SetAt`、`Reorder`、`ReplaceAll`、`Clear`），以 `O(|Δ|)` 增量维护父子挂载与层叠顺序，绝不拆卸或重建未受影响的存活兄弟节点。
   - 跨仓布局与 `ShapedTextId` 退役释放唯一事实源：支持按 `SceneNodeId` 或跨仓 64 位 `user_tag : UInt64`（内部经 `SceneNodeId::from_u64` 严格校验代数，彻底拦截同帧槽位复用的过期 ABA 写入）批量/单点写入未滚动父相布局框 `rect`、内容溢出尺寸 `content_size`、首行基线 `first_baseline : Double?` 与 `shaped_text : ShapedTextId`；当存活节点的有效 `ShapedTextId` 被新句柄替换或节点卸载销毁时，确定性地将退役句柄推入退役队列并提供 `drain_retired_shaped_texts`（或回调释放）机制，确保只要节点存活就不丢失句柄、一旦替换或销毁零泄漏通知宿主。
3. 在 `src/scene/` 实现**双矩阵运动学分裂律（`W_self` vs `W_children`）**、帧锁存 `rendered_world_aabb` 与 `SpatialIndex` / `DamageTracker` 帧级增量同步：
   - 严格区分支配节点自身图元、自身 `ClipShape` 与自身命中的世界矩阵 `W_self(N) = W_children(parent(N)) * Translate(rect.x + origin.x, rect.y + origin.y) * local_transform * Translate(-origin.x, -origin.y)`，以及**仅作用于子节点**的世界矩阵 `W_children(N) = W_self(N) * Translate(-scroll.x, -scroll.y)`（确保滚动容器自身的背景、圆角边框、阴影与裁剪窗口绝不随子内容滚走）；提供 `local_to_world_point`、`world_to_local_point`（奇异安全）与支撑桌面操作系统 IME 候选窗/无障碍定位的 `local_to_world_rect(SceneNodeId, Rect) -> Rect?`。
   - **零幽灵像素帧锁存生命周期**：每个槽位锁存上一已提交帧的实际渲染世界包围盒 `rendered_world_aabb : Rect`（计入 `NodeVisual::local_ink_bounds` 描边/阴影外扩、经 `W_self` 变换并与祖先有效裁剪世界包围盒求交；隐藏节点或被完全裁切节点为空矩形）；同帧内多次属性修改或响应式刷清仅标记脏位而**绝不提前覆盖 `rendered_world_aabb`**；节点卸载时将其 `rendered_world_aabb` 推入卸载墓碑脏区队列。
   - 帧提交入口 `flush_frame(viewport? : Rect) -> Array[Rect]`：仅对脏子树按 `O(|Δ_scene|)` 级联重算世界矩阵与有效世界包围盒（内置矩阵重算节点计数器供单测直接断言 `O(|Δ_scene|)` 增量复杂度），同步增量更新内部 `SpatialIndex` 并向 `DamageTracker` 提交新旧包围盒迁移与墓碑脏区，锁存新一帧 `rendered_world_aabb` 后返回有界多矩形脏区域列表；同时对外提供只读场景节点几何/材质访问与空间查询委托接口，供下游并行的 `src/input/`（Q-05）与 `src/display_list/`（Q-06）零修改消费。
边界：只在 `src/scene/` 与 `docs/locus-scene-graph/` 新增和修改文件；不动根包 `src/moon.pkg` 与 `src/locus.mbt`（除非发现 `src/math/`、`src/primitive/`、`src/spatial/` 缺少极小纯只读访问器时可在不破坏任何既有接口与测试前提下最小补充并在设计决定中登记）。
验收约束：`bash scripts/ci.sh` 三后端零警告全绿；单测完整覆盖：1,000 节点树修改单个叶节点时矩阵重算计数严格等于该叶子树规模 `O(|Δ_scene|)`、滚动容器滚动时自身背景/裁剪框不动而子节点世界坐标与 IME `local_to_world_rect` 精确平移、同帧内连续多次移动+改阴影+卸载节点的旧渲染区 100% 进入脏矩形（零幽灵像素）、`RxList` `Splice`/`Reorder` 增量同步、`user_tag` ABA 过期代数拦截、`ShapedTextId` 替换与卸载退役队列精确排空，以及手动 `remove_node` 与外层 `OwnerScope::dispose()` 双路径下 `scene.diagnostics().is_clean() && rt.diagnostics().is_clean()`；完成后推送 `origin main`。
价值判断：遵循「各项共同约定」；A 类确定性契约；销毁泄漏、幽灵像素与全树重算退化容忍度均为 `0`；付费上限 `0 美元`。

### Q-05 正文

目标：
1. 在独立子包 `src/input/`（包路径 `fluxionlab/locus/input`，依赖 `fluxionlab/delta`、`src/math`、`src/primitive`、`src/spatial`、`src/scene`）实现精确几何指针命中测试引擎 `hit_test`：
   - 严格遵循双矩阵与裁剪门控顺序：先跳过 `visible == false` 或奇异不可逆变换节点，在节点 `W_self` 局部空间内校验自身 `ClipShape`（含四角独立 `RoundedRect` 切角裁剪与任意 `VectorPath` 裁剪——被容器圆角或裁剪框裁掉的滚出子节点绝对不可被误命中！），通过裁剪门控后再转入 `W_children`（叠加滚动偏移）按**逆绘制层叠序**（`z_index` 降序，同 `z_index` 按子列表逆序）递归或结合空间索引剪枝检测子节点。
   - 完整实现四种 `PointerEvents` 穿透语义（`Auto`、`None` 整棵子树穿透、`BoxNone` 容器自身背景透传但子节点可命中、`BoxOnly` 仅测自身不入子节点）与精确窄相图元轮廓判定（圆角矩形四角切角外透传、`VectorPath` `NonZero`/`EvenOdd` 填充与描边轮廓命中、描边外扩命中），返回命中目标节点、节点局部坐标 `local_pos : Vec2` 以及完整的根到目标祖先命中路径 `Array[HitTestEntry]`。
2. 在 `src/input/` 实现桌面与多点触控级有状态交互事件路由器 `PointerRouter`：
   - 完整事件模型：支持多指针并发追踪（`pointer_id : Int32`）、`MouseButton`（左/右/中/侧键/无按键）、`KeyModifiers`（`shift`/`ctrl`/`alt`/`meta`）、`click_count : Int32`（单击/双击/三击透传）、滚轮增量 `Wheel(delta_x, delta_y)` 以及事件类型 `PointerEventKind`（`Down`、`Move`、`Up`、`Wheel`、`Cancel`、`Enter`、`Leave`）。
   - **指针捕获（Pointer Capture）**：支持 `set_pointer_capture(pointer_id, node_id)` 与 `release_pointer_capture(pointer_id)`（及 `Up`/`Cancel` 后自动释放）；捕获生效期间，即使指针移出节点几何边界乃至裁剪区，后续 `Move`/`Up` 仍定向派发至捕获节点并实时按 `world_to_local_point` 换算局部坐标；若捕获节点在拖拽中途被 `remove_node` 或 `OwnerScope::dispose()` 卸载，自动发出 `Cancel` / 清理捕获状态并重算当前位置 Hover，绝不悬垂崩溃。
   - **基于最近公共祖先（LCA）的增量 Hover 差分与静止指针重判定**：为每个活跃指针维护当前悬停祖先链；当指针移动**或场景在静止指针下方发生动画位移、滚动、显隐切换、节点卸载**（提供 `sync_hover(SceneGraph)` / 帧同步钩子）时，计算新旧命中路径的 LCA，严格按自底向上顺序对旧链至 LCA 子级派发 `Leave`（不冒泡），按自顶向下顺序对 LCA 子级至新目标派发 `Enter`（不冒泡）。
   - **无环监听器表与冒泡路由**：支持在节点上按事件类别注册回调并挂靠 `@delta.OwnerScope`（作用域销毁或节点移除时自动清理监听器，零双向强引用环，暴露 `RouterDiagnostics::is_clean()`），对 `Down`/`Up`/`Move`/`Wheel` 执行目标与沿祖先链自底向上冒泡派发，并支持在任意层级调用 `stop_propagation()` 截断冒泡。
边界（并行 worktree 强隔离）：**只允许新建与修改 `src/input/` 及 `docs/locus-hit-test-and-input/`**；严禁修改 `src/math/`、`src/primitive/`、`src/spatial/`、`src/scene/`、`src/moon.pkg` 或仓库根级共享文件，确保与并行运行的 Q-06（`src/display_list/`）合并零冲突。
验收约束：`bash scripts/ci.sh` 三后端零警告全绿；单测完整覆盖：圆角滚动容器内滚出裁剪区或落在圆角切角外的子节点零误命中、`z_index` 负值/正值交错逆绘制序命中、`BoxNone` 浮层遮罩穿透与 `VectorPath` 中空圆环穿透、Pointer Capture 跨界拖拽与中途节点销毁自动清理、指针移动及静止指针下场景滚动/节点移走的 LCA `Enter`/`Leave` 精确序列、`stop_propagation` 冒泡截断，以及 `OwnerScope::dispose()` 后 `router.diagnostics().is_clean() && rt.diagnostics().is_clean()`；完成 PR+CI 合入 `main` 并在 `origin/main` 干净克隆核验通过。
价值判断：遵循「各项共同约定」；A 类确定性契约；裁剪漏判、Hover 状态撕裂与监听器残留容忍度均为 `0`；付费上限 `0 美元`。

### Q-06 正文

目标：
1. 在独立子包 `src/display_list/`（包路径 `fluxionlab/locus/display_list`，依赖 `src/math`、`src/primitive`、`src/spatial`、`src/scene`）实现按脏区域裁剪的平台无关 2D 渲染状态栈指令流构建器：
   - 定义完备的状态栈与绘制指令代数 `RenderOp`：包含变换栈（`PushTransform(Transform2D)` / `PopTransform`）、任意形状裁剪栈（`PushClipRect(Rect)` / `PushClipRoundedRect(RoundedRect)` / `PushClipPath(VectorPath)` / `PopClip`）、群组不透明度离屏合成层栈（`PushOpacityLayer(opacity : Double, bounds : Rect)` / `PopOpacityLayer`），以及核心图元绘制指令（矩形/四角圆角矩形填充与描边、内外 `BoxShadow`、矢量路径填充与描边、携带外部 `ShapedTextId` 与基线偏移的文本绘制、携带 `ImageId` 与源/目标矩形的图像绘制），并支持可选的高分屏累积边缘像素对齐开关。
   - **脏区域子树剪枝与静态帧零开销**：构建器接收 `SceneGraph` 与当前帧 `damage_rects : Array[Rect]`；当 `damage_rects` 为空（静态帧）时**立即 `O(1)` 返回 0 条绘制指令**；当存在局部脏矩形时，利用节点与子树的有效世界包围盒剪枝跳过与所有脏矩形均不相交的无关子树（暴露遍历访问节点计数供测试断言剪枝生效），对相交节点严格按正向绘制层叠序（`z_index` 升序，同 `z_index` 按子列表序）输出，且保证在任何裁剪/隐藏早退分支下 `Push*` 与 `Pop*` 状态栈 100% 严格配对平衡。
   - **大坐标 `Double` 精度保护**：所有矩阵复合与坐标换算在 MoonBit 侧全程保持 `Double`（`f64`）精度，满足千万像素虚拟滚动与无限画布平移缩放无亚像素抖动要求。
2. 在 `src/display_list/` 实现跨仓契约第 3.4 节规定的**双模输出与 8 字节自然对齐小端扁平二进制编解码协议**：
   - 结构化零序列化读取模式（服务 `--target js` / `wasm-gc` Web `facet` 画布宿主）：`DisplayFrame` 直接暴露只读 `damage_rects` 与结构化 `Array[RenderOp]` 访问，零字节拷贝。
   - 扁平二进制批量序列化模式（服务 `--target native` Desktop / Mobile 单帧单次跨 C-FFI 提交）：
     - 设计 **24 字节（8 字节对齐）固定小端帧头**（含魔数 `magic`、协议版本号 `version : Int32`、`damage_count : Int32`、`command_count : Int32`、总字节长 `byte_length : Int32`、标志位 `flags : Int32`），紧跟 `damage_count` 个 32 字节（`4 × Double`）脏矩形记录与连续指令记录流。
     - **8 字节自然对齐铁律**：帧头与**每一条**二进制指令记录的总字节长度均必须为 8 字节的整数倍（`sizeof % 8 == 0`），显式插入填充字节，确保所有 `Double`（IEEE-754 `f64`）与 64 位字段在缓冲内的字节偏移量均满足 `offset % 8 == 0`（ARM64 / x86_64 C 结构体直读零未对齐陷阱）；提供可复用的编码器缓冲（`Encoder` / scratch buffer）避免每帧重复分配大数组。
     - 配套实现完整的确定性二进制解码器 `decode_frame(Bytes) -> Result[DisplayFrame, WireError]`，对魔数错误、版本不兼容、长度截断、8 字节未对齐、非法枚举标签或状态栈失衡返回明确类型安全错误，绝不越界崩溃。
边界（并行 worktree 强隔离）：**只允许新建与修改 `src/display_list/` 及 `docs/locus-display-list-and-wire/`**；严禁修改 `src/math/`、`src/primitive/`、`src/spatial/`、`src/scene/`、`src/moon.pkg` 或仓库根级共享文件，确保与并行运行的 Q-05（`src/input/`）合并零冲突。
验收约束：`bash scripts/ci.sh` 三后端零警告全绿；单测完整覆盖：静态帧 `0` 指令输出、大型场景局部单点脏区剪枝跳过无关子树且状态栈 `Push`/`Pop` 严格平衡、覆盖全部 `RenderOp` 变体（圆角/多层阴影/贝塞尔路径/离屏透明层/`ShapedTextId`/图像/渐变）的二进制编码→解码 100% 无损往返等价断言、每条指令记录偏移量 `offset % 8 == 0` 字节级校验、损坏/截断字节流安全报错返回；完成 PR+CI 合入 `main` 并在 `origin/main` 干净克隆核验通过。
价值判断：遵循「各项共同约定」；A 类确定性契约；状态栈失衡、字节未对齐与编解码往返精度损失容忍度均为 `0`；付费上限 `0 美元`。

### Q-07 正文

目标：
1. 在根包 `src/`（包路径 `fluxionlab/locus`）构建统一、正交、人体工学极佳的顶层公开门面（Facade）：
   - 通过 `pub using` 与精选顶层便捷入口聚合重导出 `math`、`primitive`、`spatial`、`scene`、`input`、`display_list` 六大子包的公开核心类型、代数枚举、构造器与帧管线函数，使下游 L3 宿主（Web `fluxionlab/facet`、Desktop `macOS + Windows`、Mobile `fluxionlab/basis`）仅需导入 `fluxionlab/locus`（`@locus`）即可一站式完成场景建树、`@delta` 响应式闭包/`RxList` 绑定、跨仓布局帧与 `ShapedTextId` 同步、IME 窗口几何查询、帧脏区刷清、显示列表生成/二进制编码及指针事件路由。
   - 更新 `README.mbt.md`，编写覆盖响应式场景构建、滚动裁剪容器、脏区显示列表生成与几何命中路由的可执行文档示例（`mbt check` doctest 纳入 `bash scripts/ci.sh` 全目标门禁）。
2. 在 `src/` 建立跨三大 L3 宿主场景的端到端集成验收与 Perceus 零泄漏压力门禁测试套件（`src/*_test.mbt`）：
   - **链路 1 — Desktop 120Hz VSync 全屏控件场景帧循环端到端测试**：结合 `@delta.QueueScheduler`、派生 `Computed` 悬停/激活材质、`RxList` 动态子项列表（`Splice`/`Reorder`）、模拟 `@layout` 64 位 `user_tag` 增量布局帧（含同帧槽位销毁复用的过期代数 ABA 拦截验证与 `ShapedTextId` 替换/卸载退役排空验证）、IME 光标 `local_to_world_rect` 查询、4K 视口（`3840 × 2160`）下左上角 `2 × 18` 闪烁光标与右下角 `16 × 16` 状态点双微脏区不退化验证、脏区裁剪 `DisplayFrame` 8 字节对齐二进制编解码往返，以及 `PointerRouter` 拖拽捕获/LCA Hover/冒泡全链路闭环。
   - **链路 2 — Web & Mobile 嵌入式自由矢量画布（`<LocusSurface>` / `<LocusView>`）测试**：验证 `1e7 px` 超大世界坐标平移缩放无精度抖动、多层嵌套四角圆角裁剪组与 `NonZero`/`EvenOdd` 贝塞尔矢量路径渲染及命中、带大模糊半径阴影节点高速位移/隐藏/卸载零幽灵像素残影，以及静止指针下方节点动画移走后的 `sync_hover` 自动 `Leave`/`Enter` 派生。
   - **Perceus 零泄漏三后端压力验证**：循环执行不少于 `2,000` 轮随机动态 `OwnerScope` 创建、深层场景节点增删重排、响应式闭包重绑、`RxList` 批量 Patch、`ShapedTextId` 轮换、指针事件监听与拖拽捕获中途卸载及 `OwnerScope::dispose()`，在 `native`、`js`、`wasm-gc` 三后端（含 `--release` 优化构建）下严格断言最终 `scene.diagnostics().is_clean()`、`router.diagnostics().is_clean()` 与 `rt.diagnostics().is_clean()` 全部归零。
边界：允许修改根包 `src/`、`README.mbt.md` 及为门面重导出一致性对各子包做必要的最小可见性/辅助方法微调（不得破坏各子包单向无环 DAG 与既有全部单测）；严禁引入任何宿主平台 FFI 或修改 `.deps/delta`。
验收约束：`bash scripts/ci.sh` 以及 `moon test --target native --release ./src/...`、`moon test --target js --release ./src/...`、`moon test --target wasm-gc --release ./src/...` 全部零警告 100% 通过；`src/pkg.generated.mbti` 顶层公开接口清晰正交、无内部私有槽位结构泄漏；完成后推送 `origin main`。
价值判断：遵循「各项共同约定」；A 类确定性契约；存活诊断残留、跨层接缝偏移与三后端编译警告容忍度均为 `0`；付费上限 `0 美元`。
