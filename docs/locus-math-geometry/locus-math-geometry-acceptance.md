# locus-math-geometry 验收记录

## 未闭合缺陷

无（首次立项评审刚通过，尚未进入第 1 圈实现）。

## 根因与范围

无（尚无实现缺陷卡片）。

## 下一步要达成的结果

**目标步**：`M-01 / Step 1`（里程碑 `M-01` 竖切实现，对应 `REQ-01`–`REQ-05` 及风险 `R-03` 退休）。

### 要成立的不变量与完成条件

1. **包边界与纯净性（`REQ-01`）**：
   - 新建独立子包 `src/math/`（包路径 `fluxionlab/locus/math`），`src/math/moon.pkg` 零内部包依赖、零 `fluxionlab/delta` 依赖，100% 纯 MoonBit（无 `extern "js"` 与平台专有 `extern "C"`）。
   - 全仓库改动仅限于 `src/math/` 与 `docs/locus-math-geometry/`，不动根包 `src/moon.pkg`、`src/locus.mbt` 及只读上游 `.deps/delta`。
2. **代数句柄与防 ABA 槽位池（`REQ-02`、`REQ-03`）**：
   - `SceneNodeId` 为 `#valtype` 并派生 `Eq`、`Hash`、`Debug`，私有化 `(index, gen)` 字段，公开接口 `src/math/pkg.generated.mbti` 严禁暴露裸 `(Int32, Int32) -> SceneNodeId` 构造器；支持 `none()`（`gen == 0`）、`is_valid()`、`is_none()`、`index()`、`gen()` 与 `to_u64()` / `from_u64(UInt64)` 无损往返（高 32 位 `gen` + 低 32 位 `index`；`gen <= 0 || index < 0` 解包规范化为 `none()`）。
   - `GenArena[T]` 支持 `new`、`alloc`、`alloc_with`、`get`、`set`、`update`、`remove`、`contains`、`active_count`、`is_empty`、`capacity`、`clear`、`each`、`ids`；释放槽位与 `clear()` 均递增代数且永不发出 `gen == 0`；过期句柄、空哨兵与越界句柄读写一律返回 `None` / `false`；`alloc_with` 回调重入安全。
3. **零 `NaN` 几何与色彩原语（`REQ-04`）**：
   - 交付 `Vec2`、`Size`、`Edges`、`Color` 及相应公开访问与运算；所有带 `Eq` 结构在构造与运算边界杜绝 `NaN`/`±Infinity` 污染并规范化 `-0.0`；`Color` 支持直通/预乘 Alpha 换算、`RGBA8` 全量 `0..=255` 往返、不透明度因子叠乘与透明/不透明判定。
4. **空安全 `Rect` 与高分屏累积边缘对齐（`REQ-05`）**：
   - 非正宽高或非有限输入（含 `x + width` / `y + height` 溢出非有限）统一规范化为空矩形 `(0.0, 0.0, 0.0, 0.0)`；`union` 以空矩形为严格单位元（负坐标完整保真，不拉向 `(0.0, 0.0)`）；`contains_point` 遵循半开区间 `[x, x + width) × [y, y + height)`（空矩形恒 `false`）；提供 `intersection`、`intersects`、`contains_rect`、`translate`、`inflate`、`outset(Edges)`、`inset(Edges)` 及 `min_x`/`min_y`/`max_x`/`max_y`/`origin`/`size`/`center`/`area`/`perimeter`。
   - `snap_to_pixel_grid(scale_factor)` 按绝对左/上/右/下四边独立舍入再反推宽高；相邻 `50.5px` 兄弟节点在 `1x`、`2x`（及常见倍率如 `1.5x`）下共享边严格闭合零裂缝且三后端一致；空矩形与非法 `scale_factor` 安全处理。
5. **风险 `R-03` 实测退休与提交同步**：
   - 在 `native`、`js`、`wasm-gc` 三后端实测 `#valtype` 与 `#derive(Eq, Hash, Debug)` 对多 `Double` 字段结构体的编译支持边界并记录实测证据至 `docs/locus-math-geometry/evidence/cycle-1/`（若按 `R-03` 分支调整大结构体是否标注 `#valtype`，需留存实测报错证据并同步记录）。
   - 通过 `bash scripts/update-mbti.sh` 生成并跟踪 `src/math/pkg.generated.mbti`，`bash scripts/ci.sh` 在三后端零警告全绿，检查点提交并推送至 `origin main`，在 `M-01` 全部条件满足时标 `待审`。

### 下一圈（Cycle 1）可二元判定的预期与预计投入

1. **推进预期 1（竖切交付与 `R-03` 退休）**：`src/math/` 包含 `moon.pkg`、`handle.mbt`、`primitives.mbt`、`rect.mbt`、对应黑盒测试及 `pkg.generated.mbti`，`R-03` 三后端实测结果有落盘证据（`evidence/cycle-1/`），且 `M-01` 覆盖的 `REQ-01`–`REQ-05` 正负向测试全部通过、`M-01` 标为 `待审`。
2. **门禁预期 2（三后端零警告与边界纯净）**：在最后一次提交的干净克隆上运行 `DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh` 在 `native` / `js` / `wasm-gc` 三后端 100% 通过、零警告、`.mbti` 零漂移且 `src/math/pkg.generated.mbti` 无裸 `(Int32, Int32) -> SceneNodeId` 构造器；`git diff fcd0d6e..HEAD --name-only` 仅包含 `src/math/` 与 `docs/locus-math-geometry/` 且已推送 `origin main`。
3. **预计投入**：工作者墙钟 `3–6 min`，验收者墙钟 `1–3 min`（总计约 `4–9 min`，对应计划 `M-01` 1 圈）。

## 门禁

- **当前应红（待建）**：`src/math/` 子包及 `REQ-01`–`REQ-05` 对应黑盒测试尚不存在。
- **本步完成应绿**：
  - `export PATH="$HOME/.moon/bin:/Users/draco/.nvm/versions/node/v26.13.0/bin:$PATH" && DELTA_DIR=/Users/draco/Work/fluxionlab/delta bash scripts/ci.sh`（于最后提交的干净克隆，`native` / `js` / `wasm-gc` 三后端零警告全绿）
  - `git diff fcd0d6e..HEAD --name-only` 仅含 `src/math/` 与 `docs/locus-math-geometry/`
  - `src/math/pkg.generated.mbti` 无裸 `(Int32, Int32) -> SceneNodeId` 构造器
  - `git rev-parse HEAD` 与 `origin/main` 同步
- **不得退化**：根包 `src/` 既有测试保持通过；只读上游 `.deps/delta` 零改动。

## 工作者提案

- **本步做了什么**（检查点提交：`872624f36c20ed708d54d3bd3cb6155ff2e5b642`）：
  1. 新建零内部依赖纯 MoonBit 子包 `src/math/`（`fluxionlab/locus/math`），`src/math/moon.pkg` 仅导入 `"moonbitlang/core/math" @core_math`（测试仅导入 `"moonbitlang/core/double"`），零 `extern`、零改动根包及 `.deps/delta`（`REQ-01`）。
  2. 实现 `src/math/handle.mbt`：`#valtype` + `#derive(Eq, Hash, Debug)` 私有字段 `SceneNodeId`（无裸 `(Int32, Int32)` 构造器，含 `none` / `is_valid` / `is_none` / `index` / `gen` / `to_u64` / `from_u64` 非法值归零）与无环槽位池 `GenArena[T]`（`new` / `alloc` / `alloc_with` 重入安全 / `get` / `set` / `update` 重入安全 / `remove` / `contains` / `active_count` / `is_empty` / `capacity` / `clear` 递增代数防 ABA 且无重复入队 / `each` / `ids`，`gen` 永不为 `0`）（`REQ-02`、`REQ-03`）。
  3. 实现 `src/math/primitives.mbt`：`#valtype` + `#derive(Eq, Hash, Debug)` 私有字段 `Vec2`（采用 `@core_math.hypot` 防大坐标平方溢出，对应 `L-01`，附 `Add`/`Sub`/`Neg` 与同名方法）、`Size`、`Edges`（支持有符号有限值与 `clamp_non_negative()`，对应 `L-01`）与 `Color`（直通 Alpha 归一化、`RGBA8` 全量无损往返、锁定 `0xRRGGBBAA` 字节序对应 `L-02`、`multiply_opacity` 及除零/超限安全预乘换算），全构造与运算边界净化 `NaN`/`±Inf`/`-0.0`（`REQ-04`）。
  4. 实现 `src/math/rect.mbt`：`#valtype` + `#derive(Eq, Hash, Debug)` 空安全 `Rect`（非正宽高或非有限/溢出归约为空矩形 `(0,0,0,0)`、`union` 严格空单位元保真负坐标、半开 `contains_point` / `intersection` / `intersects` / `contains_rect` / `translate` / `inflate` / `outset` / `inset` / 访问器，以及累积四边独立舍入的 `snap_to_pixel_grid(scale_factor)` 消除 `1x`/`2x`/`1.5x` 相邻兄弟裂缝）（`REQ-05`）。
  5. 编写黑盒单测 `src/math/handle_test.mbt`、`src/math/primitives_test.mbt`、`src/math/rect_test.mbt` 与白盒回绕单测 `src/math/handle_wbtest.mbt`；运行三后端 `R-03` 探针证实 `#valtype` + `#derive(Eq, Hash, Debug)` 在 `native`/`js`/`wasm-gc` 下完全支持 2/4/6/8/12 个 `Double` 结构体（含嵌套 `#valtype`）；通过 `bash scripts/update-mbti.sh` 生成并提交 `src/math/pkg.generated.mbti`；运行 `bash scripts/ci.sh` 三后端 17/17 全部通过、零警告；已将 `M-01` 标为 `待审`。
- **实际投入**：活动墙钟约 `5 min`（用量：无），落在预期 `3–6 min` 区间内。
- **对照预期的完成情况**：
  1. 推进预期 1（竖切交付与 `R-03` 退休）：全部实现、正负向单测、`R-03` 三后端探针证据（`docs/locus-math-geometry/evidence/cycle-1/r03-valtype-probe.txt`）与 `pkg.generated.mbti` 已完成，`M-01` 已标 `待审`，待验收者独立核验。
  2. 门禁预期 2（三后端零警告与边界纯净）：本地 `bash scripts/ci.sh` 三后端 17/17 零警告全绿（`docs/locus-math-geometry/evidence/cycle-1/ci.txt`），包边界与 `.mbti` 无裸构造器检查通过（`docs/locus-math-geometry/evidence/cycle-1/boundary-and-mbti-check.txt`），已提交并推送 `origin main`，待验收者在干净克隆上复验。
- **进度量的本步值及来源**：建议由验收者独立复验后推进 `requirements_verified` 自 `0` 至 `5`（覆盖 `REQ-01`–`REQ-05`），来源：`docs/locus-math-geometry/evidence/cycle-1/{ci,r03-valtype-probe,boundary-and-mbti-check}.txt`。
- **下一步提案及理由**：若 `M-01` 验收通过并退休 `R-03`，进入 `M-02 / Step 1`：在 `src/math/` 实现 `CornerRadii`/`RoundedRect`（CSS Backgrounds-3 `effective_radii`、四分之一椭圆切角精确命中、同心 `outset`/`inset`）与 `Transform2D`（全部变换、复合、`around_origin`、平移快路径、奇异安全 `inverse`、`1e7 px` 大坐标精度与空安全 AABB 变换），并补充下游 Q-02/Q-03/Q-04 黑盒消费测试以退休 `R-04`（`REQ-06`–`REQ-08`）。
- **复评或换量提案**：无需复评，无需换量（`R-03` 证实三后端完全支持 `#valtype`，无需修订 `D-03`；估算 `C = 2` 保持可信）。
- **向主 agent 提过的问题及得到的回答**：无（Task、设计与项目规则均已明确覆盖本步全部接口与边界）。
