# 节奏校准与轻量玩法 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 按 2026-12-21 已评审通过的需求规格，实现成长节奏校准（属性门槛前置、复读课每日 1 次、学费 / 岗位门槛 / 家园费用重定、旧档不回退不补偿）与轻量玩法（岗位熟练度星级、今日潮汐、每日委托、周常目标），并同步文档与测试。

**Architecture:** 全部新规则落在纯 Swift Domain 层：新增 `TodayTide`（8 条今日潮汐）、`QuestCatalog`（每日委托 / 周常目标目录）、`GameRules+Quests`（委托与周常进度 / 领取），扩展 `GameState` 的 `daily` / `weekly` / `jobCounts`（全部 `decodeIfPresent` 默认补齐，`schemaVersion` 保持 1）；`GameStore` 只做意图转发与红点综合，SwiftUI 仅展示状态与禁用态。按 doc-first 先更新 `docs/data-model.md` 与 `docs/architecture.md`，再按 TDD 逐模块实现并提交。

**Tech Stack:** Swift 5 / SwiftUI / SpriteKit / AVFoundation / XCTest；无第三方依赖。Xcode 27.3，部署目标 iOS 27.0，模拟器 `iPhone 18 Pro`（iOS 27.2）。命令均在仓库根目录 `/Users/stephenzhuang/workspace/qoderWorkspace/VirtualPet` 执行：

- 编译：`xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build`
- 单元测试：`xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests`
- 定向单元测试：追加 `-only-testing:VirtualPetTests/<类名>`（可多个），禁止运行 UI 测试。

---

## File Structure

### 新建文件

| 文件 | 职责 |
|------|------|
| `VirtualPet/VirtualPet/Domain/TodayTide.swift` | `TodayTide` 枚举（8 条潮汐，声明顺序即轮换顺序）、`displayText`、`repeatableAttribute`、`tide(for:calendar:)` |
| `VirtualPet/VirtualPet/Domain/QuestCatalog.swift` | `QuestAction`、`DailyCommissionDefinition` / `DailyCommissionCatalog`（6 条委托池 + 按本地日期确定性选 2 条）、`WeeklyGoalDefinition` / `WeeklyGoalCatalog`（3 条周常） |
| `VirtualPet/VirtualPet/Domain/GameRules+Quests.swift` | 委托 / 周常进度累计、领取校验与发放、`canClaimCommission` / `hasClaimableCommission` / `canClaimWeeklyGoal` / `hasClaimableWeeklyGoal` / `hasClaimableTask` |
| `VirtualPet/VirtualPetTests/TodayTideTests.swift` | 潮汐顺序与文案、按本地日期轮换、`dayNumber` / `weekKey`、照料潮 / 冒险潮结算、潮汐不作用项（6 用例） |
| `VirtualPet/VirtualPetTests/CoursePacingTests.swift` | 学费优惠潮、复读课每日 1 次、复读潮翻倍、按完成日期判定、属性满级优先（6 用例） |
| `VirtualPet/VirtualPetTests/JobProficiencyTests.swift` | 星级与文案、按完成前次数计星、取整、与潮汐 / 家园叠乘顺序、升星事件（6 用例） |
| `VirtualPet/VirtualPetTests/QuestTests.swift` | 委托 / 周常目录与选取、刷新与旧档补齐、进度累计与封顶、领取校验与事件、刷新钩子、不受潮汐 / 家园影响、红点综合（9 用例） |

### 修改文件

| 文件 | 改动 |
|------|------|
| `docs/data-model.md` | 数据模型、事件、刷新规则、4.5 / 4.6 / 4.8 / 4.9 / 4.10 / 4.14 更新，新增 4.15，5.3 / 7 兼容说明（Task 1） |
| `docs/architecture.md` | 标题 / 状态 / 范围、分层表、GameStore 接口、2.6 红点、Domain / UI 文件表、5 音频映射（Task 1）；测试表与计数、6 偏差表（Task 10） |
| `AGENTS.md`、`.qoder/rules/00-project-overview.md` | 项目状态与测试数量回写（Task 10） |
| `VirtualPet/VirtualPet/Domain/CourseCatalog.swift` | 门槛与学费重定（Task 2） |
| `VirtualPet/VirtualPet/Domain/JobCatalog.swift` | `deep_sea_captain` 智力门槛 56 → 84（Task 2） |
| `VirtualPet/VirtualPet/Domain/HomeCatalog.swift` | Lv3 / Lv4 / Lv5 升级费用 1000 / 3000 / 15000（Task 2） |
| `VirtualPet/VirtualPet/Domain/GameRules+Progress.swift` | `dayNumber` / `weekKey`、`refreshDailyIfNeeded` / `refreshWeeklyIfNeeded`、`evaluateProgress`、`breedNextGeneration` 清 `jobCounts`、`recordProgressEvents` 新事件（Task 3/4/6/8） |
| `VirtualPet/VirtualPet/Domain/GameStateModels.swift` | `DailyState` 扩 4 字段、新增 `WeeklyState`（Task 4） |
| `VirtualPet/VirtualPet/Domain/GameState.swift` | 新增 `weekly`、`jobCounts` 字段与默认解码 / 初始化（Task 4） |
| `VirtualPet/VirtualPet/Domain/GameRules+Activities.swift` | `canStartCourse` 新签名与校验、`startCourse` 折后学费与每日限次、`tuition` / `hasStudiedRepeatableToday`、`jobStars` / `jobStarText`（Task 5/6） |
| `VirtualPet/VirtualPet/Domain/GameRules+Actions.swift` | `GameRuleError.alreadyStudiedToday`、照料潮成长值、委托进度钩子（Task 5/7/8） |
| `VirtualPet/VirtualPet/Domain/GameRules+Time.swift` | 打工 / 学习 / 冒险完成结算：熟练度、潮汐、复读潮、委托与周常进度（Task 5/6/7/8） |
| `VirtualPet/VirtualPet/Domain/GameEvents.swift` | 新增 `.jobStarUp` / `.commissionClaimed` / `.weeklyGoalClaimed` 与 toast / 音效映射（Task 6/8） |
| `VirtualPet/VirtualPet/Store/GameStore.swift` | `canStartCourse` 传 `clock.now`、`todayTide` / `payableTuition` / `hasStudiedToday`、委托与周常查询及意图、红点综合（Task 5/9） |
| `VirtualPet/VirtualPet/Features/Growth/GrowthView.swift` | 岗位熟练度行、课程折后学费与每日 1 次上限 /「今日已上」（Task 5/6） |
| `VirtualPet/VirtualPet/Features/Pet/PetHomeView.swift` | HUD 一行今日潮汐小字（Task 5） |
| `VirtualPet/VirtualPet/Features/Tasks/TasksView.swift` | 抽取 `questCard`，新增「今日委托」「本周目标」两节（Task 9） |
| `VirtualPet/VirtualPetTests/TestSupport.swift` | 新增 `TideDates`（Task 3） |
| `VirtualPet/VirtualPetTests/ActivityCatalogTests.swift` | 数值断言更新（Task 2） |
| `VirtualPet/VirtualPetTests/GameRulesActivitiesTests.swift` | 数值 / 门槛断言更新（Task 2）；`canStartCourse` 调用加 `at: start`（Task 5） |
| `VirtualPet/VirtualPetTests/GameRulesActionsM2Tests.swift` | `testOnboardingChainFullFlow` 金额更新（Task 2） |
| `VirtualPet/VirtualPetTests/GameStateTests.swift` | 新字段默认值、旧档解码、往返编码（Task 4） |
| `VirtualPet/VirtualPetTests/GameRulesProgressTests.swift` | 生蛋保留 daily / weekly、清 jobCounts（Task 4） |
| `VirtualPet/VirtualPetTests/GameStoreEventsTests.swift` | 委托 / 周常领取事件与红点（Task 9） |

不修改：`RootView.swift`（`tabBadgeTabs` 已读 `store.hasClaimableTaskReward`）、`GameTabBar.swift`（已有 `badgeTabs` 与 `TabBadgeDot`）、`TaskCatalog.swift`、`CourseDefinition.tuitionText`（保留，无引用）。

---

### Task 1: 文档先行（数据模型与架构现状更新）

**Files:**
- Modify: `docs/data-model.md`
- Modify: `docs/architecture.md`

本任务只改文档，不写代码、不跑测试。

- [ ] **Step 1: 更新 `docs/data-model.md`**

按下列逐项修改（每项均以当前文件原文定位）：

1. 标题（第 1 行）改为：
```markdown
# 丸子龟（VirtualPet）数据模型与规则实现事实源（M1–M4 + 节奏校准与轻量玩法）
```
2. 第 3 行状态行末尾（`本文件记录当前代码的实际实现，以实际代码为准`）追加：
```markdown
；节奏校准与轻量玩法（岗位熟练度 / 今日潮汐 / 每日委托 / 周常目标 / 复读课每日限次）已实现（2026-12-21）
```
3. §1.1 持久化数据项表：在 `| \`daily.taskClaimed\` | \`[String]\` | \`[]\` | 缺失回退 \`[]\` |` 行后插入：
```markdown
| `daily.repeatableDone` | `[String]` | `[]` | 缺失回退 `[]`；今日已报名的可重复课程 ID（每门每本地自然日限 1 次，按报名时刻计入当日次数） |
| `daily.commissionIDs` | `[String]` | 建档时刻当日确定性选出的 2 条委托 ID | 缺失回退 `[]`；`refreshDailyIfNeeded` 跨日重置或同日为空时按当日日期补齐（见 3.4） |
| `daily.commissionProgress` | `[String: Int]` | `[:]` | 缺失回退 `[:]`；解码丢弃 `value <= 0` 的条目 |
| `daily.commissionClaimed` | `[String]` | `[]` | 缺失回退 `[]` |
| `weekly.weekKey` | `String` | 建档时刻所在本地日历周的周一 `yyyy-MM-dd` | 缺失回退 `""`；与本地本周周一不一致时重置（见 3.4） |
| `weekly.progress` | `[String: Int]` | `[:]` | 缺失回退 `[:]`；解码丢弃 `value <= 0` 的条目 |
| `weekly.claimed` | `[String]` | `[]` | 缺失回退 `[]` |
```
在 `| \`completedCourses\` | ...` 行后插入：
```markdown
| `jobCounts` | `[String: Int]` | `[:]` | 缺失回退 `[:]`；解码丢弃 `value <= 0` 的条目；各岗位累计完成次数（星级由次数推导，每 5 次升 1 星、5 星封顶；生蛋随 `counters` 清空） |
```
4. §1.2 状态子结构：把原有 `- \`DailyState\`：...` 单条替换为：
```markdown
- `DailyState`：`date: String`、`taskProgress: [String: Int]`、`taskClaimed: [String]`、`repeatableDone: [String]`、`commissionIDs: [String]`、`commissionProgress: [String: Int]`、`commissionClaimed: [String]`；整块缺失回退 `DailyState()`（各字段默认 `""` / `[:]` / `[]`）；`taskProgress` 与 `commissionProgress` 解码丢弃 `value <= 0` 的条目。
- `WeeklyState`：`weekKey: String`、`progress: [String: Int]`、`claimed: [String]`；缺失字段回退 `""` / `[:]`（丢弃 `<= 0`） / `[]`；整块缺失回退 `WeeklyState()`。
```
5. §2.4 事件：在 `.dailyTaskClaimed(taskID: String)` 后新增三行：
```markdown
  - `.jobStarUp(jobID: String, stars: Int)`
  - `.commissionClaimed(commissionID: String)`
  - `.weeklyGoalClaimed(goalID: String)`
```
将 `toastText` 说明行改为：
```markdown
- `GameEvent.toastText` 为中文提示文案（Domain 内提供，UI 直接展示）。岗位升星 toast「「<岗位名>」升到 <星> 星」且 `soundEffect == nil`；每日委托 / 周常目标领取 toast「领取「<名称>」奖励」且 `.claim`。
```
在 `recordProgressEvents` 对比生成事件列表（`dailyClaimed` 等）中追加「岗位升星、每日委托领取、周常目标领取」三项。
6. §3.4 整节（`### 3.4 日常任务刷新` 到 `---` 前）替换为：
```markdown
### 3.4 日常任务 / 每日委托 / 可重复课 / 周常刷新

- 日期与周键：`dayKey(for:calendar:)` 为本地日期 `yyyy-MM-dd`；`dayNumber(for:calendar:)` 为本地日历日起自 1970-01-01 的天数（用于潮汐与每日委托选取）；`weekKey(for:calendar:)` 为本地日历周周一日期键（周一为一周起点，不依赖 `calendar.firstWeekday`）。
- `GameRules.refreshDailyIfNeeded(_ state: inout GameState, at date: Date, calendar: Calendar = .current)`：本地日期键与 `state.daily.date` 不同 → `state.daily = DailyState(date: 今天, commissionIDs: DailyCommissionCatalog.commissionIDs(for: date, calendar: calendar))`（清空日常任务、每日委托进度、复读课当日次数与领取标记并写入当日委托）；同日但 `state.daily.commissionIDs.isEmpty`（旧档缺失字段）→ 仅补齐 `commissionIDs`，不动其余当日字段。
- `GameRules.refreshWeeklyIfNeeded(_ state: inout GameState, at date: Date, calendar: Calendar = .current)`：`weekKey` 与 `state.weekly.weekKey` 不同 → `state.weekly = WeeklyState(weekKey: 本周周一键)`。
- 调用点：`evaluateProgress` 开头先 `refreshDailyIfNeeded` 再 `refreshWeeklyIfNeeded`（读档结算、每次时间推进结束、每次意图、tick）；活动完成累计日常 / 委托 / 周常进度前按**事件时刻**刷新（避免跨天 / 跨周结算计入前一天 / 上一周）；`startCourse` 在门槛校验后按报名时刻刷新；`claimCommission` / `claimWeeklyGoal` 先按领取时刻刷新。
- 初始建档时 `daily.date`、`daily.commissionIDs`（建档时刻当日 2 条委托）与 `weekly.weekKey` 均按建档时刻初始化。
```
7. §4.1：`makeInitialState` 行追加 `daily.commissionIDs`、`weekly.weekKey`、`jobCounts = [:]` 初始化说明；结算行（`completedCourses = []` 所在行）在 `completedCourses = []` 后加 `jobCounts = [:]`；保留行把 `daily` 改为 `daily（含当日日常 / 每日委托进度与复读课当日次数）` 并追加 `weekly（当周进度沿用不重置）`。
8. §4.2 动作表：`feed`、`bath`、`play` 三行的效果列末尾各追加 `；每日委托（喂食 / 洗澡 / 玩耍动作）进度 +1`（动作名对应）。成长值说明行改为：
```markdown
- 成长值固定：打招呼 +2、唤醒 +3（不受潮汐与 Lv4 影响）；喂食 / 洗澡 +10、玩耍 +5（今日潮汐为照料潮时喂食 / 洗澡 +20、玩耍 +10，见 4.15）。
```
9. §4.5 打工：完成结算段落重写为：
```markdown
- 完成结算（`advance` 到达结束时刻，按完成时刻本地日期判定今日潮汐）：
  - 岗位熟练度：`jobStars(count:) = min(5, max(0, count) / 5)`（每累计完成 5 次升 1 星，5 星封顶；0 星无加成），`jobStarText(count:)` 输出如 `★☆☆☆☆ 5/10` / `★★★★★ 25/25`；本次完成按结算前 `jobCounts[job.id] ?? 0` 推导星级计贝壳，完成后 `jobCounts[job.id] = 完成前次数 + 1`；
  - 贝壳收益：`基础 × (1 + 0.05 × 星级)` → 取整 → 今日潮汐 `.workShells` 时再 ×1.3 → 取整 → `homeLevel >= 5` 时再 ×1.15 → 取整（逐步向下取整；0 星跳过星级步骤）；
  - 成长值：`基础` → 今日潮汐 `.workGrowth` 时再 ×1.5 → 取整 → `homeLevel >= 4` 时再 ×1.2 → 取整；
  - 扣除完成消耗（精力 / 饱食 / 清洁 / 心情，`max(0, ...)`，不受家园减免）；
  - `currency += 贝壳`、`growthXp += 成长值`、`counters.work += 1`、`jobCounts[job.id] += 1`、`codex.jobs` 点亮岗位 ID、日常 `work_once` 进度 +1（封顶 1）、每日委托（打工动作）与周常 `weekly_work` 进度 +1；
  - 新手链：`job.id == "flyer" && step == 3` → `step = 4` 且贝壳 +20；`job.id == "waiter" && step == 5` → `step = 6` 且贝壳 +50；
  - 首次（`counters.work == 1`）记回忆录 `first_work`；
  - 回到 `idle`，清空 `activityID` / `activityEndAt`；`evaluateProgress`。
```
岗位表 `deep_sea_captain` 门槛 `智力 ≥ 56` 改为 `智力 ≥ 84`。
10. §4.6 学习：开始 / 完成结算说明重写为：
```markdown
- 开始条件 `canStartCourse(_:id:at:calendar:)`：`idle` 且 未生病 且 满足学历与属性门槛 且（不可重复课）未完成过（`!completedCourses.contains(id)` 且学历未达到授予学历）且（可重复课）对应属性 < 100 且今日未上过该课 且 `currency >= 应缴学费`（今日潮汐为学费优惠时按折后价校验）。
- `tuition(for:at:calendar:)`：今日潮汐为 `.tuition` 时返回 `floor(tuition × 0.75)`，否则原价。
- `hasStudiedRepeatableToday(_:courseID:at:calendar:)`：`daily.date == 当日` 且 `daily.repeatableDone` 含课程 ID；跨日恢复（本地日期变化即清除）。
- `startCourse(id:at:calendar:log:)`：校验顺序：非空闲 → `.notIdle`；生病 → `.conditionNotMet`；课程不存在 → `.unknownItem`；门槛（学历 / 属性）不满足 → `.requirementNotMet`；不可重复且已完成 / 学历已达 → `.alreadyCompleted`；可重复课属性 ≥ 100 → `.attributeMaxed`；按报名时刻刷新日常；可重复课今日已上过 → `.alreadyStudiedToday`；贝壳不足应缴学费 → `.insufficientShells`。**报名立即扣应缴学费**（可重复课把课程 ID 追加到 `daily.repeatableDone`），`activity = .studying`、`activityID = id`、`activityEndAt = now + 时长`。
- 完成结算（按完成时刻本地日期判定今日潮汐）：
  - 属性奖励：可重复课在对应复读潮（`.reading` / `.swimming` / `.music`）时翻倍（+4 → +8），不可重复课不翻倍；属性封顶 100；
  - 成长值 = `floor(growth × (homeLevel >= 4 ? 1.2 : 1))`（不受潮汐影响）；发放学历（取更高等级）；`growthXp += 成长值`；`counters.study += 1`；日常 `study_once` 进度 +1（封顶 1）、每日委托（学习动作）与周常 `weekly_study` 进度 +1；
  - 不可重复课程：`completedCourses` 追加 ID（去重）；回忆录 `course_<课程ID>`（在完成时刻）；可重复课不记回忆录；
  - 新手链：`course.id == "primary_school" && step == 4` → `step = 5` 且贝壳 +50；
  - 回到 `idle`，`evaluateProgress`。
```
课程表数值更新：`primary_school` 学费 100；`middle_school` 门槛「学历 小学 且 智力 ≥ 16」、学费 280；`university` 门槛「学历 中学 且 智力 ≥ 32、体魄 ≥ 12、魅力 ≥ 12」、学费 1200；`marine_studies` 门槛「学历 大学 且 智力 ≥ 56」、学费 2400；`art_cultivation` 学费 800；`sports_science` 学费 800；`reading` / `swimming` / `music` 三行备注改为「每日 1 次」（学费 20 / 20 / 25 不变）。
11. §4.8 冒险：完成结算第 1、2 步与发放步骤重写为：
```markdown
  1. 基础贝壳 = `random.nextInt(in: shellMin...shellMax)`；今日潮汐为 `.adventureShells` 时 `floor(基础 × 1.5)`；若 `homeLevel >= 5` 再 `floor( × 1.15)`；
  2. 成长值 = `floor(growth × (homeLevel >= 4 ? 1.2 : 1))`（不受潮汐影响）；
  5. 发放：`currency += 贝壳`、`growthXp += 成长值`、`counters.adventure += 1`、`codex.locations` 点亮地点 ID、每日委托（冒险动作）与周常 `weekly_adventure` 进度 +1；掉落物按原规则入图鉴 / 背包；
```
（其余步骤序号顺延，内容不变。）
12. §4.9 家园：升级费用改为 300 / 1000 / 3000 / 15000；效果说明末尾改为「Lv4 不作用于日常任务 / 互动成长值 / 每日委托 / 周常目标；Lv5 不作用于联赛 / 图鉴奖励 / 每日委托 / 周常目标」。
13. §4.10 日常任务：补充一行：
```markdown
- 日常任务、每日委托、周常目标任一项达成未领时 `GameRules.hasClaimableTask(state)` 为真（底部任务 Tab 红点）；全部领取或跨日 / 跨周刷新清空后消失（见 4.15）。
```
14. §4.14 错误码：在 M2/M3 新增列表后追加：
```markdown
2026-12-21 新增：`alreadyStudiedToday`（可重复课今日已达 1 次上限）。
```
15. 在 §4.14 之后、`## 5.` 之前新增 `### 4.15 今日潮汐与轻量玩法（2026-12-21 新增）`：
```markdown
### 4.15 今日潮汐与轻量玩法（2026-12-21 新增）

#### 今日潮汐（`Domain/TodayTide.swift`）

- `TodayTide` 枚举声明顺序固定（不可调整）：`music`、`reading`、`swimming`、`workShells`、`adventureShells`、`tuition`、`careGrowth`、`workGrowth`。
- `TodayTide.tide(for:calendar:)`：`GameRules.dayNumber(for:calendar:)` 对 8 取模（非负归正）取 `TodayTide.allCases` 对应项；同一本地日期内恒定，跨本地日期轮换；无需存档、不进入 `GameState`。
- 显示文案 `displayText`（宠物页 HUD 一行小字展示 `store.todayTide.displayText`）：

| 潮汐 | displayText | 生效点与效果 |
|------|-------------|--------------|
| `workShells` | 今日潮汐 · 打工贝壳 +30% | 打工完成结算时本地日期；贝壳收益 ×1.3 向下取整（在熟练度之后、家园 Lv5 之前） |
| `adventureShells` | 今日潮汐 · 冒险贝壳 +50% | 冒险完成结算时本地日期；基础贝壳 ×1.5 向下取整（在家园 Lv5 之前） |
| `tuition` | 今日潮汐 · 学费 −25% | 课程报名扣费时本地日期；所有课程（含进修）应缴学费 `floor(学费 × 0.75)` |
| `reading` | 今日潮汐 · 阅读课属性翻倍 | 课程完成结算时本地日期；阅读课属性奖励 +4 → +8（成长值不变） |
| `swimming` | 今日潮汐 · 游泳课属性翻倍 | 同上；游泳课体魄 +4 → +8 |
| `music` | 今日潮汐 · 音乐课属性翻倍 | 同上；音乐课魅力 +4 → +8 |
| `careGrowth` | 今日潮汐 · 照料成长值翻倍 | 动作结算时本地日期；喂食 / 洗澡成长值 +10 → +20，玩耍 +5 → +10 |
| `workGrowth` | 今日潮汐 · 打工成长值 +50% | 打工完成结算时本地日期；成长值 ×1.5 向下取整（在家园 Lv4 之前） |

- 不作用清单：日常任务 / 每日委托 / 周常目标 / 联赛 / 图鉴奖励、打招呼与醒来成长值、课程成长值（复读潮仅翻倍属性）、冒险成长值与掉落。所有百分比加成向下取整；多处叠乘顺序见 4.5 / 4.6 / 4.8。
- 宠物页 HUD 在等级行下方以一行小字显示 `store.todayTide.displayText`；对应结算 / 报名时按当刻本地日期自动生效，无需玩家操作。

#### 每日委托（`Domain/QuestCatalog.swift` + `Domain/GameRules+Quests.swift`）

| 委托 ID | 名称 | 说明 | 动作 | 目标 | 奖励（贝壳 / 成长值） |
|---------|------|------|------|------|----------------------|
| `part_time` | 兼职日 | 完成 2 次打工 | `work` | 2 | 30 / 8 |
| `study_day` | 进修日 | 完成 2 次学习 | `study` | 2 | 25 / 8 |
| `travel_day` | 远行日 | 完成 1 次冒险 | `adventure` | 1 | 40 / 10 |
| `feast_day` | 饱餐日 | 喂食 3 次 | `feed` | 3 | 15 / 5 |
| `clean_day` | 清爽日 | 洗澡 2 次 | `bath` | 2 | 15 / 5 |
| `play_day` | 玩耍日 | 玩耍 2 次 | `play` | 2 | 15 / 5 |

- 每日选取 `DailyCommissionCatalog.commissionIDs(for:calendar:)`：池顺序固定为 `[part_time, study_day, travel_day, feast_day, clean_day, play_day]`；`day = dayNumber(for:calendar:)`、`count = 6`、`first = ((day % count) + count) % count`、`step = 1 + (((day / count) % (count - 1)) + (count - 1)) % (count - 1)`、`second = (first + step) % count`；当天固定 2 条不同委托，重开不变；跨日由 `refreshDailyIfNeeded` 重置进度与领取标记并写入新委托。
- 进度累计：`incrementCommissionProgress(_:action:by:at:calendar:)` 先 `refreshDailyIfNeeded`，对当日 `commissionIDs` 中动作匹配者进度 +1（封顶目标值）；喂食 / 洗澡 / 玩耍在动作成功时累计；打工 / 学习 / 冒险在完成结算时累计。
- 领取校验 `claimCommission(_:id:at:calendar:log:)`：先 `refreshDailyIfNeeded`；委托不存在或不在当日 `commissionIDs` → `.unknownItem`；已领取 → `.alreadyClaimed`；进度不足 → `.taskNotComplete`；成功标记领取、发放贝壳与成长值（不受潮汐 / 家园加成）、`evaluateProgress`；`.commissionClaimed(commissionID:)` 由 `recordProgressEvents` 对比生成。
- `canClaimCommission` / `hasClaimableCommission` 为纯推导；生蛋不重置当日委托（沿用 `daily` 中当日进度）。

#### 周常目标（`Domain/QuestCatalog.swift` + `Domain/GameRules+Quests.swift`）

| 目标 ID | 名称 | 动作 | 目标 | 奖励（贝壳 / 成长值） |
|---------|------|------|------|----------------------|
| `weekly_work` | 完成 5 次打工 | `work` | 5 | 60 / 15 |
| `weekly_study` | 完成 3 次学习 | `study` | 3 | 40 / 15 |
| `weekly_adventure` | 完成 1 次冒险 | `adventure` | 1 | 40 / 10 |

- 进度累计：`incrementWeeklyProgress(_:action:by:at:calendar:)` 先 `refreshWeeklyIfNeeded`，对动作匹配的周常目标进度 +1（封顶目标值）；打工 / 学习 / 冒险完成结算时累计。
- 领取校验 `claimWeeklyGoal(_:id:at:calendar:log:)`：先 `refreshWeeklyIfNeeded`；目标不存在 → `.unknownItem`；已领取 → `.alreadyClaimed`；进度不足 → `.taskNotComplete`；成功标记领取、发放贝壳与成长值（不受潮汐 / 家园加成）、`evaluateProgress`；`.weeklyGoalClaimed(goalID:)` 由 `recordProgressEvents` 对比生成。
- 周重置按本地日历周周一 0 点（`weekKey` 变化即重置进度与领取标记）；`canClaimWeeklyGoal` / `hasClaimableWeeklyGoal` 为纯推导；生蛋不重置当周目标。

#### 可重复课每日 1 次与红点综合

- 可重复课（`reading` / `swimming` / `music`）每门每本地自然日限报名 1 次：按报名时刻计入 `daily.repeatableDone`，本地日期变化恢复；卡片显示每日 1 次上限，达上限显示「今日已上」且禁用。复读潮属性翻倍在完成结算时按完成时刻本地日期判定。
- `GameRules.hasClaimableTask(state) = hasClaimableDailyTask(state) || hasClaimableCommission(state) || hasClaimableWeeklyGoal(state)`；`GameStore.hasClaimableTaskReward` 改用此判定 → 底部任务 Tab 红点（全部领取或跨日 / 跨周刷新后消失）。
```
16. §5.3 Domain 文件 / 目录清单：补充 `QuestCatalog.swift`（`DailyCommissionCatalog` / `WeeklyGoalCatalog`）与 `TodayTide.swift`（今日潮汐，声明顺序即轮换顺序），并说明目录项提供 `id`、中文 `name` 与查询辅助（`commission(id:)` / `goal(id:)` 等）。
17. §7 兼容性章节末尾追加：
```markdown
- 2026-12-21 节奏校准与轻量玩法兼容：新增 `daily.repeatableDone` / `daily.commissionIDs` / `daily.commissionProgress` / `daily.commissionClaimed`、`weekly.weekKey` / `weekly.progress` / `weekly.claimed`、`jobCounts` 均按「缺字段补默认」读取，不判损坏；旧档同日缺 `commissionIDs` 时由 `refreshDailyIfNeeded` 按当日日期补齐；`weekly.weekKey` 为空时首次 `evaluateProgress` 重置为本周；旧档学历 / `completedCourses` / 成就 / 称号 / 图鉴 / 回忆录不回退不补偿，后续课程与岗位按新门槛（学历 + 属性）动态判定，补属性即可继续；`jobCounts` 默认空（熟练度从 0 星累计）。
```

- [ ] **Step 2: 更新 `docs/architecture.md`（实现现状部分）**

1. 标题追加 ` + 节奏校准与轻量玩法`；状态行改为 `- 状态：M1–M4 + 开局领养分幕式开场 + 游戏化视觉改版 + 任务可领取红点 + 节奏校准与轻量玩法实现事实源（以实际代码为准，2026-12-21 回写）`；范围行在「任务可领取红点」后追加「、节奏校准与轻量玩法（岗位熟练度 / 今日潮汐 / 每日委托 / 周常目标 / 复读课每日限次）」。
2. §1 分层表：
   - Domain 行职责追加「今日潮汐 `TodayTide`、每日委托 / 周常目标目录 `QuestCatalog`、委托与周常规则 `GameRules+Quests`」，文件列举加 `TodayTide.swift`、`QuestCatalog.swift`、`GameRules+Quests.swift`。
3. `GameStore` 接口要点：
   - 可用性：`hasClaimableTaskReward` 改为「任一日常任务 / 每日委托 / 周常目标达成未领（`GameRules.hasClaimableTask`）」；`canStartCourse(_:)` 注明按 `clock.now` 判定（含复读课今日限次与折后学费）；新增 `canClaimCommission(_:)`、`canClaimWeeklyGoal(_:)`；新增只读 `todayTide`（按 `clock.now` 的今日潮汐）、`payableTuition(for:)`（折后应缴学费）、`hasStudiedToday(courseID:)`（可重复课今日是否已上）。
   - 意图入口：在 `claimDailyTask(id:)` 后加 `claimCommission(id:)`、`claimWeeklyGoal(id:)`。
4. §2.6 红点条目改为：
```markdown
- 底部 Tab 红点：`RootView` 由 `store.hasClaimableTaskReward`（= `GameRules.hasClaimableTask`：任一日常任务 / 每日委托 / 周常目标达成未领）生成 `badgeTabs`（仅 `.tasks`）传给 `GameTabBar`；全部领取或跨日 / 跨周刷新清空后消失；红点由状态实时推导，不进入 `GameState`、不落盘。
```
5. §3 Domain 表更新与新增行：
   - `GameState.swift`：补 `weekly`、`jobCounts`。
   - `GameStateModels.swift`：补 `WeeklyState`、扩展后的 `DailyState`。
   - `JobCatalog.swift`：`deep_sea_captain` 门槛智力 ≥ 84。
   - `CourseCatalog.swift`：属性门槛前置与学费重定（100 / 280 / 1200 / 2400 / 800 / 800）。
   - `HomeCatalog.swift`：Lv2–Lv5 升级费用 300 / 1000 / 3000 / 15000。
   - 新增 `Domain/TodayTide.swift`：8 条今日潮汐池（声明顺序即轮换顺序）、`tide(for:calendar:)`、`displayText`、`repeatableAttribute`。
   - 新增 `Domain/QuestCatalog.swift`：`QuestAction`、6 条每日委托池与确定性选取 2 条、3 条周常目标。
   - 新增 `Domain/GameRules+Quests.swift`：委托 / 周常进度累计与领取校验、红点综合判定。
   - `GameEvents.swift`：新事件 `.jobStarUp`（无音效）/ `.commissionClaimed` / `.weeklyGoalClaimed`（`.claim`）。
   - `GameRules+Activities.swift`：`canStartCourse(_:id:at:calendar:)`、`tuition(for:at:calendar:)`、`hasStudiedRepeatableToday`、`jobStars` / `jobStarText`。
   - `GameRules+Time.swift`：打工 / 学习 / 冒险完成结算加入熟练度、今日潮汐、复读潮、委托与周常进度钩子。
   - `GameRules+Actions.swift`：`GameRuleError.alreadyStudiedToday`、照料潮成长值、委托进度钩子。
   - `GameRules+Progress.swift`：`dayNumber` / `weekKey`、`refreshDailyIfNeeded` / `refreshWeeklyIfNeeded`、`recordProgressEvents` 升星与委托 / 周常领取事件、生蛋清空 `jobCounts`、`evaluateProgress` 刷新周常。
6. §4 UI 表：
   - `PetHomeView.swift`：顶部 HUD 等级行下方一行小字显示 `store.todayTide.displayText`。
   - `GrowthView.swift`：岗位卡片显示熟练度星级与下一星进度；课程卡片显示折后应缴学费、可重复课「每日 1 次上限」与「今日已上」禁用态。
   - `TasksView.swift`：「今日委托」两张卡片与「本周目标」三张卡片（复用统一任务卡，含进度、「领取」/「已领取」）。
7. §5 音频映射：事件类 `.claim` 列表加入每日委托 / 周常目标领取；补充「岗位升星 `.jobStarUp` → 无音效」。

- [ ] **Step 3: 自检并提交文档**

Run:
```bash
git diff --stat
git diff -- docs/data-model.md docs/architecture.md | head -80
```
Expected: 仅两份文档变更，新增内容与上述清单一致、无遗留旧数值（`grep -n "tuition: 30\|800\|2000\|5000\|智力 ≥ 56" docs/data-model.md docs/architecture.md` 人工确认仅历史/非目标段落保留）。

```bash
git add docs/data-model.md docs/architecture.md
git commit -m "docs: 更新数据模型与架构文档（节奏校准与轻量玩法）"
```

---

### Task 2: 目录数值校准与既有测试断言更新

**Files:**
- Modify: `VirtualPet/VirtualPet/Domain/CourseCatalog.swift`
- Modify: `VirtualPet/VirtualPet/Domain/JobCatalog.swift`
- Modify: `VirtualPet/VirtualPet/Domain/HomeCatalog.swift`
- Test: `VirtualPet/VirtualPetTests/ActivityCatalogTests.swift`
- Test: `VirtualPet/VirtualPetTests/GameRulesActivitiesTests.swift`
- Test: `VirtualPet/VirtualPetTests/GameRulesActionsM2Tests.swift`

- [ ] **Step 1: 更新既有测试断言到新数值（失败先行）**

1. `ActivityCatalogTests.swift`：
   - `testJobCatalogMatchesDataModel`：在 `XCTAssertNil(JobCatalog.job(id: "nope"))` 前加：
```swift
        XCTAssertEqual(JobCatalog.job(id: "deep_sea_captain")?.requiredIntelligence, 84)
```
   - `testCourseCatalogMatchesDataModel`：学费断言改为：
```swift
        XCTAssertEqual(CourseCatalog.courses.map(\.tuition), [100, 280, 1200, 20, 20, 25, 2400, 800, 800])
```
     并在 `XCTAssertNil(CourseCatalog.course(id: "primary_school")?.capAttribute)` 前加：
```swift
        XCTAssertEqual(CourseCatalog.course(id: "middle_school")?.requiredIntelligence, 16)
        XCTAssertEqual(CourseCatalog.course(id: "university")?.requiredIntelligence, 32)
        XCTAssertEqual(CourseCatalog.course(id: "university")?.requiredPhysique, 12)
        XCTAssertEqual(CourseCatalog.course(id: "university")?.requiredCharm, 12)
        XCTAssertEqual(CourseCatalog.course(id: "marine_studies")?.requiredIntelligence, 56)
```
   - `testHomeCatalogAndTaskCatalog`：升级费用断言改为：
```swift
        XCTAssertEqual(HomeCatalog.homes.map(\.upgradeCost), [0, 300, 1000, 3000, 15000])
```
2. `GameRulesActivitiesTests.swift`：
   - `testSpecialtyJobRequirement` 末尾三行（第 44–46 行）改为：
```swift
        state.education = .graduate
        state.attributes.intelligence = 83
        XCTAssertFalse(GameRules.canStartJob(state, id: "deep_sea_captain"))
        state.attributes.intelligence = 84
        XCTAssertTrue(GameRules.canStartJob(state, id: "deep_sea_captain"))
```
   - `testCourseStartValidationOrderAndTuitionDeduction`：`state.currency = 29` → `state.currency = 99`；`XCTAssertEqual(state.currency, 70)` → `XCTAssertEqual(state.currency, 0)`。
   - `testAdvancedCourseGatingAndGraduateAward` 函数体替换为：
```swift
    func testAdvancedCourseGatingAndGraduateAward() {
        var adv = makeState()
        adv.currency = 2400
        adv.education = .university
        adv.attributes.intelligence = 56
        XCTAssertTrue(GameRules.canStartCourse(adv, id: "marine_studies"))
        adv.attributes.intelligence = 55
        XCTAssertFalse(GameRules.canStartCourse(adv, id: "marine_studies"))
        adv.attributes.intelligence = 56
        XCTAssertFalse(GameRules.canStartCourse(adv, id: "art_cultivation"))
        XCTAssertNil(GameRules.startCourse(&adv, id: "marine_studies", at: start))
        XCTAssertEqual(adv.currency, 0)
        XCTAssertEqual(adv.activityEndAt, start.addingTimeInterval(14400))
        GameRules.advance(&adv, by: 14400, floor: 0, startingAt: start)
        XCTAssertEqual(adv.education, .graduate)
        XCTAssertEqual(adv.attributes.intelligence, 76)
        XCTAssertEqual(adv.growthXp, 80)
        XCTAssertTrue(adv.achievements.contains("graduate_grad"))
        XCTAssertTrue(adv.unlockedTitles.contains("path_of_learning"))
    }
```
   - `testHomeUpgradeFlowCostsMemoirsAndMaxLevel`：`state.currency = 800 + 2000 + 5000` → `state.currency = 1000 + 3000 + 15000`。
3. `GameRulesActionsM2Tests.swift`：`testOnboardingChainFullFlow` 中 `XCTAssertEqual(state.currency, 1091)` → `1021`；`XCTAssertEqual(state.currency, 1211)` → `1141`。

- [ ] **Step 2: 运行测试确认失败**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/ActivityCatalogTests -only-testing:VirtualPetTests/GameRulesActivitiesTests -only-testing:VirtualPetTests/GameRulesActionsM2Tests`
Expected: FAIL（目录数值断言失败，`deep_sea_captain` 门槛与学费 / 家园费用不符）。

- [ ] **Step 3: 更新三个目录文件**

1. `CourseCatalog.swift`：
   - `primary_school`：`tuition: 30` → `tuition: 100`
   - `middle_school`：`requiredIntelligence: 0` → `requiredIntelligence: 16`；`tuition: 100` → `tuition: 280`
   - `university`：`requiredIntelligence: 0, requiredPhysique: 0, requiredCharm: 0` → `requiredIntelligence: 32, requiredPhysique: 12, requiredCharm: 12`；`tuition: 300` → `tuition: 1200`
   - `marine_studies`：`requiredIntelligence: 36` → `requiredIntelligence: 56`；`tuition: 500` → `tuition: 2400`
   - `art_cultivation` 与 `sports_science`：`tuition: 500` → `tuition: 800`（两处）
   - `reading` / `swimming` / `music` 数值不变
2. `JobCatalog.swift`：`deep_sea_captain` 的 `requiredIntelligence: 56` → `requiredIntelligence: 84`。
3. `HomeCatalog.swift`：Lv3 `upgradeCost: 800` → `1000`；Lv4 `upgradeCost: 2000` → `3000`；Lv5 `upgradeCost: 5000` → `15000`。

- [ ] **Step 4: 运行完整单元测试确认通过**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests`
Expected: `** TEST SUCCEEDED **`，144 个用例全部通过。

- [ ] **Step 5: 提交**

```bash
git add VirtualPet/VirtualPet/Domain/CourseCatalog.swift VirtualPet/VirtualPet/Domain/JobCatalog.swift VirtualPet/VirtualPet/Domain/HomeCatalog.swift VirtualPet/VirtualPetTests/ActivityCatalogTests.swift VirtualPet/VirtualPetTests/GameRulesActivitiesTests.swift VirtualPet/VirtualPetTests/GameRulesActionsM2Tests.swift
git commit -m "feat: 校准课程门槛学费、专精岗位门槛与家园升级费用"
```

---

### Task 3: 今日潮汐、每日委托 / 周常目录与日期工具

**Files:**
- Create: `VirtualPet/VirtualPet/Domain/TodayTide.swift`
- Create: `VirtualPet/VirtualPet/Domain/QuestCatalog.swift`
- Modify: `VirtualPet/VirtualPet/Domain/GameRules+Progress.swift`
- Modify: `VirtualPet/VirtualPetTests/TestSupport.swift`
- Test: `VirtualPet/VirtualPetTests/TodayTideTests.swift`

- [ ] **Step 1: 追加测试工具 `TideDates` 到 `TestSupport.swift`**

在文件末尾（`StubRandomSource` 之后）追加：

```swift
/// 按今日潮汐池轮换规则定位指定潮汐的日期（以 UTC 基准日 2027-01-15 08:00 起 8 天内查找）
nonisolated enum TideDates {
    static let base = Date(timeIntervalSince1970: 1_800_000_000)

    static func date(for tide: TodayTide, from base: Date = TideDates.base) -> Date {
        for offset in 0..<8 {
            let candidate = base.addingTimeInterval(Double(offset) * 86400)
            if TodayTide.tide(for: candidate, calendar: TestCalendar.utc) == tide {
                return candidate
            }
        }
        preconditionFailure("8 天内应能找到潮汐 \(tide)")
    }
}
```

- [ ] **Step 2: 写失败测试 `TodayTideTests.swift`**

```swift
import XCTest
@testable import VirtualPet

final class TodayTideTests: XCTestCase {
    func testTideOrderAndDisplayText() {
        XCTAssertEqual(TodayTide.allCases.map(\.rawValue), [
            "music", "reading", "swimming", "workShells",
            "adventureShells", "tuition", "careGrowth", "workGrowth"
        ])
        XCTAssertEqual(TodayTide.workShells.displayText, "今日潮汐 · 打工贝壳 +30%")
        XCTAssertEqual(TodayTide.adventureShells.displayText, "今日潮汐 · 冒险贝壳 +50%")
        XCTAssertEqual(TodayTide.tuition.displayText, "今日潮汐 · 学费 −25%")
        XCTAssertEqual(TodayTide.reading.displayText, "今日潮汐 · 阅读课属性翻倍")
        XCTAssertEqual(TodayTide.swimming.displayText, "今日潮汐 · 游泳课属性翻倍")
        XCTAssertEqual(TodayTide.music.displayText, "今日潮汐 · 音乐课属性翻倍")
        XCTAssertEqual(TodayTide.careGrowth.displayText, "今日潮汐 · 照料成长值翻倍")
        XCTAssertEqual(TodayTide.workGrowth.displayText, "今日潮汐 · 打工成长值 +50%")
        XCTAssertTrue(TodayTide.allCases.allSatisfy { $0.displayText.hasPrefix("今日潮汐 · ") })
        XCTAssertEqual(TodayTide.reading.repeatableAttribute, .intelligence)
        XCTAssertEqual(TodayTide.swimming.repeatableAttribute, .physique)
        XCTAssertEqual(TodayTide.music.repeatableAttribute, .charm)
        for tide in [TodayTide.workShells, .adventureShells, .tuition, .careGrowth, .workGrowth] {
            XCTAssertNil(tide.repeatableAttribute)
        }
    }

    func testTideDeterminedByLocalDateAndCoversPool() {
        let base = TideDates.base
        XCTAssertEqual(TodayTide.tide(for: base, calendar: TestCalendar.utc), .reading)
        XCTAssertEqual(TodayTide.tide(for: base.addingTimeInterval(-86400), calendar: TestCalendar.utc), .music)
        XCTAssertEqual(TodayTide.tide(for: base.addingTimeInterval(86400), calendar: TestCalendar.utc), .swimming)
        XCTAssertEqual(
            TodayTide.tide(for: base, calendar: TestCalendar.utc),
            TodayTide.tide(for: base.addingTimeInterval(3600), calendar: TestCalendar.utc)
        )
        let covered = Set((0..<8).map {
            TodayTide.tide(for: base.addingTimeInterval(Double($0) * 86400), calendar: TestCalendar.utc)
        })
        XCTAssertEqual(covered, Set(TodayTide.allCases))
        XCTAssertEqual(TideDates.date(for: .tuition), base.addingTimeInterval(4 * 86400))
    }

    func testDayNumberAndWeekKey() {
        let base = TideDates.base
        XCTAssertEqual(GameRules.dayNumber(for: Date(timeIntervalSince1970: 0), calendar: TestCalendar.utc), 0)
        XCTAssertEqual(GameRules.dayNumber(for: base, calendar: TestCalendar.utc), 20833)
        XCTAssertEqual(GameRules.dayNumber(for: base.addingTimeInterval(-86400), calendar: TestCalendar.utc), 20832)
        XCTAssertEqual(GameRules.dayNumber(for: base.addingTimeInterval(86400), calendar: TestCalendar.utc), 20834)
        XCTAssertEqual(GameRules.weekKey(for: base.addingTimeInterval(-374400), calendar: TestCalendar.utc), "2027-01-11")
        XCTAssertEqual(GameRules.weekKey(for: base, calendar: TestCalendar.utc), "2027-01-11")
        XCTAssertEqual(GameRules.weekKey(for: base.addingTimeInterval(230340), calendar: TestCalendar.utc), "2027-01-11")
        XCTAssertEqual(GameRules.weekKey(for: base.addingTimeInterval(230400), calendar: TestCalendar.utc), "2027-01-18")
        XCTAssertEqual(GameRules.weekKey(for: base.addingTimeInterval(-417600), calendar: TestCalendar.utc), "2027-01-04")
    }
}
```

- [ ] **Step 3: 运行测试确认失败**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/TodayTideTests`
Expected: 编译失败（`TodayTide`、`dayNumber`、`weekKey` 未定义）。

- [ ] **Step 4: 实现目录与日期工具**

1. 新建 `VirtualPet/VirtualPet/Domain/TodayTide.swift`：

```swift
import Foundation

/// 今日潮汐：按本地日期从 8 条加成池轮换，声明顺序即轮换顺序（与 dayNumber 取模对应，不可调整）
nonisolated enum TodayTide: String, CaseIterable, Hashable {
    case music, reading, swimming, workShells, adventureShells, tuition, careGrowth, workGrowth

    var displayText: String {
        switch self {
        case .workShells: return "今日潮汐 · 打工贝壳 +30%"
        case .adventureShells: return "今日潮汐 · 冒险贝壳 +50%"
        case .tuition: return "今日潮汐 · 学费 −25%"
        case .reading: return "今日潮汐 · 阅读课属性翻倍"
        case .swimming: return "今日潮汐 · 游泳课属性翻倍"
        case .music: return "今日潮汐 · 音乐课属性翻倍"
        case .careGrowth: return "今日潮汐 · 照料成长值翻倍"
        case .workGrowth: return "今日潮汐 · 打工成长值 +50%"
        }
    }

    var repeatableAttribute: AttributeKind? {
        switch self {
        case .reading: return .intelligence
        case .swimming: return .physique
        case .music: return .charm
        default: return nil
        }
    }

    static func tide(for date: Date, calendar: Calendar = .current) -> TodayTide {
        let pool = TodayTide.allCases
        let number = GameRules.dayNumber(for: date, calendar: calendar)
        let index = ((number % pool.count) + pool.count) % pool.count
        return pool[index]
    }
}
```

2. 新建 `VirtualPet/VirtualPet/Domain/QuestCatalog.swift`：

```swift
import Foundation

nonisolated enum QuestAction: String, Equatable {
    case work, study, adventure, feed, bath, play
}

nonisolated struct DailyCommissionDefinition: Identifiable, Equatable {
    let id: String
    let name: String
    let detail: String
    let action: QuestAction
    let target: Int
    let rewardShells: Int
    let rewardGrowth: Int
    let symbolName: String

    var rewardText: String { "贝壳 \(rewardShells) + 成长值 \(rewardGrowth)" }
}

nonisolated enum DailyCommissionCatalog {
    static let commissions: [DailyCommissionDefinition] = [
        .init(
            id: "part_time", name: "兼职日", detail: "完成 2 次打工", action: .work, target: 2,
            rewardShells: 30, rewardGrowth: 8, symbolName: "briefcase.fill"
        ),
        .init(
            id: "study_day", name: "进修日", detail: "完成 2 次学习", action: .study, target: 2,
            rewardShells: 25, rewardGrowth: 8, symbolName: "book.fill"
        ),
        .init(
            id: "travel_day", name: "远行日", detail: "完成 1 次冒险", action: .adventure, target: 1,
            rewardShells: 40, rewardGrowth: 10, symbolName: "map.fill"
        ),
        .init(
            id: "feast_day", name: "饱餐日", detail: "喂食 3 次", action: .feed, target: 3,
            rewardShells: 15, rewardGrowth: 5, symbolName: "fork.knife"
        ),
        .init(
            id: "clean_day", name: "清爽日", detail: "洗澡 2 次", action: .bath, target: 2,
            rewardShells: 15, rewardGrowth: 5, symbolName: "bubbles.and.sparkles.fill"
        ),
        .init(
            id: "play_day", name: "玩耍日", detail: "玩耍 2 次", action: .play, target: 2,
            rewardShells: 15, rewardGrowth: 5, symbolName: "baseball.fill"
        )
    ]

    static func commission(id: String) -> DailyCommissionDefinition? {
        commissions.first { $0.id == id }
    }

    /// 按本地日期确定性选出当日 2 条不同委托：同日固定、重开不变、次日轮换
    static func commissionIDs(for date: Date, calendar: Calendar = .current) -> [String] {
        let count = commissions.count
        let day = GameRules.dayNumber(for: date, calendar: calendar)
        let first = ((day % count) + count) % count
        let step = 1 + (((day / count) % (count - 1)) + (count - 1)) % (count - 1)
        let second = (first + step) % count
        return [commissions[first].id, commissions[second].id]
    }
}

nonisolated struct WeeklyGoalDefinition: Identifiable, Equatable {
    let id: String
    let name: String
    let action: QuestAction
    let target: Int
    let rewardShells: Int
    let rewardGrowth: Int
    let symbolName: String

    var rewardText: String { "贝壳 \(rewardShells) + 成长值 \(rewardGrowth)" }
}

nonisolated enum WeeklyGoalCatalog {
    static let goals: [WeeklyGoalDefinition] = [
        .init(
            id: "weekly_work", name: "完成 5 次打工", action: .work, target: 5,
            rewardShells: 60, rewardGrowth: 15, symbolName: "briefcase.fill"
        ),
        .init(
            id: "weekly_study", name: "完成 3 次学习", action: .study, target: 3,
            rewardShells: 40, rewardGrowth: 15, symbolName: "book.fill"
        ),
        .init(
            id: "weekly_adventure", name: "完成 1 次冒险", action: .adventure, target: 1,
            rewardShells: 40, rewardGrowth: 10, symbolName: "map.fill"
        )
    ]

    static func goal(id: String) -> WeeklyGoalDefinition? {
        goals.first { $0.id == id }
    }
}
```

3. `GameRules+Progress.swift` 在 `dayKey` 后追加：

```swift
    static func dayNumber(for date: Date, calendar: Calendar = .current) -> Int {
        let dayStart = calendar.startOfDay(for: date)
        let epoch = calendar.date(from: DateComponents(year: 1970, month: 1, day: 1))
            ?? Date(timeIntervalSince1970: 0)
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: epoch), to: dayStart).day ?? 0
    }

    static func weekKey(for date: Date, calendar: Calendar = .current) -> String {
        let dayStart = calendar.startOfDay(for: date)
        let weekday = calendar.component(.weekday, from: dayStart)
        let daysSinceMonday = (weekday + 5) % 7
        let monday = calendar.date(byAdding: .day, value: -daysSinceMonday, to: dayStart) ?? dayStart
        return dayKey(for: monday, calendar: calendar)
    }
```

- [ ] **Step 5: 运行测试确认通过**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/TodayTideTests`
Expected: `** TEST SUCCEEDED **`，3 个用例通过（原 144 + 3 = 147）。

- [ ] **Step 6: 提交**

```bash
git add VirtualPet/VirtualPet/Domain/TodayTide.swift VirtualPet/VirtualPet/Domain/QuestCatalog.swift VirtualPet/VirtualPet/Domain/GameRules+Progress.swift VirtualPet/VirtualPetTests/TestSupport.swift VirtualPet/VirtualPetTests/TodayTideTests.swift
git commit -m "feat: 新增今日潮汐、每日委托与周常目标目录"
```

---

### Task 4: 存档扩展（每日委托、周常目标、岗位累计次数）与刷新

**Files:**
- Modify: `VirtualPet/VirtualPet/Domain/GameStateModels.swift`
- Modify: `VirtualPet/VirtualPet/Domain/GameState.swift`
- Modify: `VirtualPet/VirtualPet/Domain/GameRules+Progress.swift`
- Test: `VirtualPet/VirtualPetTests/GameStateTests.swift`
- Test: `VirtualPet/VirtualPetTests/GameRulesProgressTests.swift`

- [ ] **Step 1: 更新既有测试并新增断言（失败先行）**

1. `GameStateTests.testInitialStateDefaults` 在 `XCTAssertEqual(state.growthXp, 0)` 后追加：

```swift
        XCTAssertEqual(state.daily.date, GameRules.dayKey(for: now))
        XCTAssertEqual(state.daily.taskProgress, [:])
        XCTAssertEqual(state.daily.taskClaimed, [])
        XCTAssertEqual(state.daily.repeatableDone, [])
        XCTAssertEqual(state.daily.commissionIDs, DailyCommissionCatalog.commissionIDs(for: now))
        XCTAssertEqual(state.daily.commissionIDs.count, 2)
        XCTAssertEqual(state.daily.commissionProgress, [:])
        XCTAssertEqual(state.daily.commissionClaimed, [])
        XCTAssertEqual(state.weekly, WeeklyState(weekKey: GameRules.weekKey(for: now)))
        XCTAssertTrue(state.jobCounts.isEmpty)
```

2. `GameStateTests.testDecodeFillsMissingFieldsAndClampsOutOfRangeValues` 在 `XCTAssertEqual(state.activity, .idle)` 后追加：

```swift
        XCTAssertTrue(state.daily.commissionIDs.isEmpty)
        XCTAssertTrue(state.daily.repeatableDone.isEmpty)
        XCTAssertTrue(state.daily.commissionProgress.isEmpty)
        XCTAssertTrue(state.daily.commissionClaimed.isEmpty)
        XCTAssertEqual(state.weekly, WeeklyState())
        XCTAssertTrue(state.jobCounts.isEmpty)
```

3. `GameStateTests.testCodableRoundTrip` 在 `state.growthXp = 12` 后追加：

```swift
        state.daily.repeatableDone = ["reading"]
        state.daily.commissionProgress["part_time"] = 1
        state.weekly = WeeklyState(
            weekKey: "2027-01-11", progress: ["weekly_work": 2], claimed: ["weekly_study"]
        )
        state.jobCounts = ["flyer": 7]
```

4. `GameRulesProgressTests.testBreedNextGenerationCarriesOverAndResetsProperly`：把 `state.daily = DailyState(...)` 一行（原 `DailyState(date: "2027-01-15", taskProgress: ["feed_twice": 1], taskClaimed: ["work_once"])`）替换为：

```swift
        state.daily = DailyState(
            date: "2027-01-15",
            taskProgress: ["feed_twice": 1],
            taskClaimed: ["work_once"],
            repeatableDone: ["reading"],
            commissionIDs: DailyCommissionCatalog.commissionIDs(for: start, calendar: TestCalendar.utc),
            commissionProgress: ["study_day": 1]
        )
        state.weekly = WeeklyState(weekKey: "2027-01-11", progress: ["weekly_work": 2])
        state.jobCounts = ["flyer": 3]
```

   在 `XCTAssertTrue(state.completedCourses.isEmpty)` 后追加：

```swift
        XCTAssertTrue(state.jobCounts.isEmpty)
```

   在 `XCTAssertEqual(state.daily.taskClaimed, ["work_once"])` 后追加：

```swift
        XCTAssertEqual(state.daily.repeatableDone, ["reading"])
        XCTAssertEqual(state.daily.commissionIDs, DailyCommissionCatalog.commissionIDs(for: start, calendar: TestCalendar.utc))
        XCTAssertEqual(state.daily.commissionProgress, ["study_day": 1])
        XCTAssertEqual(state.weekly, WeeklyState(weekKey: "2027-01-11", progress: ["weekly_work": 2]))
```

（原有 `currency == 797` 等断言保持不变。）

- [ ] **Step 2: 运行测试确认失败**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/GameStateTests -only-testing:VirtualPetTests/GameRulesProgressTests`
Expected: 编译失败（`WeeklyState`、`commissionIDs`、`jobCounts` 等未定义）。

- [ ] **Step 3: 扩展模型与刷新**

1. `GameStateModels.swift`：将 `DailyState` 整块替换为以下代码，并在其后新增 `WeeklyState`：

```swift
nonisolated struct DailyState: Codable, Equatable {
    var date: String
    var taskProgress: [String: Int]
    var taskClaimed: [String]
    var repeatableDone: [String]
    var commissionIDs: [String]
    var commissionProgress: [String: Int]
    var commissionClaimed: [String]

    init(
        date: String = "",
        taskProgress: [String: Int] = [:],
        taskClaimed: [String] = [],
        repeatableDone: [String] = [],
        commissionIDs: [String] = [],
        commissionProgress: [String: Int] = [:],
        commissionClaimed: [String] = []
    ) {
        self.date = date
        self.taskProgress = taskProgress
        self.taskClaimed = taskClaimed
        self.repeatableDone = repeatableDone
        self.commissionIDs = commissionIDs
        self.commissionProgress = commissionProgress
        self.commissionClaimed = commissionClaimed
    }

    enum CodingKeys: String, CodingKey {
        case date, taskProgress, taskClaimed, repeatableDone
        case commissionIDs, commissionProgress, commissionClaimed
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        date = try container.decodeIfPresent(String.self, forKey: .date) ?? ""
        let rawProgress = try container.decodeIfPresent([String: Int].self, forKey: .taskProgress) ?? [:]
        taskProgress = rawProgress.filter { $0.value > 0 }
        taskClaimed = try container.decodeIfPresent([String].self, forKey: .taskClaimed) ?? []
        repeatableDone = try container.decodeIfPresent([String].self, forKey: .repeatableDone) ?? []
        commissionIDs = try container.decodeIfPresent([String].self, forKey: .commissionIDs) ?? []
        let rawCommission = try container.decodeIfPresent([String: Int].self, forKey: .commissionProgress) ?? [:]
        commissionProgress = rawCommission.filter { $0.value > 0 }
        commissionClaimed = try container.decodeIfPresent([String].self, forKey: .commissionClaimed) ?? []
    }
}

nonisolated struct WeeklyState: Codable, Equatable {
    var weekKey: String
    var progress: [String: Int]
    var claimed: [String]

    init(weekKey: String = "", progress: [String: Int] = [:], claimed: [String] = []) {
        self.weekKey = weekKey
        self.progress = progress
        self.claimed = claimed
    }

    enum CodingKeys: String, CodingKey {
        case weekKey, progress, claimed
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        weekKey = try container.decodeIfPresent(String.self, forKey: .weekKey) ?? ""
        let rawProgress = try container.decodeIfPresent([String: Int].self, forKey: .progress) ?? [:]
        progress = rawProgress.filter { $0.value > 0 }
        claimed = try container.decodeIfPresent([String].self, forKey: .claimed) ?? []
    }
}
```

2. `GameState.swift`：
   - 属性：`var daily: DailyState` 后加 `var weekly: WeeklyState`；`var completedCourses: [String]` 后加 `var jobCounts: [String: Int]`。
   - CodingKeys：`case attributes, education, daily, onboarding, sicknessAidUsed` → `case attributes, education, daily, weekly, onboarding, sicknessAidUsed`；`case achievements, counters, completedCourses` → `case achievements, counters, completedCourses, jobCounts`。
   - `init(createdAt:petName:calendar:)`：`self.daily = DailyState(date: GameRules.dayKey(for: createdAt, calendar: calendar), commissionIDs: DailyCommissionCatalog.commissionIDs(for: createdAt, calendar: calendar))`；在 `self.daily = ...` 后加 `self.weekly = WeeklyState(weekKey: GameRules.weekKey(for: createdAt, calendar: calendar))`；在 `self.completedCourses = []` 后加 `self.jobCounts = [:]`。
   - `init(from:)`：在 `daily = ...` 后加 `weekly = try container.decodeIfPresent(WeeklyState.self, forKey: .weekly) ?? WeeklyState()`；在 `completedCourses = ...` 后加：

```swift
        let rawJobCounts = try container.decodeIfPresent([String: Int].self, forKey: .jobCounts) ?? [:]
        jobCounts = rawJobCounts.filter { $0.value > 0 }
```

3. `GameRules+Progress.swift`：
   - 将 `refreshDailyIfNeeded` 替换为：

```swift
    static func refreshDailyIfNeeded(_ state: inout GameState, at date: Date, calendar: Calendar = .current) {
        let today = dayKey(for: date, calendar: calendar)
        if state.daily.date != today {
            state.daily = DailyState(
                date: today,
                commissionIDs: DailyCommissionCatalog.commissionIDs(for: date, calendar: calendar)
            )
        } else if state.daily.commissionIDs.isEmpty {
            // 旧档同日缺少委托字段：仅补齐当日委托，不动已有进度
            state.daily.commissionIDs = DailyCommissionCatalog.commissionIDs(for: date, calendar: calendar)
        }
    }

    static func refreshWeeklyIfNeeded(_ state: inout GameState, at date: Date, calendar: Calendar = .current) {
        let week = weekKey(for: date, calendar: calendar)
        if state.weekly.weekKey != week {
            state.weekly = WeeklyState(weekKey: week)
        }
    }
```

   - `evaluateProgress` 中 `refreshDailyIfNeeded(&state, at: now, calendar: calendar)` 后加 `refreshWeeklyIfNeeded(&state, at: now, calendar: calendar)`。
   - `breedNextGeneration` 中 `state.completedCourses = []` 后加 `state.jobCounts = [:]`（`daily` / `weekly` 保持不重置）。

- [ ] **Step 4: 运行测试确认通过**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests`
Expected: `** TEST SUCCEEDED **`，147 个用例全部通过。

- [ ] **Step 5: 提交**

```bash
git add VirtualPet/VirtualPet/Domain/GameStateModels.swift VirtualPet/VirtualPet/Domain/GameState.swift VirtualPet/VirtualPet/Domain/GameRules+Progress.swift VirtualPet/VirtualPetTests/GameStateTests.swift VirtualPet/VirtualPetTests/GameRulesProgressTests.swift
git commit -m "feat: 存档支持每日委托、周常目标与岗位累计次数"
```

---

### Task 5: 复读课每日 1 次、学费优惠潮与学习界面状态

**Files:**
- Modify: `VirtualPet/VirtualPet/Domain/GameRules+Actions.swift`
- Modify: `VirtualPet/VirtualPet/Domain/GameRules+Activities.swift`
- Modify: `VirtualPet/VirtualPet/Domain/GameRules+Time.swift`
- Modify: `VirtualPet/VirtualPet/Store/GameStore.swift`
- Modify: `VirtualPet/VirtualPet/Features/Growth/GrowthView.swift`
- Modify: `VirtualPet/VirtualPet/Features/Pet/PetHomeView.swift`
- Test: `VirtualPet/VirtualPetTests/GameRulesActivitiesTests.swift`
- Test: `VirtualPet/VirtualPetTests/CoursePacingTests.swift`（新建）

- [ ] **Step 1: 写失败测试**

1. 新建 `VirtualPet/VirtualPetTests/CoursePacingTests.swift`：

```swift
import XCTest
@testable import VirtualPet

final class CoursePacingTests: XCTestCase {
    func testTuitionDiscountAppliesToAllCoursesAndRoundsDown() {
        let discountDate = TideDates.date(for: .tuition)
        XCTAssertEqual(TodayTide.tide(for: discountDate, calendar: TestCalendar.utc), .tuition)
        let originals = [100, 280, 1200, 20, 20, 25, 2400, 800, 800]
        let discounted = [75, 210, 900, 15, 15, 18, 1800, 600, 600]
        for (index, course) in CourseCatalog.courses.enumerated() {
            XCTAssertEqual(course.tuition, originals[index])
            XCTAssertEqual(
                GameRules.tuition(for: course, at: TideDates.base, calendar: TestCalendar.utc),
                originals[index]
            )
            XCTAssertEqual(
                GameRules.tuition(for: course, at: discountDate, calendar: TestCalendar.utc),
                discounted[index]
            )
        }
        XCTAssertEqual(TodayTide.tuition.displayText, "今日潮汐 · 学费 −25%")
    }

    func testStartCourseUsesDiscountedTuition() {
        let discountDate = TideDates.date(for: .tuition)
        var state = GameState(createdAt: discountDate, petName: "小龟", calendar: TestCalendar.utc)
        state.currency = 74
        XCTAssertFalse(
            GameRules.canStartCourse(state, id: "primary_school", at: discountDate, calendar: TestCalendar.utc)
        )
        XCTAssertEqual(
            GameRules.startCourse(&state, id: "primary_school", at: discountDate, calendar: TestCalendar.utc),
            .insufficientShells
        )
        state.currency = 75
        XCTAssertTrue(
            GameRules.canStartCourse(state, id: "primary_school", at: discountDate, calendar: TestCalendar.utc)
        )
        XCTAssertNil(
            GameRules.startCourse(&state, id: "primary_school", at: discountDate, calendar: TestCalendar.utc)
        )
        XCTAssertEqual(state.currency, 0)
        XCTAssertEqual(state.activity, .studying)
        XCTAssertEqual(state.activityID, "primary_school")
        XCTAssertEqual(state.activityEndAt, discountDate.addingTimeInterval(1800))

        var repeatState = GameState(createdAt: discountDate, petName: "小龟", calendar: TestCalendar.utc)
        repeatState.currency = 14
        XCTAssertEqual(
            GameRules.startCourse(&repeatState, id: "reading", at: discountDate, calendar: TestCalendar.utc),
            .insufficientShells
        )
        repeatState.currency = 15
        XCTAssertNil(
            GameRules.startCourse(&repeatState, id: "reading", at: discountDate, calendar: TestCalendar.utc)
        )
        XCTAssertEqual(repeatState.currency, 0)
        XCTAssertEqual(repeatState.daily.repeatableDone, ["reading"])
        XCTAssertFalse(
            GameRules.canStartCourse(repeatState, id: "reading", at: discountDate, calendar: TestCalendar.utc)
        )
    }

    func testRepeatableCourseDailyLimitAndResetAcrossDay() {
        let base = TideDates.base
        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        state.currency = 100
        XCTAssertTrue(GameRules.canStartCourse(state, id: "reading", at: base, calendar: TestCalendar.utc))
        XCTAssertNil(GameRules.startCourse(&state, id: "reading", at: base, calendar: TestCalendar.utc))
        XCTAssertEqual(state.daily.repeatableDone, ["reading"])
        XCTAssertEqual(state.currency, 80)

        let finish = base.addingTimeInterval(1800)
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertEqual(state.attributes.intelligence, 8)
        XCTAssertEqual(state.growthXp, 5)
        XCTAssertFalse(GameRules.canStartCourse(state, id: "reading", at: finish, calendar: TestCalendar.utc))
        XCTAssertEqual(
            GameRules.startCourse(&state, id: "reading", at: finish, calendar: TestCalendar.utc),
            .alreadyStudiedToday
        )
        XCTAssertTrue(
            GameRules.hasStudiedRepeatableToday(state, courseID: "reading", at: finish, calendar: TestCalendar.utc)
        )
        XCTAssertTrue(GameRules.canStartCourse(state, id: "swimming", at: finish, calendar: TestCalendar.utc))

        let nextDay = base.addingTimeInterval(86400)
        XCTAssertFalse(
            GameRules.hasStudiedRepeatableToday(state, courseID: "reading", at: nextDay, calendar: TestCalendar.utc)
        )
        XCTAssertTrue(GameRules.canStartCourse(state, id: "reading", at: nextDay, calendar: TestCalendar.utc))
        XCTAssertNil(GameRules.startCourse(&state, id: "reading", at: nextDay, calendar: TestCalendar.utc))
        XCTAssertEqual(state.daily.date, "2027-01-16")
        XCTAssertEqual(state.daily.commissionIDs, ["travel_day", "play_day"])
        XCTAssertEqual(state.daily.repeatableDone, ["reading"])
        XCTAssertEqual(state.currency, 60)
    }

    func testRepeatableTideDoublesAttributeGainNotGrowth() {
        let base = TideDates.base
        var reading = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        reading.currency = 100
        reading.attributes.intelligence = 10
        XCTAssertNil(GameRules.startCourse(&reading, id: "reading", at: base, calendar: TestCalendar.utc))
        GameRules.advance(&reading, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc)
        XCTAssertEqual(reading.attributes.intelligence, 18)
        XCTAssertEqual(reading.growthXp, 5)

        let swimmingDate = base.addingTimeInterval(86400)
        var swimming = GameState(createdAt: swimmingDate, petName: "小龟", calendar: TestCalendar.utc)
        swimming.currency = 100
        swimming.attributes.physique = 10
        XCTAssertNil(GameRules.startCourse(&swimming, id: "swimming", at: swimmingDate, calendar: TestCalendar.utc))
        GameRules.advance(&swimming, by: 1800, floor: 0, startingAt: swimmingDate, calendar: TestCalendar.utc)
        XCTAssertEqual(swimming.attributes.physique, 18)
        XCTAssertEqual(swimming.growthXp, 5)

        var nonTide = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        nonTide.currency = 100
        nonTide.attributes.physique = 10
        XCTAssertNil(GameRules.startCourse(&nonTide, id: "swimming", at: base, calendar: TestCalendar.utc))
        GameRules.advance(&nonTide, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc)
        XCTAssertEqual(nonTide.attributes.physique, 14)
        XCTAssertEqual(nonTide.growthXp, 5)

        var primary = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        primary.currency = 100
        XCTAssertNil(GameRules.startCourse(&primary, id: "primary_school", at: base, calendar: TestCalendar.utc))
        GameRules.advance(&primary, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc)
        XCTAssertEqual(primary.attributes.intelligence, 8)
        XCTAssertEqual(primary.growthXp, 10)

        let workDate = TideDates.date(for: .workShells)
        var workTide = GameState(createdAt: workDate, petName: "小龟", calendar: TestCalendar.utc)
        workTide.currency = 100
        workTide.attributes.intelligence = 10
        XCTAssertNil(GameRules.startCourse(&workTide, id: "reading", at: workDate, calendar: TestCalendar.utc))
        GameRules.advance(&workTide, by: 1800, floor: 0, startingAt: workDate, calendar: TestCalendar.utc)
        XCTAssertEqual(workTide.attributes.intelligence, 14)
        XCTAssertEqual(workTide.growthXp, 5)
    }

    func testRepeatableTideJudgedAtCompletionLocalDate() {
        let beforeMidnight = TideDates.base.addingTimeInterval(-29700)
        XCTAssertEqual(TodayTide.tide(for: beforeMidnight, calendar: TestCalendar.utc), .music)
        var state = GameState(createdAt: beforeMidnight, petName: "小龟", calendar: TestCalendar.utc)
        state.currency = 100
        XCTAssertNil(GameRules.startCourse(&state, id: "reading", at: beforeMidnight, calendar: TestCalendar.utc))
        XCTAssertEqual(state.daily.date, "2027-01-14")
        XCTAssertEqual(state.daily.repeatableDone, ["reading"])
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: beforeMidnight, calendar: TestCalendar.utc)
        XCTAssertEqual(state.attributes.intelligence, 8)
        XCTAssertEqual(state.growthXp, 5)
        XCTAssertEqual(state.daily.date, "2027-01-15")
        XCTAssertTrue(state.daily.repeatableDone.isEmpty)
    }

    func testAttributeMaxedTakesPrecedenceOverDailyLimit() {
        let base = TideDates.base
        var maxed = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        maxed.currency = 100
        maxed.attributes.intelligence = 100
        XCTAssertFalse(GameRules.canStartCourse(maxed, id: "reading", at: base, calendar: TestCalendar.utc))
        XCTAssertEqual(
            GameRules.startCourse(&maxed, id: "reading", at: base, calendar: TestCalendar.utc),
            .attributeMaxed
        )
        XCTAssertTrue(maxed.daily.repeatableDone.isEmpty)

        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        state.currency = 100
        state.attributes.intelligence = 98
        XCTAssertNil(GameRules.startCourse(&state, id: "reading", at: base, calendar: TestCalendar.utc))
        let finish = base.addingTimeInterval(1800)
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc)
        XCTAssertEqual(state.attributes.intelligence, 100)
        XCTAssertEqual(state.daily.repeatableDone, ["reading"])
        XCTAssertFalse(GameRules.canStartCourse(state, id: "reading", at: finish, calendar: TestCalendar.utc))
        XCTAssertEqual(
            GameRules.startCourse(&state, id: "reading", at: finish, calendar: TestCalendar.utc),
            .attributeMaxed
        )
        XCTAssertTrue(GameRules.canStartCourse(state, id: "swimming", at: finish, calendar: TestCalendar.utc))
    }
}
```

2. 更新 `GameRulesActivitiesTests.swift` 中已有的 `canStartCourse` 调用（签名变为带 `at:`），执行：

```bash
python3 - <<'PY'
import re, pathlib
p = pathlib.Path("VirtualPet/VirtualPetTests/GameRulesActivitiesTests.swift")
s = p.read_text()
s2, n = re.subn(
    r'GameRules\.canStartCourse\((state|study|adv), id: ("[a-z_]+")\)',
    r'GameRules.canStartCourse(\1, id: \2, at: start)',
    s,
)
assert n == 9, f"expected 9 call sites, got {n}"
p.write_text(s2)
PY
```

Run: `grep -c "canStartCourse(.*at: start)" VirtualPet/VirtualPetTests/GameRulesActivitiesTests.swift`
Expected: `9`（且执行后 `grep -n "canStartCourse" VirtualPet/VirtualPetTests/GameRulesActivitiesTests.swift` 无遗漏）。

- [ ] **Step 2: 运行测试确认失败**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/CoursePacingTests -only-testing:VirtualPetTests/GameRulesActivitiesTests`
Expected: 编译失败（`GameRules.tuition`、`hasStudiedRepeatableToday`、`.alreadyStudiedToday` 未定义；`canStartCourse` 无 `at:` 参数）。

- [ ] **Step 3: 实现学费潮、每日限次、复读潮与界面状态**

1. `GameRules+Actions.swift`：`GameRuleError` 的 `case nameDuplicate` 后加 `case alreadyStudiedToday`。
2. `GameRules+Activities.swift`：将 `canStartCourse` 与 `startCourse` 替换为以下代码，并在 `startCourse` 后新增三个辅助方法：

```swift
    static func canStartCourse(
        _ state: GameState,
        id: String,
        at now: Date,
        calendar: Calendar = .current
    ) -> Bool {
        guard state.activity == .idle, !isSick(state), let course = CourseCatalog.course(id: id) else { return false }
        guard course.requirementMet(by: state) else { return false }
        guard !courseAlreadyCompleted(course, state: state) else { return false }
        guard !courseAttributeMaxed(course, state: state) else { return false }
        guard !hasStudiedRepeatableToday(state, courseID: id, at: now, calendar: calendar) else { return false }
        return state.currency >= tuition(for: course, at: now, calendar: calendar)
    }

    static func startCourse(
        _ state: inout GameState,
        id: String,
        at now: Date,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        guard state.activity == .idle else { return .notIdle }
        guard !isSick(state) else { return .conditionNotMet }
        guard let course = CourseCatalog.course(id: id) else { return .unknownItem }
        guard course.requirementMet(by: state) else { return .requirementNotMet }
        guard !courseAlreadyCompleted(course, state: state) else { return .alreadyCompleted }
        guard !courseAttributeMaxed(course, state: state) else { return .attributeMaxed }
        refreshDailyIfNeeded(&state, at: now, calendar: calendar)
        if course.repeatable, hasStudiedRepeatableToday(state, courseID: id, at: now, calendar: calendar) {
            return .alreadyStudiedToday
        }
        let cost = tuition(for: course, at: now, calendar: calendar)
        guard state.currency >= cost else { return .insufficientShells }
        state.currency -= cost
        if course.repeatable {
            state.daily.repeatableDone.append(id)
        }
        state.activity = .studying
        state.activityID = id
        state.activityEndAt = now.addingTimeInterval(course.duration)
        return nil
    }

    static func tuition(for course: CourseDefinition, at now: Date, calendar: Calendar = .current) -> Int {
        TodayTide.tide(for: now, calendar: calendar) == .tuition ? scaled(course.tuition, by: 0.75) : course.tuition
    }

    static func hasStudiedRepeatableToday(
        _ state: GameState,
        courseID: String,
        at now: Date,
        calendar: Calendar = .current
    ) -> Bool {
        guard state.daily.date == dayKey(for: now, calendar: calendar) else { return false }
        return state.daily.repeatableDone.contains(courseID)
    }
```

3. `GameRules+Time.swift` 的 `completeCourse` 开头改为（后续教育 / 成长 / 完成记录 / 日志保持不变）：

```swift
        let tide = TodayTide.tide(for: now, calendar: calendar)
        let attributeFactor = course.repeatable && tide.repeatableAttribute == course.capAttribute ? 2 : 1
        let growth = state.homeLevel >= 4 ? scaled(course.growth, by: 1.2) : course.growth
        state.attributes.intelligence = min(100, state.attributes.intelligence + course.intelligenceGain * attributeFactor)
        state.attributes.physique = min(100, state.attributes.physique + course.physiqueGain * attributeFactor)
        state.attributes.charm = min(100, state.attributes.charm + course.charmGain * attributeFactor)
```

4. `GameStore.swift`：
   - `canStartCourse(_ id: String)` 改为 `state.map { GameRules.canStartCourse($0, id: id, at: clock.now) } ?? false`。
   - 在 `hasClaimableTaskReward` 后新增：

```swift
    var todayTide: TodayTide {
        TodayTide.tide(for: clock.now)
    }

    func payableTuition(for course: CourseDefinition) -> Int {
        GameRules.tuition(for: course, at: clock.now)
    }

    func hasStudiedToday(courseID: String) -> Bool {
        guard let state else { return false }
        return GameRules.hasStudiedRepeatableToday(state, courseID: courseID, at: clock.now)
    }
```

5. `GrowthView.swift`：
   - `courseCard` 替换为：

```swift
    private func courseCard(_ course: CourseDefinition, state: GameState) -> some View {
        var details = [
            "门槛：\(course.requirementText)",
            "时长：\(course.durationText)　学费 \(store.payableTuition(for: course)) 贝壳",
            "收益：\(course.rewardText)"
        ]
        if course.repeatable {
            details.append("每日 1 次上限")
        }
        return itemCard(
            symbol: course.symbolName,
            tint: GameTheme.sky,
            title: course.name,
            details: details,
            status: courseStatus(course, state: state)
        ) { _ = store.startCourse(id: course.id) }
    }
```

   - `courseStatus` 在 `courseAttributeMaxed` 分支后、`busyTitle` 前插入 `今日已上` 分支，并把余额判断改为折后价：

```swift
        if GameRules.courseAttributeMaxed(course, state: state) {
            return ActionStatus(title: "已满级", enabled: false)
        }
        if course.repeatable, store.hasStudiedToday(courseID: course.id) {
            return ActionStatus(title: "今日已上", enabled: false)
        }
        if let busy = busyTitle(state) { return ActionStatus(title: busy, enabled: false) }
        if state.isSick { return ActionStatus(title: "生病中", enabled: false) }
        if !course.requirementMet(by: state) { return ActionStatus(title: "未达门槛", enabled: false) }
        if state.currency < store.payableTuition(for: course) { return ActionStatus(title: "贝壳不足", enabled: false) }
        return ActionStatus(title: "报名", enabled: true)
```

6. `PetHomeView.swift`：在 `topHUD` 中第二个 `HStack` 结束（`homeButton(state)` 所在 HStack）之后、`VStack` 结束之前插入：

```swift
            Text(store.todayTide.displayText)
                .font(.game(11, weight: .bold))
                .foregroundStyle(GameTheme.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
```

- [ ] **Step 4: 运行测试确认通过**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests`
Expected: `** TEST SUCCEEDED **`，153 个用例全部通过（147 + 6）。随后运行编译命令确认 0 警告：`xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build` → `** BUILD SUCCEEDED **`。

- [ ] **Step 5: 提交**

```bash
git add VirtualPet/VirtualPet/Domain/GameRules+Actions.swift VirtualPet/VirtualPet/Domain/GameRules+Activities.swift VirtualPet/VirtualPet/Domain/GameRules+Time.swift VirtualPet/VirtualPet/Store/GameStore.swift VirtualPet/VirtualPet/Features/Growth/GrowthView.swift VirtualPet/VirtualPet/Features/Pet/PetHomeView.swift VirtualPet/VirtualPetTests/GameRulesActivitiesTests.swift VirtualPet/VirtualPetTests/CoursePacingTests.swift
git commit -m "feat: 复读课每日限次、学费优惠潮与学习门槛展示"
```

---

### Task 6: 岗位熟练度星级与打工潮汐加成

**Files:**
- Modify: `VirtualPet/VirtualPet/Domain/GameRules+Activities.swift`
- Modify: `VirtualPet/VirtualPet/Domain/GameRules+Time.swift`
- Modify: `VirtualPet/VirtualPet/Domain/GameRules+Progress.swift`
- Modify: `VirtualPet/VirtualPet/Domain/GameEvents.swift`
- Modify: `VirtualPet/VirtualPet/Features/Growth/GrowthView.swift`
- Test: `VirtualPet/VirtualPetTests/JobProficiencyTests.swift`（新建）

- [ ] **Step 1: 写失败测试 `JobProficiencyTests.swift`**

```swift
import XCTest
@testable import VirtualPet

final class JobProficiencyTests: XCTestCase {
    func testJobStarsAndStarText() {
        XCTAssertEqual(GameRules.jobStars(count: 0), 0)
        XCTAssertEqual(GameRules.jobStars(count: 4), 0)
        XCTAssertEqual(GameRules.jobStars(count: 5), 1)
        XCTAssertEqual(GameRules.jobStars(count: 9), 1)
        XCTAssertEqual(GameRules.jobStars(count: 10), 2)
        XCTAssertEqual(GameRules.jobStars(count: 24), 4)
        XCTAssertEqual(GameRules.jobStars(count: 25), 5)
        XCTAssertEqual(GameRules.jobStars(count: 30), 5)
        XCTAssertEqual(GameRules.jobStars(count: -3), 0)
        XCTAssertEqual(GameRules.jobStarText(count: 0), "☆☆☆☆☆ 0/5")
        XCTAssertEqual(GameRules.jobStarText(count: 4), "☆☆☆☆☆ 4/5")
        XCTAssertEqual(GameRules.jobStarText(count: 5), "★☆☆☆☆ 5/10")
        XCTAssertEqual(GameRules.jobStarText(count: 24), "★★★★☆ 24/25")
        XCTAssertEqual(GameRules.jobStarText(count: 25), "★★★★★ 25/25")
        XCTAssertEqual(GameRules.jobStarText(count: 30), "★★★★★ 25/25")
    }

    func testJobCompletionUsesStarsFromBeforeCompletion() {
        let base = TideDates.base
        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        state.jobCounts["flyer"] = 5
        state.activity = .working
        state.activityID = "flyer"
        state.activityEndAt = base.addingTimeInterval(1800)
        let log = GameEventLog()
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc, log: log)
        XCTAssertEqual(state.jobCounts["flyer"], 6)
        XCTAssertEqual(state.currency, 126)
        XCTAssertEqual(state.growthXp, 8)
        XCTAssertEqual(log.events, [.jobCompleted(jobID: "flyer", shells: 26, growth: 8)])

        state.stats.energy = 80
        state.activity = .working
        state.activityID = "flyer"
        state.activityEndAt = base.addingTimeInterval(3600)
        let log2 = GameEventLog()
        GameRules.advance(
            &state, by: 1800, floor: 0, startingAt: base.addingTimeInterval(1800),
            calendar: TestCalendar.utc, log: log2
        )
        XCTAssertEqual(state.jobCounts["flyer"], 7)
        XCTAssertEqual(state.currency, 152)
        XCTAssertEqual(state.growthXp, 16)
        XCTAssertEqual(log2.events, [.jobCompleted(jobID: "flyer", shells: 26, growth: 8)])

        var fresh = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        fresh.jobCounts["flyer"] = 4
        fresh.activity = .working
        fresh.activityID = "flyer"
        fresh.activityEndAt = base.addingTimeInterval(1800)
        let log3 = GameEventLog()
        GameRules.advance(&fresh, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc, log: log3)
        XCTAssertEqual(fresh.jobCounts["flyer"], 5)
        XCTAssertEqual(fresh.currency, 125)
        XCTAssertEqual(fresh.growthXp, 8)
        XCTAssertEqual(log3.events, [.jobCompleted(jobID: "flyer", shells: 25, growth: 8)])
    }

    func testStarBonusShellsRoundsDownAndGrowthUnaffected() {
        let base = TideDates.base
        let cases: [(Int, Int)] = [(5, 26), (10, 27), (15, 28), (20, 30), (25, 31)]
        for (count, expectedShells) in cases {
            var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
            state.jobCounts["flyer"] = count
            state.activity = .working
            state.activityID = "flyer"
            state.activityEndAt = base.addingTimeInterval(1800)
            let log = GameEventLog()
            GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc, log: log)
            XCTAssertEqual(state.currency, 100 + expectedShells)
            XCTAssertEqual(state.growthXp, 8)
            XCTAssertEqual(log.events, [.jobCompleted(jobID: "flyer", shells: expectedShells, growth: 8)])
        }
    }

    func testStackingOrderWithTideAndHome() {
        let workShellDate = TideDates.date(for: .workShells)
        var state = GameState(createdAt: workShellDate, petName: "小龟", calendar: TestCalendar.utc)
        state.homeLevel = 5
        state.jobCounts["waiter"] = 5
        state.activity = .working
        state.activityID = "waiter"
        state.activityEndAt = workShellDate.addingTimeInterval(3600)
        let log = GameEventLog()
        GameRules.advance(&state, by: 3600, floor: 0, startingAt: workShellDate, calendar: TestCalendar.utc, log: log)
        XCTAssertEqual(state.currency, 208)
        XCTAssertEqual(state.growthXp, 18)
        XCTAssertEqual(log.events, [.jobCompleted(jobID: "waiter", shells: 108, growth: 18)])

        let workGrowthDate = TideDates.date(for: .workGrowth)
        var growthState = GameState(createdAt: workGrowthDate, petName: "小龟", calendar: TestCalendar.utc)
        growthState.homeLevel = 4
        growthState.activity = .working
        growthState.activityID = "flyer"
        growthState.activityEndAt = workGrowthDate.addingTimeInterval(1800)
        let growthLog = GameEventLog()
        GameRules.advance(
            &growthState, by: 1800, floor: 0, startingAt: workGrowthDate,
            calendar: TestCalendar.utc, log: growthLog
        )
        XCTAssertEqual(growthState.currency, 125)
        XCTAssertEqual(growthState.growthXp, 14)
        XCTAssertEqual(growthLog.events, [.jobCompleted(jobID: "flyer", shells: 25, growth: 14)])
    }

    func testRecordProgressEventsEmitsJobStarUp() {
        let base = TideDates.base
        let state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        var after = state
        after.jobCounts["flyer"] = 5
        let log = GameEventLog()
        GameRules.recordProgressEvents(before: state, after: after, at: base, log: log)
        XCTAssertEqual(log.events, [.jobStarUp(jobID: "flyer", stars: 1)])

        var before2 = state
        before2.jobCounts["flyer"] = 9
        var after2 = before2
        after2.jobCounts["flyer"] = 15
        let log2 = GameEventLog()
        GameRules.recordProgressEvents(before: before2, after: after2, at: base, log: log2)
        XCTAssertEqual(log2.events, [
            .jobStarUp(jobID: "flyer", stars: 2),
            .jobStarUp(jobID: "flyer", stars: 3)
        ])

        var before3 = state
        var after3 = state
        after3.jobCounts["flyer"] = 1
        let log3 = GameEventLog()
        GameRules.recordProgressEvents(before: before3, after: after3, at: base, log: log3)
        XCTAssertTrue(log3.events.isEmpty)
        before3.jobCounts["flyer"] = 1
        after3.jobCounts["flyer"] = 2
        let log4 = GameEventLog()
        GameRules.recordProgressEvents(before: before3, after: after3, at: base, log: log4)
        XCTAssertTrue(log4.events.isEmpty)

        XCTAssertEqual(GameEvent.jobStarUp(jobID: "flyer", stars: 2).toastText, "「发传单」升到 2 星")
        XCTAssertNil(GameEvent.jobStarUp(jobID: "flyer", stars: 1).soundEffect)
    }

    func testAdvanceAndRecordProgressEventsEmitStarUp() {
        let base = TideDates.base
        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        state.codex.jobs = ["flyer"]
        state.jobCounts["flyer"] = 4
        state.activity = .working
        state.activityID = "flyer"
        state.activityEndAt = base.addingTimeInterval(1800)
        let before = state
        let log = GameEventLog()
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc, log: log)
        GameRules.recordProgressEvents(
            before: before, after: state, at: base.addingTimeInterval(1800), log: log
        )
        XCTAssertEqual(log.events, [
            .jobCompleted(jobID: "flyer", shells: 25, growth: 8),
            .jobStarUp(jobID: "flyer", stars: 1)
        ])
    }
}
```

- [ ] **Step 2: 运行测试确认失败**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/JobProficiencyTests`
Expected: 编译失败（`jobStars`、`jobStarText`、`.jobStarUp` 未定义）。

- [ ] **Step 3: 实现熟练度、打工潮与升星事件**

1. `GameRules+Activities.swift`：在 `startJob` 之后（`// MARK: 学习` 之前）新增：

```swift
    static let jobStarsPerLevel = 5
    static let jobMaxStars = 5

    static func jobStars(count: Int) -> Int {
        min(jobMaxStars, max(0, count) / jobStarsPerLevel)
    }

    static func jobStarText(count: Int) -> String {
        let stars = jobStars(count: count)
        let filled = String(repeating: "★", count: stars)
        let empty = String(repeating: "☆", count: jobMaxStars - stars)
        let nextThreshold = stars >= jobMaxStars ? jobStarsPerLevel * jobMaxStars : (stars + 1) * jobStarsPerLevel
        return "\(filled)\(empty) \(min(max(0, count), nextThreshold))/\(nextThreshold)"
    }
```

2. `GameRules+Time.swift`：将 `completeJob` 整段替换为：

```swift
    private static func completeJob(
        _ state: inout GameState,
        job: JobDefinition,
        at now: Date,
        calendar: Calendar,
        log: GameEventLog?
    ) {
        refreshDailyIfNeeded(&state, at: now, calendar: calendar)
        let tide = TodayTide.tide(for: now, calendar: calendar)
        let previousCount = state.jobCounts[job.id] ?? 0
        let stars = jobStars(count: previousCount)
        var shells = stars > 0 ? scaled(job.rewardShells, by: 1 + 0.05 * Double(stars)) : job.rewardShells
        if tide == .workShells { shells = scaled(shells, by: 1.3) }
        if state.homeLevel >= 5 { shells = scaled(shells, by: 1.15) }
        var growth = job.rewardGrowth
        if tide == .workGrowth { growth = scaled(growth, by: 1.5) }
        if state.homeLevel >= 4 { growth = scaled(growth, by: 1.2) }
        applyCosts(
            &state.stats,
            energy: job.costEnergy, satiety: job.costSatiety,
            cleanliness: job.costCleanliness, mood: job.costMood
        )
        state.currency += shells
        state.growthXp += growth
        state.counters.work += 1
        state.jobCounts[job.id] = previousCount + 1
        addCodexEntry(&state.codex.jobs, id: job.id)
        incrementDailyProgress(&state, taskID: "work_once", by: 1, at: now, calendar: calendar)
        completeOnboardingStepIfNeeded(&state, from: 3, condition: job.id == "flyer", to: 4)
        completeOnboardingStepIfNeeded(&state, from: 5, condition: job.id == "waiter", to: 6)
        if state.counters.work == 1 {
            recordMemoir(&state, id: "first_work", at: now)
        }
        log?.record(.jobCompleted(jobID: job.id, shells: shells, growth: growth))
    }
```

3. `GameEvents.swift`：
   - `case dailyTaskClaimed(taskID: String)` 后新增 `case jobStarUp(jobID: String, stars: Int)`。
   - `toastText` 在 `.dailyTaskClaimed` 分支后新增：

```swift
        case .jobStarUp(let jobID, let stars):
            let name = JobCatalog.job(id: jobID)?.name ?? jobID
            return "「\(name)」升到 \(stars) 星"
```

   - `soundEffect`：`.codexEntryLit` 分支改为 `case .codexEntryLit, .jobStarUp:`（返回 `nil`）。

4. `GameRules+Progress.swift`：`recordProgressEvents` 在 `dailyTaskClaimed` 循环之后新增：

```swift
        for jobID in after.jobCounts.keys.sorted() {
            let beforeStars = jobStars(count: before.jobCounts[jobID] ?? 0)
            let afterStars = jobStars(count: after.jobCounts[jobID] ?? 0)
            if afterStars > beforeStars {
                for star in (beforeStars + 1)...afterStars {
                    log.record(.jobStarUp(jobID: jobID, stars: star))
                }
            }
        }
```

5. `GrowthView.swift`：`jobCard` 的 `details` 增加第 4 行：

```swift
    private func jobCard(_ job: JobDefinition, state: GameState) -> some View {
        itemCard(
            symbol: job.symbolName,
            tint: GameTheme.warning,
            title: job.name,
            details: [
                "门槛：\(job.requirementText)",
                "时长：\(job.durationText)　消耗：\(job.costText)",
                "收益：\(job.rewardText)",
                "熟练度：\(GameRules.jobStarText(count: state.jobCounts[job.id] ?? 0))"
            ],
            status: jobStatus(job, state: state)
        ) { _ = store.startJob(id: job.id) }
    }
```

- [ ] **Step 4: 运行测试确认通过**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests`
Expected: `** TEST SUCCEEDED **`，159 个用例全部通过（153 + 6）。

- [ ] **Step 5: 提交**

```bash
git add VirtualPet/VirtualPet/Domain/GameRules+Activities.swift VirtualPet/VirtualPet/Domain/GameRules+Time.swift VirtualPet/VirtualPet/Domain/GameRules+Progress.swift VirtualPet/VirtualPet/Domain/GameEvents.swift VirtualPet/VirtualPet/Features/Growth/GrowthView.swift VirtualPet/VirtualPetTests/JobProficiencyTests.swift
git commit -m "feat: 新增岗位熟练度星级与打工潮汐加成"
```

---

### Task 7: 照料潮与冒险丰收潮汐加成

**Files:**
- Modify: `VirtualPet/VirtualPet/Domain/GameRules+Actions.swift`
- Modify: `VirtualPet/VirtualPet/Domain/GameRules+Time.swift`
- Test: `VirtualPet/VirtualPetTests/TodayTideTests.swift`

- [ ] **Step 1: 追加失败测试到 `TodayTideTests.swift`**

在类内最后一个测试函数 `testDayNumberAndWeekKey` 之后、类结束前追加：

```swift
    func testCareTideDoublesFeedBathPlayGrowthOnly() {
        let careDate = TideDates.date(for: .careGrowth)
        XCTAssertEqual(TodayTide.tide(for: careDate, calendar: TestCalendar.utc), .careGrowth)
        var state = GameState(createdAt: careDate, petName: "小龟", calendar: TestCalendar.utc)
        state.inventory = ["seaweed_seed": 2, "soap": 1, "ball": 1]
        state.stats.satiety = 10

        XCTAssertNil(GameRules.feed(&state, itemID: "seaweed_seed", at: careDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.growthXp, 20)
        state.stats.satiety = 10
        XCTAssertNil(GameRules.feed(&state, itemID: "seaweed_seed", at: careDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.growthXp, 40)
        XCTAssertEqual(state.daily.taskProgress["feed_twice"], 2)
        XCTAssertNil(GameRules.claimDailyTask(&state, id: "feed_twice", at: careDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.growthXp, 45)
        XCTAssertEqual(state.currency, 110)

        state.stats.cleanliness = 10
        XCTAssertNil(GameRules.bath(&state, itemID: "soap", at: careDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.growthXp, 65)

        state.stats.energy = 80
        state.stats.mood = 50
        XCTAssertNil(GameRules.play(&state, itemID: "ball", at: careDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.stats.energy, 65)
        XCTAssertEqual(state.stats.mood, 85)
        XCTAssertEqual(state.growthXp, 75)

        state.stats.mood = 50
        XCTAssertNil(GameRules.greet(&state, at: careDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.growthXp, 77)
        XCTAssertNil(GameRules.sleep(&state, at: careDate, calendar: TestCalendar.utc))
        XCTAssertNil(GameRules.wake(&state, at: careDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.growthXp, 80)
        XCTAssertEqual(state.currency, 110)
    }

    func testAdventureTideBoostsShellsBeforeHomeBonus() {
        let advDate = TideDates.date(for: .adventureShells)
        XCTAssertEqual(TodayTide.tide(for: advDate, calendar: TestCalendar.utc), .adventureShells)
        var state = GameState(createdAt: advDate, petName: "小龟", calendar: TestCalendar.utc)
        state.activity = .adventuring
        state.activityID = "shoal_walk"
        state.activityEndAt = advDate.addingTimeInterval(3600)
        let log = GameEventLog()
        GameRules.advance(
            &state, by: 3600, floor: 0, startingAt: advDate,
            calendar: TestCalendar.utc, random: StubRandomSource([20, 0]), log: log
        )
        XCTAssertEqual(state.currency, 130)
        XCTAssertEqual(state.growthXp, 10)
        XCTAssertEqual(log.events, [
            .adventureCompleted(locationID: "shoal_walk", shells: 30, growth: 10, dropID: "seaweed_seed")
        ])

        var palace = GameState(createdAt: advDate, petName: "小龟", calendar: TestCalendar.utc)
        palace.homeLevel = 5
        palace.activity = .adventuring
        palace.activityID = "shoal_walk"
        palace.activityEndAt = advDate.addingTimeInterval(3600)
        let palaceLog = GameEventLog()
        GameRules.advance(
            &palace, by: 3600, floor: 0, startingAt: advDate,
            calendar: TestCalendar.utc, random: StubRandomSource([20, 0]), log: palaceLog
        )
        XCTAssertEqual(palace.currency, 134)
        XCTAssertEqual(palace.growthXp, 12)
        XCTAssertEqual(palaceLog.events, [
            .adventureCompleted(locationID: "shoal_walk", shells: 34, growth: 12, dropID: "seaweed_seed")
        ])
    }

    func testTideDoesNotAffectLeagueDailyTaskOrCourseGrowth() {
        let careDate = TideDates.date(for: .careGrowth)
        var state = GameState(createdAt: careDate, petName: "小龟", calendar: TestCalendar.utc)
        state.attributes.intelligence = 12
        XCTAssertNil(GameRules.challengeLeague(&state, event: .intelligence, at: careDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.currency, 120)
        XCTAssertEqual(state.growthXp, 5)

        state.daily.taskProgress["work_once"] = 1
        XCTAssertNil(GameRules.claimDailyTask(&state, id: "work_once", at: careDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.currency, 135)
        XCTAssertEqual(state.growthXp, 10)

        XCTAssertNil(GameRules.startCourse(&state, id: "primary_school", at: careDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.currency, 35)
        GameRules.advance(
            &state, by: 1800, floor: 0, startingAt: careDate, calendar: TestCalendar.utc
        )
        XCTAssertEqual(state.attributes.intelligence, 20)
        XCTAssertEqual(state.growthXp, 20)
        XCTAssertEqual(state.currency, 35)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertEqual(state.education, .primary)
    }
```

- [ ] **Step 2: 运行测试确认失败**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/TodayTideTests`
Expected: FAIL（照料成长值仍为 10/5、冒险贝壳未乘 1.5）。

- [ ] **Step 3: 实现照料潮与冒险潮**

1. `GameRules+Actions.swift`：
   - `feed`：`state.growthXp += 10` 改为：

```swift
        let growth = TodayTide.tide(for: now, calendar: calendar) == .careGrowth ? 20 : 10
        state.growthXp += growth
```

   - `bath`：同样把 `state.growthXp += 10` 改为上述两行（变量名 `growth`）。
   - `play`：`state.growthXp += 5` 改为：

```swift
        let growth = TodayTide.tide(for: now, calendar: calendar) == .careGrowth ? 10 : 5
        state.growthXp += growth
```

2. `GameRules+Time.swift`：`completeAdventure` 开头三行（第 425–427 行）替换为：

```swift
        let baseShells = random.nextInt(in: location.shellRange)
        let tide = TodayTide.tide(for: now, calendar: calendar)
        var shells = baseShells
        if tide == .adventureShells { shells = scaled(shells, by: 1.5) }
        if state.homeLevel >= 5 { shells = scaled(shells, by: 1.15) }
        let growth = state.homeLevel >= 4 ? scaled(location.rewardGrowth, by: 1.2) : location.rewardGrowth
```

（`var dropID` 及其后逻辑保持不变。）

- [ ] **Step 4: 运行测试确认通过**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests`
Expected: `** TEST SUCCEEDED **`，162 个用例全部通过（159 + 3）。

- [ ] **Step 5: 提交**

```bash
git add VirtualPet/VirtualPet/Domain/GameRules+Actions.swift VirtualPet/VirtualPet/Domain/GameRules+Time.swift VirtualPet/VirtualPetTests/TodayTideTests.swift
git commit -m "feat: 新增照料潮与冒险丰收潮汐加成"
```

---

### Task 8: 每日委托与周常目标规则层

**Files:**
- Create: `VirtualPet/VirtualPet/Domain/GameRules+Quests.swift`
- Modify: `VirtualPet/VirtualPet/Domain/GameRules+Time.swift`
- Modify: `VirtualPet/VirtualPet/Domain/GameRules+Actions.swift`
- Modify: `VirtualPet/VirtualPet/Domain/GameRules+Progress.swift`
- Modify: `VirtualPet/VirtualPet/Domain/GameEvents.swift`
- Test: `VirtualPet/VirtualPetTests/QuestTests.swift`（新建）

- [ ] **Step 1: 写失败测试 `QuestTests.swift`**

```swift
import XCTest
@testable import VirtualPet

final class QuestTests: XCTestCase {
    func testCommissionCatalogAndDeterministicDailySelection() {
        XCTAssertEqual(DailyCommissionCatalog.commissions.map(\.id), [
            "part_time", "study_day", "travel_day", "feast_day", "clean_day", "play_day"
        ])
        XCTAssertEqual(DailyCommissionCatalog.commissions.map(\.name), [
            "兼职日", "进修日", "远行日", "饱餐日", "清爽日", "玩耍日"
        ])
        XCTAssertEqual(DailyCommissionCatalog.commissions.map(\.target), [2, 2, 1, 3, 2, 2])
        XCTAssertEqual(DailyCommissionCatalog.commissions.map(\.rewardShells), [30, 25, 40, 15, 15, 15])
        XCTAssertEqual(DailyCommissionCatalog.commissions.map(\.rewardGrowth), [8, 8, 10, 5, 5, 5])
        XCTAssertEqual(DailyCommissionCatalog.commissions.map(\.action), [
            .work, .study, .adventure, .feed, .bath, .play
        ])
        XCTAssertEqual(DailyCommissionCatalog.commission(id: "part_time")?.detail, "完成 2 次打工")
        XCTAssertNil(DailyCommissionCatalog.commission(id: "nope"))

        XCTAssertEqual(WeeklyGoalCatalog.goals.map(\.id), ["weekly_work", "weekly_study", "weekly_adventure"])
        XCTAssertEqual(WeeklyGoalCatalog.goals.map(\.name), ["完成 5 次打工", "完成 3 次学习", "完成 1 次冒险"])
        XCTAssertEqual(WeeklyGoalCatalog.goals.map(\.target), [5, 3, 1])
        XCTAssertEqual(WeeklyGoalCatalog.goals.map(\.rewardShells), [60, 40, 40])
        XCTAssertEqual(WeeklyGoalCatalog.goals.map(\.rewardGrowth), [15, 15, 10])
        XCTAssertEqual(WeeklyGoalCatalog.goals.map(\.action), [.work, .study, .adventure])
        XCTAssertNil(WeeklyGoalCatalog.goal(id: "nope"))

        let base = TideDates.base
        XCTAssertEqual(
            DailyCommissionCatalog.commissionIDs(for: base, calendar: TestCalendar.utc),
            ["study_day", "clean_day"]
        )
        XCTAssertEqual(
            DailyCommissionCatalog.commissionIDs(for: base.addingTimeInterval(-86400), calendar: TestCalendar.utc),
            ["part_time", "feast_day"]
        )
        XCTAssertEqual(
            DailyCommissionCatalog.commissionIDs(for: base.addingTimeInterval(86400), calendar: TestCalendar.utc),
            ["travel_day", "play_day"]
        )
        XCTAssertEqual(
            DailyCommissionCatalog.commissionIDs(for: base.addingTimeInterval(3600), calendar: TestCalendar.utc),
            DailyCommissionCatalog.commissionIDs(for: base, calendar: TestCalendar.utc)
        )
        for offset in 0..<14 {
            let ids = DailyCommissionCatalog.commissionIDs(
                for: base.addingTimeInterval(Double(offset) * 86400), calendar: TestCalendar.utc
            )
            XCTAssertEqual(ids.count, 2)
            XCTAssertNotEqual(ids[0], ids[1])
            XCTAssertTrue(ids.allSatisfy { DailyCommissionCatalog.commission(id: $0) != nil })
        }
    }

    func testDailyRefreshResetsCommissionsAndBackfillsLegacyIDs() {
        let base = TideDates.base
        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        state.daily = DailyState(
            date: "2027-01-15",
            taskProgress: ["work_once": 1],
            taskClaimed: ["feed_twice"],
            repeatableDone: ["reading"],
            commissionIDs: ["study_day", "clean_day"],
            commissionProgress: ["study_day": 1],
            commissionClaimed: ["clean_day"]
        )
        let snapshot = state.daily
        GameRules.refreshDailyIfNeeded(&state, at: base.addingTimeInterval(3600), calendar: TestCalendar.utc)
        XCTAssertEqual(state.daily, snapshot)

        let tomorrow = base.addingTimeInterval(86400)
        GameRules.refreshDailyIfNeeded(&state, at: tomorrow, calendar: TestCalendar.utc)
        XCTAssertEqual(state.daily.date, "2027-01-16")
        XCTAssertEqual(state.daily.commissionIDs, ["travel_day", "play_day"])
        XCTAssertTrue(state.daily.taskProgress.isEmpty)
        XCTAssertTrue(state.daily.taskClaimed.isEmpty)
        XCTAssertTrue(state.daily.repeatableDone.isEmpty)
        XCTAssertTrue(state.daily.commissionProgress.isEmpty)
        XCTAssertTrue(state.daily.commissionClaimed.isEmpty)

        var legacy = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        legacy.daily = DailyState(
            date: "2027-01-15",
            taskProgress: ["feed_twice": 1],
            taskClaimed: ["work_once"],
            repeatableDone: ["reading"]
        )
        XCTAssertTrue(legacy.daily.commissionIDs.isEmpty)
        GameRules.refreshDailyIfNeeded(&legacy, at: base, calendar: TestCalendar.utc)
        XCTAssertEqual(legacy.daily.commissionIDs, ["study_day", "clean_day"])
        XCTAssertEqual(legacy.daily.taskProgress, ["feed_twice": 1])
        XCTAssertEqual(legacy.daily.taskClaimed, ["work_once"])
        XCTAssertEqual(legacy.daily.repeatableDone, ["reading"])
        let backfilled = legacy.daily
        GameRules.refreshDailyIfNeeded(&legacy, at: base, calendar: TestCalendar.utc)
        XCTAssertEqual(legacy.daily, backfilled)
    }

    func testWeeklyRefreshResetsOnMondayAndKeepsWithinWeek() {
        let base = TideDates.base
        let monday = base.addingTimeInterval(-374400)
        let sundayLate = base.addingTimeInterval(2 * 86400 + 15 * 3600)
        let nextMonday = base.addingTimeInterval(64 * 3600)
        XCTAssertEqual(GameRules.weekKey(for: monday, calendar: TestCalendar.utc), "2027-01-11")
        XCTAssertEqual(GameRules.weekKey(for: sundayLate, calendar: TestCalendar.utc), "2027-01-11")
        XCTAssertEqual(GameRules.weekKey(for: nextMonday, calendar: TestCalendar.utc), "2027-01-18")

        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        XCTAssertEqual(state.weekly, WeeklyState(weekKey: "2027-01-11"))
        state.weekly.progress["weekly_work"] = 3
        state.weekly.claimed = ["weekly_study"]
        GameRules.refreshWeeklyIfNeeded(&state, at: sundayLate, calendar: TestCalendar.utc)
        XCTAssertEqual(state.weekly.progress, ["weekly_work": 3])
        XCTAssertEqual(state.weekly.claimed, ["weekly_study"])
        GameRules.refreshWeeklyIfNeeded(&state, at: nextMonday, calendar: TestCalendar.utc)
        XCTAssertEqual(state.weekly, WeeklyState(weekKey: "2027-01-18"))

        var evaluated = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        evaluated.weekly.progress["weekly_work"] = 2
        GameRules.evaluateProgress(&evaluated, at: nextMonday, calendar: TestCalendar.utc)
        XCTAssertEqual(evaluated.weekly, WeeklyState(weekKey: "2027-01-18"))
    }

    func testCommissionProgressAccumulatesAllActionsAndCaps() {
        let base = TideDates.base
        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        state.daily.commissionIDs = DailyCommissionCatalog.commissions.map(\.id)
        state.inventory = ["seaweed_seed": 10, "soap": 5, "ball": 5]

        for _ in 0..<4 {
            state.stats.satiety = 10
            XCTAssertNil(GameRules.feed(&state, itemID: "seaweed_seed", at: base, calendar: TestCalendar.utc))
        }
        XCTAssertEqual(state.daily.commissionProgress["feast_day"], 3)

        for _ in 0..<3 {
            state.stats.cleanliness = 10
            XCTAssertNil(GameRules.bath(&state, itemID: "soap", at: base, calendar: TestCalendar.utc))
        }
        XCTAssertEqual(state.daily.commissionProgress["clean_day"], 2)

        for _ in 0..<3 {
            state.stats.energy = 80
            XCTAssertNil(GameRules.play(&state, itemID: "ball", at: base, calendar: TestCalendar.utc))
        }
        XCTAssertEqual(state.daily.commissionProgress["play_day"], 2)

        state.stats = PetStats()
        for _ in 0..<2 {
            state.stats.energy = 100
            XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: base, calendar: TestCalendar.utc))
            GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc)
        }
        XCTAssertEqual(state.daily.commissionProgress["part_time"], 2)

        XCTAssertNil(GameRules.startCourse(&state, id: "primary_school", at: base, calendar: TestCalendar.utc))
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc)
        XCTAssertNil(GameRules.startCourse(&state, id: "reading", at: base, calendar: TestCalendar.utc))
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc)
        XCTAssertEqual(state.daily.commissionProgress["study_day"], 2)
        XCTAssertEqual(state.currency, 30)

        state.stats.energy = 80
        XCTAssertNil(GameRules.startAdventure(&state, id: "shoal_walk", at: base, calendar: TestCalendar.utc))
        GameRules.advance(
            &state, by: 3600, floor: 0, startingAt: base, calendar: TestCalendar.utc,
            random: StubRandomSource([20, 0])
        )
        XCTAssertEqual(state.daily.commissionProgress["travel_day"], 1)
        XCTAssertEqual(state.daily.commissionProgress, [
            "part_time": 2, "study_day": 2, "travel_day": 1,
            "feast_day": 3, "clean_day": 2, "play_day": 2
        ])
        for commission in DailyCommissionCatalog.commissions {
            XCTAssertTrue(GameRules.canClaimCommission(state, id: commission.id))
        }
    }

    func testWeeklyProgressAccumulatesAndClaims() {
        let base = TideDates.base
        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        state.currency = 1000

        for offset in 0..<5 {
            let startAt = base.addingTimeInterval(Double(offset) * 1800)
            state.stats.energy = 100
            XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: startAt, calendar: TestCalendar.utc))
            GameRules.advance(&state, by: 1800, floor: 0, startingAt: startAt, calendar: TestCalendar.utc)
        }
        let courseOffsets: [Double] = [9000, 10800, 12600]
        let courseIDs = ["primary_school", "reading", "swimming"]
        for (offset, id) in zip(courseOffsets, courseIDs) {
            let startAt = base.addingTimeInterval(offset)
            XCTAssertNil(GameRules.startCourse(&state, id: id, at: startAt, calendar: TestCalendar.utc))
            GameRules.advance(&state, by: 1800, floor: 0, startingAt: startAt, calendar: TestCalendar.utc)
        }
        let adventureStart = base.addingTimeInterval(14400)
        state.stats.energy = 80
        XCTAssertNil(GameRules.startAdventure(&state, id: "shoal_walk", at: adventureStart, calendar: TestCalendar.utc))
        GameRules.advance(
            &state, by: 3600, floor: 0, startingAt: adventureStart, calendar: TestCalendar.utc,
            random: StubRandomSource([20, 0])
        )

        XCTAssertEqual(state.weekly.weekKey, "2027-01-11")
        XCTAssertEqual(state.weekly.progress, [
            "weekly_work": 5, "weekly_study": 3, "weekly_adventure": 1
        ])
        XCTAssertEqual(state.currency, 1005)
        XCTAssertEqual(state.growthXp, 70)

        let claimTime = base.addingTimeInterval(18000)
        XCTAssertNil(GameRules.claimWeeklyGoal(&state, id: "weekly_work", at: claimTime, calendar: TestCalendar.utc))
        XCTAssertEqual(state.currency, 1065)
        XCTAssertEqual(state.growthXp, 85)
        XCTAssertEqual(state.weekly.claimed, ["weekly_work"])
        XCTAssertFalse(GameRules.canClaimWeeklyGoal(state, id: "weekly_work"))
        XCTAssertEqual(
            GameRules.claimWeeklyGoal(&state, id: "weekly_work", at: claimTime, calendar: TestCalendar.utc),
            .alreadyClaimed
        )
        XCTAssertEqual(
            GameRules.claimWeeklyGoal(&state, id: "nope", at: claimTime, calendar: TestCalendar.utc),
            .unknownItem
        )
        XCTAssertNil(GameRules.claimWeeklyGoal(&state, id: "weekly_study", at: claimTime, calendar: TestCalendar.utc))
        XCTAssertEqual(state.currency, 1105)
        XCTAssertEqual(state.growthXp, 100)
        XCTAssertNil(
            GameRules.claimWeeklyGoal(&state, id: "weekly_adventure", at: claimTime, calendar: TestCalendar.utc)
        )
        XCTAssertEqual(state.currency, 1145)
        XCTAssertEqual(state.growthXp, 110)

        var partial = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        partial.weekly.progress["weekly_work"] = 4
        XCTAssertFalse(GameRules.canClaimWeeklyGoal(partial, id: "weekly_work"))
        XCTAssertEqual(
            GameRules.claimWeeklyGoal(&partial, id: "weekly_work", at: base, calendar: TestCalendar.utc),
            .taskNotComplete
        )
    }

    func testCommissionClaimValidationAndEvents() {
        let base = TideDates.base
        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        state.daily = DailyState(
            date: "2027-01-15",
            commissionIDs: ["part_time", "feast_day"],
            commissionProgress: ["part_time": 2]
        )
        XCTAssertEqual(
            GameRules.claimCommission(&state, id: "nope", at: base, calendar: TestCalendar.utc),
            .unknownItem
        )
        XCTAssertEqual(
            GameRules.claimCommission(&state, id: "study_day", at: base, calendar: TestCalendar.utc),
            .unknownItem
        )
        XCTAssertFalse(GameRules.canClaimCommission(state, id: "feast_day"))
        XCTAssertEqual(
            GameRules.claimCommission(&state, id: "feast_day", at: base, calendar: TestCalendar.utc),
            .taskNotComplete
        )
        XCTAssertTrue(GameRules.canClaimCommission(state, id: "part_time"))
        XCTAssertTrue(GameRules.hasClaimableCommission(state))

        let log = GameEventLog()
        let snapshot = state
        XCTAssertNil(GameRules.claimCommission(&state, id: "part_time", at: base, calendar: TestCalendar.utc, log: log))
        XCTAssertEqual(state.currency, 130)
        XCTAssertEqual(state.growthXp, 8)
        XCTAssertEqual(state.daily.commissionClaimed, ["part_time"])
        XCTAssertFalse(GameRules.canClaimCommission(state, id: "part_time"))
        XCTAssertEqual(
            GameRules.claimCommission(&state, id: "part_time", at: base, calendar: TestCalendar.utc),
            .alreadyClaimed
        )
        GameRules.recordProgressEvents(before: snapshot, after: state, at: base, log: log)
        XCTAssertEqual(log.events, [.commissionClaimed(commissionID: "part_time")])
        XCTAssertEqual(GameEvent.commissionClaimed(commissionID: "part_time").toastText, "领取「兼职日」奖励")
        XCTAssertEqual(GameEvent.commissionClaimed(commissionID: "part_time").soundEffect, .claim)
    }

    func testCommissionAndWeeklyRefreshThroughHooksAndEvaluateProgress() {
        let base = TideDates.base
        let jan14 = base.addingTimeInterval(-86400)
        let jan15 = base
        let nextMonday = base.addingTimeInterval(64 * 3600)
        var state = GameState(createdAt: jan14, petName: "小龟", calendar: TestCalendar.utc)
        XCTAssertEqual(state.daily.commissionIDs, ["part_time", "feast_day"])
        XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: jan14, calendar: TestCalendar.utc))
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: jan14, calendar: TestCalendar.utc)
        XCTAssertEqual(state.daily.commissionProgress["part_time"], 1)
        XCTAssertEqual(state.weekly.progress["weekly_work"], 1)
        XCTAssertEqual(state.daily.date, "2027-01-14")

        GameRules.incrementCommissionProgress(&state, action: .work, at: jan15, calendar: TestCalendar.utc)
        XCTAssertEqual(state.daily.date, "2027-01-15")
        XCTAssertEqual(state.daily.commissionIDs, ["study_day", "clean_day"])
        XCTAssertTrue(state.daily.commissionProgress.isEmpty)
        XCTAssertEqual(state.weekly.progress["weekly_work"], 1)

        state.weekly.claimed = ["weekly_study"]
        XCTAssertEqual(
            GameRules.claimWeeklyGoal(&state, id: "weekly_study", at: nextMonday, calendar: TestCalendar.utc),
            .taskNotComplete
        )
        XCTAssertEqual(state.weekly.weekKey, "2027-01-18")
        XCTAssertTrue(state.weekly.claimed.isEmpty)
        XCTAssertTrue(state.weekly.progress.isEmpty)
        GameRules.incrementWeeklyProgress(&state, action: .work, at: nextMonday, calendar: TestCalendar.utc)
        XCTAssertEqual(state.weekly.weekKey, "2027-01-18")
        XCTAssertEqual(state.weekly.progress["weekly_work"], 1)
    }

    func testCommissionAndWeeklyRewardsIgnoreTideAndHomeBonuses() {
        let tideDate = TideDates.date(for: .workShells)
        var state = GameState(createdAt: tideDate, petName: "小龟", calendar: TestCalendar.utc)
        state.homeLevel = 5
        state.daily = DailyState(
            date: GameRules.dayKey(for: tideDate, calendar: TestCalendar.utc),
            commissionIDs: ["part_time"],
            commissionProgress: ["part_time": 2]
        )
        state.weekly = WeeklyState(
            weekKey: GameRules.weekKey(for: tideDate, calendar: TestCalendar.utc),
            progress: ["weekly_work": 5]
        )
        XCTAssertNil(GameRules.claimCommission(&state, id: "part_time", at: tideDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.currency, 130)
        XCTAssertEqual(state.growthXp, 8)
        XCTAssertNil(GameRules.claimWeeklyGoal(&state, id: "weekly_work", at: tideDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.currency, 190)
        XCTAssertEqual(state.growthXp, 23)
    }

    func testHasClaimableTaskCombinesAllThreeSources() {
        let base = TideDates.base
        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        XCTAssertFalse(GameRules.hasClaimableTask(state))

        state.daily.taskProgress["work_once"] = 1
        XCTAssertTrue(GameRules.hasClaimableTask(state))
        state.daily.taskClaimed = ["work_once"]
        XCTAssertFalse(GameRules.hasClaimableTask(state))

        state.daily.commissionIDs = ["part_time"]
        state.daily.commissionProgress["part_time"] = 2
        XCTAssertTrue(GameRules.hasClaimableCommission(state))
        XCTAssertFalse(GameRules.hasClaimableWeeklyGoal(state))
        XCTAssertTrue(GameRules.hasClaimableTask(state))
        state.daily.commissionClaimed = ["part_time"]
        XCTAssertFalse(GameRules.hasClaimableTask(state))

        state.weekly.progress["weekly_adventure"] = 1
        XCTAssertTrue(GameRules.hasClaimableWeeklyGoal(state))
        XCTAssertTrue(GameRules.hasClaimableTask(state))
        state.weekly.claimed = ["weekly_adventure"]
        XCTAssertFalse(GameRules.hasClaimableTask(state))
    }
}
```

- [ ] **Step 2: 运行测试确认失败**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/QuestTests`
Expected: 编译失败（`GameRules.incrementCommissionProgress`、`claimCommission`、`.commissionClaimed` 等未定义）。

- [ ] **Step 3: 实现委托 / 周常规则、钩子与事件**

1. 新建 `VirtualPet/VirtualPet/Domain/GameRules+Quests.swift`：

```swift
import Foundation

nonisolated extension GameRules {
    static func incrementCommissionProgress(
        _ state: inout GameState,
        action: QuestAction,
        by amount: Int = 1,
        at now: Date,
        calendar: Calendar = .current
    ) {
        refreshDailyIfNeeded(&state, at: now, calendar: calendar)
        for id in state.daily.commissionIDs {
            guard let commission = DailyCommissionCatalog.commission(id: id),
                  commission.action == action else { continue }
            let current = state.daily.commissionProgress[id] ?? 0
            state.daily.commissionProgress[id] = min(commission.target, current + amount)
        }
    }

    static func incrementWeeklyProgress(
        _ state: inout GameState,
        action: QuestAction,
        by amount: Int = 1,
        at now: Date,
        calendar: Calendar = .current
    ) {
        refreshWeeklyIfNeeded(&state, at: now, calendar: calendar)
        for goal in WeeklyGoalCatalog.goals where goal.action == action {
            let current = state.weekly.progress[goal.id] ?? 0
            state.weekly.progress[goal.id] = min(goal.target, current + amount)
        }
    }

    static func canClaimCommission(_ state: GameState, id: String) -> Bool {
        guard let commission = DailyCommissionCatalog.commission(id: id),
              state.daily.commissionIDs.contains(id) else { return false }
        return (state.daily.commissionProgress[id] ?? 0) >= commission.target
            && !state.daily.commissionClaimed.contains(id)
    }

    static func hasClaimableCommission(_ state: GameState) -> Bool {
        state.daily.commissionIDs.contains { canClaimCommission(state, id: $0) }
    }

    static func canClaimWeeklyGoal(_ state: GameState, id: String) -> Bool {
        guard let goal = WeeklyGoalCatalog.goal(id: id) else { return false }
        return (state.weekly.progress[id] ?? 0) >= goal.target
            && !state.weekly.claimed.contains(id)
    }

    static func hasClaimableWeeklyGoal(_ state: GameState) -> Bool {
        WeeklyGoalCatalog.goals.contains { canClaimWeeklyGoal(state, id: $0.id) }
    }

    static func hasClaimableTask(_ state: GameState) -> Bool {
        hasClaimableDailyTask(state) || hasClaimableCommission(state) || hasClaimableWeeklyGoal(state)
    }

    static func claimCommission(
        _ state: inout GameState,
        id: String,
        at now: Date,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        refreshDailyIfNeeded(&state, at: now, calendar: calendar)
        guard let commission = DailyCommissionCatalog.commission(id: id),
              state.daily.commissionIDs.contains(id) else { return .unknownItem }
        guard !state.daily.commissionClaimed.contains(id) else { return .alreadyClaimed }
        guard (state.daily.commissionProgress[id] ?? 0) >= commission.target else { return .taskNotComplete }
        state.daily.commissionClaimed.append(id)
        state.currency += commission.rewardShells
        state.growthXp += commission.rewardGrowth
        evaluateProgress(&state, at: now, calendar: calendar, log: log)
        return nil
    }

    static func claimWeeklyGoal(
        _ state: inout GameState,
        id: String,
        at now: Date,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        refreshWeeklyIfNeeded(&state, at: now, calendar: calendar)
        guard let goal = WeeklyGoalCatalog.goal(id: id) else { return .unknownItem }
        guard !state.weekly.claimed.contains(id) else { return .alreadyClaimed }
        guard (state.weekly.progress[id] ?? 0) >= goal.target else { return .taskNotComplete }
        state.weekly.claimed.append(id)
        state.currency += goal.rewardShells
        state.growthXp += goal.rewardGrowth
        evaluateProgress(&state, at: now, calendar: calendar, log: log)
        return nil
    }
}
```

2. 进度钩子：
   - `GameRules+Time.swift` `completeJob`：在 `incrementDailyProgress(&state, taskID: "work_once", by: 1, at: now, calendar: calendar)` 后加两行：

```swift
        incrementCommissionProgress(&state, action: .work, by: 1, at: now, calendar: calendar)
        incrementWeeklyProgress(&state, action: .work, by: 1, at: now, calendar: calendar)
```

   - `GameRules+Time.swift` `completeCourse`：在 `incrementDailyProgress(&state, taskID: "study_once", by: 1, at: now, calendar: calendar)` 后加两行：

```swift
        incrementCommissionProgress(&state, action: .study, by: 1, at: now, calendar: calendar)
        incrementWeeklyProgress(&state, action: .study, by: 1, at: now, calendar: calendar)
```

   - `GameRules+Time.swift` `completeAdventure`：在 `state.counters.adventure += 1` 后加两行：

```swift
        incrementCommissionProgress(&state, action: .adventure, by: 1, at: now, calendar: calendar)
        incrementWeeklyProgress(&state, action: .adventure, by: 1, at: now, calendar: calendar)
```

   - `GameRules+Actions.swift` `feed`：在 `incrementDailyProgress(&state, taskID: "feed_twice", by: 1, at: now, calendar: calendar)` 后加：

```swift
        incrementCommissionProgress(&state, action: .feed, by: 1, at: now, calendar: calendar)
```

   - `GameRules+Actions.swift` `bath`：在 `state.counters.bath += 1` 后加：

```swift
        incrementCommissionProgress(&state, action: .bath, by: 1, at: now, calendar: calendar)
```

   - `GameRules+Actions.swift` `play`：在 `state.counters.play += 1` 后加：

```swift
        incrementCommissionProgress(&state, action: .play, by: 1, at: now, calendar: calendar)
```

3. `GameEvents.swift`：
   - `case jobStarUp(...)` 后新增：

```swift
    case commissionClaimed(commissionID: String)
    case weeklyGoalClaimed(goalID: String)
```

   - `toastText` 在 `.jobStarUp` 分支后新增：

```swift
        case .commissionClaimed(let commissionID):
            let name = DailyCommissionCatalog.commission(id: commissionID)?.name ?? commissionID
            return "领取「\(name)」奖励"
        case .weeklyGoalClaimed(let goalID):
            let name = WeeklyGoalCatalog.goal(id: goalID)?.name ?? goalID
            return "领取「\(name)」奖励"
```

   - `soundEffect`：`.claim` 分支列表加入 `.commissionClaimed, .weeklyGoalClaimed`（与 `.dailyTaskClaimed` 同组）。

4. `GameRules+Progress.swift`：`recordProgressEvents` 在岗位升星循环后新增：

```swift
        for commissionID in after.daily.commissionClaimed where !before.daily.commissionClaimed.contains(commissionID) {
            log.record(.commissionClaimed(commissionID: commissionID))
        }
        for goalID in after.weekly.claimed where !before.weekly.claimed.contains(goalID) {
            log.record(.weeklyGoalClaimed(goalID: goalID))
        }
```

- [ ] **Step 4: 运行测试确认通过**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests`
Expected: `** TEST SUCCEEDED **`，171 个用例全部通过（162 + 9）。注意：已有测试中 `GameStoreEventsTests.testTickEmitsJobCompletionEventsAndDailyClaim` 等若因 `part_time` / `weekly_work` 达成出现意外事件，检查是否误将 hooks 放入不该放的位置；本阶段事件只在领取时生成（`recordProgressEvents`），进度累计不产生 toast。

- [ ] **Step 5: 提交**

```bash
git add VirtualPet/VirtualPet/Domain/GameRules+Quests.swift VirtualPet/VirtualPet/Domain/GameRules+Time.swift VirtualPet/VirtualPet/Domain/GameRules+Actions.swift VirtualPet/VirtualPet/Domain/GameRules+Progress.swift VirtualPet/VirtualPet/Domain/GameEvents.swift VirtualPet/VirtualPetTests/QuestTests.swift
git commit -m "feat: 实现每日委托与周常目标进度及领取规则"
```

### Task 9: GameStore 红点综合与任务页展示

**Files:**
- Modify: `VirtualPet/VirtualPet/Store/GameStore.swift`
- Modify: `VirtualPet/VirtualPet/Features/Tasks/TasksView.swift`
- Test: `VirtualPet/VirtualPetTests/GameStoreEventsTests.swift`

- [ ] **Step 1: 写失败测试（追加到 `GameStoreEventsTests.swift` 类末尾）**

在 `testHasClaimableTaskRewardTracksCompletionClaimAndReset` 之后、类结束 `}` 之前新增：

```swift
    func testClaimCommissionAndWeeklyGoalEmitToastAndSound() {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.lastUpdatedAt = base
        saved.daily = DailyState(
            date: GameRules.dayKey(for: base),
            commissionIDs: ["part_time"],
            commissionProgress: ["part_time": 2]
        )
        saved.weekly = WeeklyState(
            weekKey: GameRules.weekKey(for: base),
            progress: ["weekly_work": 5]
        )
        let store = GameStore(clock: TestClock(base), repository: InMemorySaveRepository(.loaded(saved)))
        store.toasts.forEach { store.dismissToast($0.id) }
        var sounds: [SoundEffect] = []
        store.onSound = { sounds.append($0) }

        XCTAssertTrue(store.hasClaimableTaskReward)
        XCTAssertTrue(store.canClaimCommission("part_time"))
        XCTAssertTrue(store.claimCommission(id: "part_time"))
        XCTAssertEqual(store.state?.currency, 130)
        XCTAssertEqual(store.state?.growthXp, 8)
        XCTAssertEqual(store.toasts.map(\.text), ["领取「兼职日」奖励"])
        XCTAssertEqual(sounds, [.claim])
        XCTAssertFalse(store.canClaimCommission("part_time"))
        XCTAssertTrue(store.hasClaimableTaskReward)

        store.toasts.forEach { store.dismissToast($0.id) }
        XCTAssertTrue(store.canClaimWeeklyGoal("weekly_work"))
        XCTAssertTrue(store.claimWeeklyGoal(id: "weekly_work"))
        XCTAssertEqual(store.state?.currency, 190)
        XCTAssertEqual(store.state?.growthXp, 23)
        XCTAssertEqual(store.toasts.map(\.text), ["领取「完成 5 次打工」奖励"])
        XCTAssertEqual(sounds, [.claim, .claim])
        XCTAssertFalse(store.hasClaimableTaskReward)
    }
```

注意：该测试使用 `GameStore` 默认的 `.current` 日历，`dayKey` / `weekKey` 也须用默认日历（与 store 的 `clock.now` 一致），不要传 `TestCalendar.utc`。

- [ ] **Step 2: 运行测试确认失败**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/GameStoreEventsTests`
Expected: 编译失败（`GameStore` 无 `canClaimCommission` / `claimCommission` / `canClaimWeeklyGoal` / `claimWeeklyGoal`）。

- [ ] **Step 3: 实现 Store 意图与任务页**

1. `GameStore.swift`：
   - `hasClaimableTaskReward` 改为：

```swift
    var hasClaimableTaskReward: Bool {
        state.map { GameRules.hasClaimableTask($0) } ?? false
    }
```

   - `canClaimDailyTask` 后新增：

```swift
    func canClaimCommission(_ id: String) -> Bool {
        state.map { GameRules.canClaimCommission($0, id: id) } ?? false
    }

    func canClaimWeeklyGoal(_ id: String) -> Bool {
        state.map { GameRules.canClaimWeeklyGoal($0, id: id) } ?? false
    }
```

   - `claimDailyTask` 后新增：

```swift
    @discardableResult
    func claimCommission(id: String) -> Bool {
        mutate { state, now, log in GameRules.claimCommission(&state, id: id, at: now, log: log) }
    }

    @discardableResult
    func claimWeeklyGoal(id: String) -> Bool {
        mutate { state, now, log in GameRules.claimWeeklyGoal(&state, id: id, at: now, log: log) }
    }
```

2. `TasksView.swift`：
   - 将 `content` 与 `dailyCard`（第 15–88 行）整体替换为：

```swift
    private func content(_ state: GameState) -> some View {
        VStack(spacing: 0) {
            GamePageHeader(title: "任务")
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    GameSectionTitle(title: "日常任务")
                    ForEach(TaskCatalog.dailyTasks) { task in
                        dailyCard(task, state: state)
                    }
                    GameSectionTitle(title: "今日委托")
                        .padding(.top, 6)
                    ForEach(state.daily.commissionIDs.compactMap { DailyCommissionCatalog.commission(id: $0) }) { commission in
                        commissionCard(commission, state: state)
                    }
                    GameSectionTitle(title: "本周目标")
                        .padding(.top, 6)
                    ForEach(WeeklyGoalCatalog.goals) { goal in
                        weeklyGoalCard(goal, state: state)
                    }
                    GameSectionTitle(
                        title: "新手任务链",
                        trailing: "\(state.onboarding.step)/\(TaskCatalog.onboardingStepCount)"
                    )
                    .padding(.top, 6)
                    ForEach(TaskCatalog.onboardingSteps) { step in
                        onboardingCard(step, state: state)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: - 日常任务 / 每日委托 / 周常目标

    private func dailyCard(_ task: DailyTaskDefinition, state: GameState) -> some View {
        let progress = min(task.target, state.daily.taskProgress[task.id] ?? 0)
        let claimed = state.daily.taskClaimed.contains(task.id)
        let claimable = store.canClaimDailyTask(task.id)
        return questCard(
            symbol: task.symbolName,
            tint: claimed ? GameTheme.leaf : GameTheme.goldDeep,
            title: task.name,
            subtitle: "\(task.detail) · \(task.rewardText)",
            progress: progress,
            target: task.target,
            claimed: claimed,
            claimable: claimable
        ) {
            _ = store.claimDailyTask(id: task.id)
        }
    }

    private func commissionCard(_ commission: DailyCommissionDefinition, state: GameState) -> some View {
        let progress = min(commission.target, state.daily.commissionProgress[commission.id] ?? 0)
        let claimed = state.daily.commissionClaimed.contains(commission.id)
        let claimable = store.canClaimCommission(commission.id)
        return questCard(
            symbol: commission.symbolName,
            tint: claimed ? GameTheme.leaf : GameTheme.primary,
            title: commission.name,
            subtitle: "\(commission.detail) · \(commission.rewardText)",
            progress: progress,
            target: commission.target,
            claimed: claimed,
            claimable: claimable
        ) {
            _ = store.claimCommission(id: commission.id)
        }
    }

    private func weeklyGoalCard(_ goal: WeeklyGoalDefinition, state: GameState) -> some View {
        let progress = min(goal.target, state.weekly.progress[goal.id] ?? 0)
        let claimed = state.weekly.claimed.contains(goal.id)
        let claimable = store.canClaimWeeklyGoal(goal.id)
        return questCard(
            symbol: goal.symbolName,
            tint: claimed ? GameTheme.leaf : GameTheme.lilac,
            title: goal.name,
            subtitle: goal.rewardText,
            progress: progress,
            target: goal.target,
            claimed: claimed,
            claimable: claimable
        ) {
            _ = store.claimWeeklyGoal(id: goal.id)
        }
    }

    private func questCard(
        symbol: String,
        tint: Color,
        title: String,
        subtitle: String,
        progress: Int,
        target: Int,
        claimed: Bool,
        claimable: Bool,
        onClaim: @escaping () -> Void
    ) -> some View {
        GameCard(padding: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    GameIconBadge(symbol: symbol, tint: tint)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.game(15, weight: .bold))
                            .foregroundStyle(GameTheme.textPrimary)
                        Text(subtitle)
                            .font(.gameCaption)
                            .foregroundStyle(GameTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 4)
                    Text("\(progress)/\(target)")
                        .font(.game(13, weight: .bold))
                        .foregroundStyle(GameTheme.textSecondary)
                        .monospacedDigit()
                }
                HStack(spacing: 10) {
                    GameProgressBar(
                        progress: Double(progress) / Double(max(1, target)),
                        tint: progress >= target ? GameTheme.leaf : GameTheme.primary,
                        height: 8
                    )
                    if claimed {
                        Text("已领取")
                            .font(.game(12, weight: .bold))
                            .foregroundStyle(GameTheme.leafDeep)
                    } else {
                        Button("领取", action: onClaim)
                            .buttonStyle(GamePrimaryButtonStyle(fontSize: 13))
                            .disabled(!claimable)
                    }
                }
            }
        }
    }
```

   - `onboardingCard`、`stepIcon`、`stepTint` 保持不动。

- [ ] **Step 4: 运行测试与编译确认通过**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests`
Expected: `** TEST SUCCEEDED **`，172 个用例全部通过（171 + 1）。
Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build`
Expected: `** BUILD SUCCEEDED **`（0 警告）。若已有测试因红点综合或新任务钩子失败，先核实失败断言是否与 spec 第 13/14 条冲突，不得直接放宽断言。

- [ ] **Step 5: 提交**

```bash
git add VirtualPet/VirtualPet/Store/GameStore.swift VirtualPet/VirtualPet/Features/Tasks/TasksView.swift VirtualPet/VirtualPetTests/GameStoreEventsTests.swift
git commit -m "feat: 任务页展示每日委托与周常目标并扩展可领取红点"
```

---

### Task 10: 全量验证、文档回写与规格核对

**Files:**
- Modify: `docs/architecture.md`
- Modify: `AGENTS.md`
- Modify: `.qoder/rules/00-project-overview.md`

- [ ] **Step 1: 全量编译与单元测试**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build`
Expected: `** BUILD SUCCEEDED **`（0 警告）。
Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests`
Expected: `** TEST SUCCEEDED **`，172 个用例、0 失败、0 跳过。若实际数量与 172 不符或出现失败，先定位修复再继续；禁止把未验证的数字写入文档。

- [ ] **Step 2: 回写 `docs/architecture.md` 测试与偏差表**

1. 「测试与验证」表：
   - 在 `GameRulesProgressTests.swift` 行后插入 4 行：

```markdown
| `VirtualPet/VirtualPetTests/TodayTideTests.swift` | 潮汐顺序与文案、按本地日期轮换、`dayNumber` / `weekKey`、照料潮 / 冒险潮结算、潮汐不作用项 | 6 |
| `VirtualPet/VirtualPetTests/CoursePacingTests.swift` | 学费优惠潮、复读课每日 1 次、复读潮翻倍、按完成日期判定、属性满级优先 | 6 |
| `VirtualPet/VirtualPetTests/JobProficiencyTests.swift` | 星级与文案、按完成前次数计星、取整、与潮汐 / 家园叠乘顺序、升星事件 | 6 |
| `VirtualPet/VirtualPetTests/QuestTests.swift` | 委托 / 周常目录与选取、刷新与旧档补齐、进度累计与封顶、领取校验与事件、刷新钩子、不受潮汐 / 家园影响、红点综合 | 9 |
```

   - `GameStoreEventsTests.swift` 行改为：

```markdown
| `VirtualPet/VirtualPetTests/GameStoreEventsTests.swift` | 事件 → toast / 音效映射、生病与治愈、日常领取、失败意图仍产生进度事件、清档失败保留状态并提示、任务可领取状态推导（完成 / 领取 / 重置）、委托 / 周常领取事件与红点 | 10 |
```

   - `TestSupport.swift` 行改为：

```markdown
| `VirtualPet/VirtualPetTests/TestSupport.swift` | 测试替身：`TestClock`、`InMemorySaveRepository`（可设 `failsSave` / `failsClear` 模拟写入 / 清档失败）、`SaveStubError`、`TestCalendar`、`StubRandomSource`、`TideDates`（潮汐 / 委托 / 周几测试日期） | — |
```

   - 合计行改为 `单元测试合计 **172** 个（2026-12-21 实测：0 失败，0 跳过）。`
   - 预期行改为 `预期：`** BUILD SUCCEEDED **`（0 警告）且 `** TEST SUCCEEDED **`（172 个单元测试，0 失败）。UI 测试仅在用户明确要求时运行；模拟器人工验收由用户完成。`

2. §6 偏差表：
   - 「测试数量」行改为：

```markdown
| 测试数量 | M1 预估 34 个 | 现共 172 个单元测试（M1 49 个 + M2 / M3 / M4 新增 63 个 + 忙碌动画映射 7 个 + 商店详情与二次确认 5 个 + 离线自动入睡 6 个 + 轻交互阈值 4 个 + 存档失败提示 1 个 + 评审修复 6 个 + 新手链提前完成补记 3 个 + 任务可领取红点 2 个 + 节奏校准与轻量玩法 28 个 − 已删除模板占位 2 个），全部通过 |
```

   - 表格末尾新增一行：

```markdown
| 节奏校准与轻量玩法 | 试玩反馈 2 天解锁最高学历与岗位 | 2026-12-21 已按评审通过的规格实现：属性门槛前置、可重复课每门每日 1 次、学费 100 / 280 / 1200 / 2400 / 800 / 800、家园 Lv2–Lv5 300 / 1000 / 3000 / 15000、岗位熟练度星级、今日潮汐 8 条、每日委托 2 条、周常目标 3 条；旧档不回退不补偿；新增 28 个单测；模拟器人工验收待用户完成 |
```

- [ ] **Step 3: 回写 `AGENTS.md` 与 `.qoder/rules/00-project-overview.md`**

两文件各做两处替换（当前各出现 1 次）：
1. `144 项单元测试` → `172 项单元测试`。
2. `日常任务可领取时底部「任务」Tab 红点提醒（2026-12-21，待人工验收）` → `日常任务可领取时底部「任务」Tab 红点提醒（2026-12-21，待人工验收）、节奏校准与轻量玩法（属性门槛前置、复读课每日限次、学费与家园费用重定、岗位熟练度星级、今日潮汐、每日委托、周常目标，2026-12-21，待人工验收）`。

- [ ] **Step 4: 对照 spec 逐条验收**

重新阅读 `docs/superpowers/specs/2026-12-16-virtualpet-game-design.md` 第 13 / 14 条（节奏校准与轻量玩法验收清单），逐条对照代码与测试核对：
- 学历 / 岗位属性门槛前置（中学 / 大学 / 研究生 / 深海考察队长）；学费 100 / 280 / 1200 / 2400 / 800 / 800；家园 Lv2–Lv5 300 / 1000 / 3000 / 15000；
- 可重复课每门每日 1 次（报名计入、跨日恢复、`.alreadyStudiedToday`、卡片「今日已上」）；
- 岗位熟练度星级（每 5 次 1 星、5 星封顶、完成前次数计星、与潮汐 / 家园叠乘顺序、升星 toast 无音效、GrowthView 熟练度行）；
- 今日潮汐 8 条（宠物页 HUD 今日潮汐小字、打工 / 冒险 / 学费 / 复读 / 照料生效点与叠乘顺序、不作用清单）；
- 每日委托 2 条 / 天（目录 6 条、确定性选取、进度累计与封顶、领取校验、TasksView「今日委托」节）；
- 周常目标 3 条（周一重置、领取校验、TasksView「本周目标」节）；
- 任务 Tab 红点综合三类（日常 / 委托 / 周常；全部领取或跨日 / 跨周刷新后消失）；
- 旧档兼容（不补偿、不回退、补属性即可继续；缺字段默认补齐；同日缺委托 ID 自动补齐）。

发现缺口先补齐（补测试 + 实现）并重新跑全量单测，再继续下一步；不得只以编译 / 测试通过冒充验收。

- [ ] **Step 5: 提交文档**

```bash
git add docs/architecture.md AGENTS.md .qoder/rules/00-project-overview.md
git commit -m "docs: 回写架构文档与项目状态（节奏校准与轻量玩法）"
```
