# 丸子龟（VirtualPet）数据模型与规则实现事实源（M1–M4 + 节奏校准与轻量玩法）

- 状态：M1–M4 均已实现（M4 设置与音频亦已落地）；本文件记录当前代码的实际实现，以实际代码为准；节奏校准与轻量玩法（岗位熟练度 / 今日潮汐 / 每日委托 / 周常目标 / 复读课每日限次）已实现（2026-12-21）；短时长活动单元（全部活动 30 分钟、学历课短课链、冒险累计必掉、岗位 10 次/星、周常与成就目标按单元计数）已实现（2026-12-28）；活动次数选择与取消剩余次数（`activityTotalCount` / `activityRemainingCount`、次数上限模拟、批次续接、取消剩余）已实现（2026-12-29）；活动预约执行队列（`activityQueue` 字段、轮到时模拟校验、自动开始与失败清空、离线自动执行、成长页预约行与逐项取消）已实现（2026-12-30）
- 适用范围：存档结构 `schemaVersion = 1`（M2/M3 新字段全部按「缺字段补默认」向后兼容，不升级版本号），对应代码 `VirtualPet/VirtualPet/Domain/`、`Services/SaveRepository.swift`、`Services/SettingsRepository.swift`、`Services/AudioController.swift`、`Store/GameStore.swift`、`Store/SettingsStore.swift`
- 与需求规格的关系：需求（玩法、数值基线、验收标准）的唯一事实源是 `docs/superpowers/specs/2026-12-16-virtualpet-game-design.md`；本文件记录**当前代码的实际实现**（字段、默认值、解码兜底、规则数值、目录表）。字段或结构变更须先更新本文件，再改代码
- 架构与分层见 `docs/architecture.md`

---

## 1. `GameState` JSON 字段表

`GameState`、`PetStats` 及子模型定义于 `Domain/GameState.swift`、`Domain/GameStateModels.swift`，均为 `nonisolated` 值类型并实现 `Codable, Equatable`。

### 1.1 顶层字段

| 字段 | 类型 | 默认值（新建档） | 解码行为（`init(from:)`） |
|------|------|------------------|---------------------------|
| `schemaVersion` | `Int` | `1` | `decodeIfPresent ?? 1`；读档时先由 `VersionProbe` 单独探测，`> 1` 返回 `.unsupportedVersion` 并只读阻塞（见第 2 节） |
| `createdAt` | `Date` | 建档时刻 `now` | 缺失回退 `Date()`；也是 `lastUpdatedAt` 缺失时的回退值 |
| `lastUpdatedAt` | `Date` | 等于 `createdAt` | 缺失回退 `createdAt`；语义为**上次结算时间**（离线结算与在线推进的起点） |
| `petName` | `String` | 领养必填（去首尾空白后非空） | 缺失回退 `"小龟"`；领养写入走 `GameRules.validateName` 与 `makeInitialState`，生蛋写入走 `validateGenerationName` |
| `stats.satiety` | `Double` | `80` | 逐字段 `decodeIfPresent ?? 80`，解码钳制到 `0...100` |
| `stats.cleanliness` | `Double` | `80` | 逐字段 `decodeIfPresent ?? 80`，解码钳制到 `0...100` |
| `stats.mood` | `Double` | `80` | 逐字段 `decodeIfPresent ?? 80`，解码钳制到 `0...100` |
| `stats.energy` | `Double` | `80` | 逐字段 `decodeIfPresent ?? 80`，解码钳制到 `0...100` |
| `stats.health` | `Double` | `100` | 逐字段 `decodeIfPresent ?? 100`，解码钳制到 `0...100` |
| `activity` | `ActivityState`（`String` 枚举） | `.idle` | 缺失回退 `.idle`；合法值 `idle` / `sleeping` / `working` / `studying` / `adventuring`；非法值判损坏 |
| `activityID` | `String?` | `nil` | 缺失为 `nil`；`working` = 岗位 ID，`studying` = 课程 ID，`adventuring` = 冒险地点 ID，`idle` / `sleeping` 为空 |
| `activityEndAt` | `Date?` | `nil` | 缺失为 `nil`；打工 / 学习 / 冒险**当前单元**结束时刻（批次执行时每续接下一单元更新为下一单元结束时刻） |
| `activityTotalCount` | `Int` | `0` | 缺失回退 `0`；当前活动批次总次数（含进行中的当前单元）；解码兜底：`max(0, …)`；若 `activity.isOccupied` 且值为 0 → 视为 1（旧档进行中活动按单次处理）；`idle` / `sleeping` 时归一为 0；开始打工 / 学习 / 冒险时写入所选次数 N；取消剩余后修正为当前单元序号（`total − remaining`）；回空闲或生蛋传承时清 0（2026-12-29） |
| `activityRemainingCount` | `Int` | `0` | 缺失回退 `0`；当前活动批次排队未执行的剩余次数（不含进行中的当前单元）；解码兜底：`max(0, …)` 后钳制 `0...max(0, activityTotalCount − 1)`；`idle` / `sleeping` 时归一为 0；开始写入 `N − 1`，每续接下一单元 −1，取消剩余 / 批次结束清 0（2026-12-29） |
| `activityQueue` | `[QueuedActivity]` | `[]` | 缺失回退 `[]`；预约执行队列（有序，最多 3 项）；解码逐条过滤非法条目（`kind` 非 `working` / `studying` / `adventuring`、`id` 不在对应岗位 / 课程 / 地点目录），`count` 钳制 `≥ 1`，截取前 3 项；`activity` 为 `idle` / `sleeping` 时归一为 `[]`；预约成功追加队尾，自动开始或取消时移除，启动失败清空；生蛋传承 / 重置清空（2026-12-30） |
| `currency` | `Int` | `100` | 缺失回退 `100`；解码 `max(0, …)` |
| `inventory` | `[String: Int]` | `[:]` | 缺失回退 `[:]`；解码丢弃 `value <= 0` 的条目；不校验也不丢弃未知 itemID（原样保留） |
| `ownedDecorations` | `[String]` | `[]` | 缺失回退 `[]`；按原样保留不去重；未知 ID 保留，UI 查目录时忽略 |
| `growthXp` | `Int` | `0` | 缺失回退 `0`；解码 `max(0, …)` |
| `attributes.intelligence` | `Int` | `0` | 缺失回退 `0`；解析后钳制 `0...100` |
| `attributes.physique` | `Int` | `0` | 同上 |
| `attributes.charm` | `Int` | `0` | 同上 |
| `education` | `EducationLevel`（`String` 枚举） | `.none` | 缺失回退 `.none`；合法值 `none` / `primary` / `middle` / `university` / `graduate`；非法值判损坏 |
| `daily.date` | `String` | 建档时刻的本地日期 `yyyy-MM-dd` | 缺失回退 `""`；与本地今天不一致时在读档 / 推进时重置（见 3.4） |
| `daily.taskProgress` | `[String: Int]` | `[:]` | 缺失回退 `[:]`；解码丢弃 `value <= 0` 的条目 |
| `daily.taskClaimed` | `[String]` | `[]` | 缺失回退 `[]` |
| `daily.repeatableDone` | `[String]` | `[]` | 缺失回退 `[]`；今日已报名的可重复课程 ID（每门每本地自然日限 1 次，按报名时刻计入当日次数） |
| `daily.commissionIDs` | `[String]` | 建档时刻当日确定性选出的 2 条委托 ID | 缺失回退 `[]`；`refreshDailyIfNeeded` 跨日重置，或同日为空 / 非法（重复、未知 ID）时按当日日期补齐（见 3.4） |
| `daily.commissionProgress` | `[String: Int]` | `[:]` | 缺失回退 `[:]`；解码丢弃 `value <= 0` 的条目 |
| `daily.commissionClaimed` | `[String]` | `[]` | 缺失回退 `[]` |
| `weekly.weekKey` | `String` | 建档时刻所在本地日历周的周一 `yyyy-MM-dd` | 缺失回退 `""`；与本地本周周一不一致时重置（见 3.4） |
| `weekly.progress` | `[String: Int]` | `[:]` | 缺失回退 `[:]`；解码丢弃 `value <= 0` 的条目 |
| `weekly.claimed` | `[String]` | `[]` | 缺失回退 `[]` |
| `onboarding.step` | `Int` | `0` | 缺失回退 `0`；解析后钳制 `0...6`（6 = 新手链完成） |
| `onboarding.boughtFood` | `Bool` | `false` | 缺失回退 `false`；记录是否购买过食品（新手链步骤 1 的「购买」判定） |
| `onboarding.boughtCleaner` | `Bool` | `false` | 同上（清洁用品） |
| `onboarding.boughtToy` | `Bool` | `false` | 同上（玩具） |
| `sicknessAidUsed` | `Bool` | `false` | 缺失回退 `false`；本次生病是否已用「求助」；健康 > 30（脱离生病）时重置 `false` |
| `achievements` | `[String]` | `[]` | 缺失回退 `[]`；已达成成就 ID |
| `counters.feed` | `Int` | `0` | 缺失回退 `0`，`max(0, …)`；喂食累计成功次数（首次判定用） |
| `counters.bath` | `Int` | `0` | 洗澡累计成功次数 |
| `counters.play` | `Int` | `0` | 玩耍累计成功次数 |
| `counters.sleep` | `Int` | `0` | 进入睡眠累计次数 |
| `counters.work` | `Int` | `0` | 完成打工累计次数（含专精岗位；成就「打工达人」用） |
| `counters.study` | `Int` | `0` | 完成学习累计次数（含进修） |
| `counters.adventure` | `Int` | `0` | 完成冒险累计次数 |
| `completedCourses` | `[String]` | `[]` | 缺失回退 `[]`；已完成过的非重复课程 ID（用于「不可重复课程仅可完成一次」；为满足规格 6.2/7.1 的持久化需要而在实现中新增） |
| `jobCounts` | `[String: Int]` | `[:]` | 缺失回退 `[:]`；解码丢弃 `value <= 0` 的条目；各岗位累计完成次数（星级由次数推导，每 10 次升 1 星、5 星封顶，即 50 次满星；生蛋随 `counters` 清空） |
| `courseLessonProgress` | `[String: Int]` | `[:]` | 缺失回退 `[:]`；解码丢弃 `value <= 0` 的条目；在学短课链课程 ID → 已完成节数（1 … N−1）；仅非重复学历 / 进修课使用，结业或生蛋传承时清除（2026-12-28） |
| `adventureDropProgress` | `[String: Int]` | `[:]` | 缺失回退 `[:]`；解码丢弃 `value <= 0` 的条目；冒险地点 ID → 距上次掉落的累计完成次数（0 … N−1）；掉落触发或生蛋传承时清除（2026-12-28） |
| `generation` | `Int` | `1` | 缺失回退 `1`；`max(1, …)`；世代数（初始第 1 代，生蛋 +1） |
| `lineage` | `[LineageRecord]` | `[]` | 缺失回退 `[]`；已卸任历代宠物记录（见 1.2） |
| `homeLevel` | `Int` | `1` | 缺失回退 `1`；钳制 `1...5` |
| `codex.foods` | `[String]` | `[]` | 缺失回退 `[]`；点亮的美食图鉴条目（食品 itemID） |
| `codex.jobs` | `[String]` | `[]` | 缺失回退 `[]`；点亮的职业图鉴条目（岗位 ID） |
| `codex.locations` | `[String]` | `[]` | 缺失回退 `[]`；点亮的冒险地点 ID |
| `codex.souvenirs` | `[String]` | `[]` | 缺失回退 `[]`；点亮的纪念品 ID |
| `codex.medals` | `[String]` | `[]` | 缺失回退 `[]`；点亮的赛事徽章 ID（`<赛事ID>_<段位ID>`，共 15 枚） |
| `unlockedTitles` | `[String]` | `[]` | 缺失回退 `[]`；已获得称号 ID |
| `equippedTitle` | `String?` | `nil` | 缺失 / null 为 `nil`；`nil` = 显示阶段称谓 |
| `memoir` | `[MemoirEntry]` | `[]` | 缺失回退 `[]`；回忆录事件时间线（见 1.2） |

### 1.2 子模型

- `PetAttributes`：`intelligence` / `physique` / `charm`（Int，0–100，初始 0），逐字段 `decodeIfPresent ?? 0` 并钳制 `0...100`。
- `EducationLevel`（`String` 枚举，顺序可比）：`none` → `primary` → `middle` → `university` → `graduate`；显示名：无 / 小学 / 中学 / 大学 / 研究生。
- `DailyState`：`date: String`、`taskProgress: [String: Int]`、`taskClaimed: [String]`、`repeatableDone: [String]`、`commissionIDs: [String]`、`commissionProgress: [String: Int]`、`commissionClaimed: [String]`；整块缺失回退 `DailyState()`（各字段默认 `""` / `[:]` / `[]`）；`taskProgress` 与 `commissionProgress` 解码丢弃 `value <= 0` 的条目。
- `WeeklyState`：`weekKey: String`、`progress: [String: Int]`、`claimed: [String]`；缺失字段回退 `""` / `[:]`（丢弃 `<= 0`） / `[]`；整块缺失回退 `WeeklyState()`。
- `OnboardingState`：`step: Int`（0–6）、`boughtFood: Bool`、`boughtCleaner: Bool`、`boughtToy: Bool`；整块缺失回退默认值。
- `GameCounters`：`feed` / `bath` / `play` / `sleep` / `work` / `study` / `adventure`（Int，初始 0）；逐字段 `decodeIfPresent ?? 0` 并 `max(0, …)`。
- `GrowthStage`（`String` 枚举，派生不存）：`baby`（幼龟，0–199，显示比例 0.8×）、`juvenile`（少年龟，200–799，0.9×）、`adult`（成年龟，800–1999，1.0×）、`elder`（长老龟，2000–4999，1.0×）、`spirit`（灵龟，≥ 5000，1.0×）；`minXp` 分别为 0 / 200 / 800 / 2000 / 5000。
- `CodexState`：`foods` / `jobs` / `locations` / `souvenirs` / `medals`，均为 `[String]`；整块或子字段缺失回退空数组。
- `MemoirEntry`：`{ id: String, date: Date }`；解码逐字段 `decodeIfPresent`，`date` 缺失回退 `Date()`，`id` 缺失回退 `""` 并在 `GameState` 解码时整条过滤。
- `QueuedActivity`（2026-12-30）：`{ kind: ActivityState, id: String, count: Int }`；解码逐字段宽松（`kind` 缺失 / 非法回退 `.idle`、`id` 缺失回退 `""`、`count` 缺失回退 1 且 `max(1, …)`）；`GameState` 解码时用 `isValid` 过滤（`kind` 须为 `working` / `studying` / `adventuring` 且 `id` 存在于对应岗位 / 课程 / 地点目录）。
- `LineageRecord`：`{ generation: Int, name: String, startedAt: Date, retiredAt: Date, finalStage: GrowthStage, finalLevel: Int }`；字段缺失按默认补齐（generation 回退 1、name 回退 `"小龟"`、时间回退 `Date()`、finalStage 回退 `.baby`、finalLevel 回退 1）。
- 编解码使用 `JSONEncoder` / `JSONDecoder` **默认策略**（`Date` 以默认数值时间表示）。
- 解码失败（类型不匹配、非法枚举值、非法 JSON）按「损坏」处理；缺字段旧档（如 M1 存档）按默认补齐继续，不判损坏。

---

## 2. 存档与设置规则（`SaveRepository` / `GameStore` / `SettingsRepository`）

### 2.1 `SaveLoadResult` 与 `JSONFileSaveRepository`

与 M1 相同：`.empty` / `.loaded(GameState)` / `.corrupted(backupURL: URL?)` / `.unsupportedVersion(Int)`；默认路径 `Application Support/VirtualPet/save.json`；`currentVersion = 1`；原子写；损坏备份 `save.corrupt-<毫秒>.json`；高版本只读不覆盖。

M2 起 `SaveRepository` 协议新增 `func clear() throws`：`JSONFileSaveRepository` 在文件存在时删除 `save.json`（不存在时静默成功），用于「重置存档」；`PreviewSaveRepository` 与测试替身为空操作 / 重置内存状态。

### 2.2 `GameStore` 读档与落盘

- `loadInitial()`：`.empty` → `state = nil`；`.loaded` → `settleOffline(&loaded, at: clock.now, log:)` + 事件转 toast + `persist()`；`.corrupted` → `state = nil` + `notice = "存档损坏，已重新开始"`；`.unsupportedVersion` → `state = nil`、`isBlocked = true`、`notice = "存档版本过高，无法读取"`。
- `persist()`：`guard let state, !isBlocked else { return }`；写入成功清除失败标记并记录成功落盘时间 `lastPersistAt`；写入抛错时仅在连续失败中首次入队「存档保存失败」toast，直到下一次写入成功后才允许再次提示（失败的写入不更新 `lastPersistAt`，下一次 tick 会重试）。
- `tick()` 落盘节流：`delta > 0` 的在线 tick 仅在「本次有进度事件」或「距上次成功落盘 ≥ 10 秒（或从未成功落盘）」时调用 `persist()`；内存状态每次 tick 照常更新，仅推迟写盘；`delta < 0` 重置时间戳时仍立即落盘；`mutate` / `completeOnboarding` / `handleForeground` / `handleBackground` 不受节流影响，状态变更与结算后立即落盘。
- `resetSave()`（M4）：`guard !isBlocked`；`do { try repository.clear() } catch { 入队「存档重置失败」toast 并返回 false，保留 state / notice / toasts }`；成功后 `state = nil`、清空 `notice` 与 `toasts`、返回 true；下次显示领养流程。**不影响** `SettingsStore`（音效 / BGM 开关保留）。

### 2.3 设置（M4，`Services/SettingsRepository.swift` / `Store/SettingsStore.swift`）

- `GameSettings`：`soundEnabled: Bool = true`、`bgmEnabled: Bool = true`。
- `SettingsRepository` 协议：`load() -> GameSettings`、`save(_ settings: GameSettings)`。
- `UserDefaultsSettingsRepository`：键 `virtualpet.settings.soundEnabled`、`virtualpet.settings.bgmEnabled`；键不存在时默认 `true`。
- `SettingsStore`（`@Observable`，MainActor）：持有 `settings`，方法 `setSoundEnabled(_:)`、`setBGMEnabled(_:)` 即时落盘；与 `GameStore` 存档完全独立（重置存档不清除）。

### 2.4 事件与提示队列（`Domain/GameEvents.swift`）

- `GameEventLog`（`nonisolated final class`）：规则函数可选传入的事件收集器（`log: GameEventLog? = nil`），记录 `[GameEvent]`。
- `GameEvent`（`Equatable`）：
  - `.jobCompleted(jobID: String, shells: Int, growth: Int)`
  - `.courseCompleted(courseID: String, growth: Int)`
  - `.adventureCompleted(locationID: String, shells: Int, growth: Int, dropID: String)`
  - `.stageUp(GrowthStage)`
  - `.levelUp(Int)`
  - `.achievementUnlocked(String)`
  - `.titleUnlocked(String)`
  - `.codexEntryLit(section: CodexSection, entryID: String)`
  - `.codexCompleted(CodexSection, shells: Int)`
  - `.dailyTaskClaimed(taskID: String)`
  - `.jobStarUp(jobID: String, stars: Int)`
  - `.commissionClaimed(commissionID: String)`
  - `.weeklyGoalClaimed(goalID: String)`
  - `.onboardingStepCompleted(step: Int, shells: Int)`
  - `.homeUpgraded(Int)`
  - `.leaguePromoted(event: LeagueEvent, tier: LeagueTier)`
  - `.generationBorn(Int)`
  - `.sickBegan` / `.cured`
  - `.activityRemainingCancelled(title: String, remaining: Int)`（2026-12-29：取消剩余未执行次数，toast「已取消剩余 N 次「<活动名>」」，`soundEffect == nil`）
  - `.activityReserved(title: String, count: Int)`（2026-12-30：预约成功，toast「已预约「<活动名>」×N」，N = 1 时为「已预约「<活动名>」」，`soundEffect == nil`）
  - `.activityReservationCancelled(title: String)`（2026-12-30：取消预约，toast「已取消预约「<活动名>」」，`soundEffect == nil`）
  - `.activityQueueStarted(title: String)`（2026-12-30：预约项自动开始，toast「已开始预约的「<活动名>」」，`soundEffect == nil`）
  - `.activityQueueFailed(title: String, reason: String)`（2026-12-30：预约项未能开始并清空队列，toast「预约的「<活动名>」未能开始（<原因>），预约已取消」，`soundEffect == nil`）
- `GameEvent.toastText` 为中文提示文案（Domain 内提供，UI 直接展示）。岗位升星 toast「「<岗位名>」升到 <星> 星」且 `soundEffect == nil`；每日委托 / 周常目标领取 toast「领取「<名称>」奖励」且 `.claim`；取消剩余次数 toast「已取消剩余 N 次「<活动名>」」且 `soundEffect == nil`；预约相关四条事件（预约成功 / 取消预约 / 预约项自动开始 / 预约项未能开始）均 `soundEffect == nil`。
- `GameStore` 每次 `mutate` / `tick` / `handleForeground` / `loadInitial` 创建 `GameEventLog` 传入规则层，收集后把事件转为 `GameToast` 追加到 `toasts: [GameToast]`（UI 顶部浮层依次显示，自动消失），并按 `GameEvent.soundEffect` 触发音效（`sickBegan` / `cured` 同样产生 toast 与音效）。事件→toast 与音效映射分别由 `GameEvent.toastText` / `GameEvent.soundEffect` 提供，Store 负责入队与回调 `onSound`。
- 变更事件由规则层显式记录：活动完成在结算处记录；取消剩余次数由 `cancelRemainingActivity` 记录；预约成功 / 取消预约 / 预约项自动开始 / 未能开始分别由 `reserveActivity` / `cancelReservation` / 自动开始流程记录；其余持久化副作用由 `recordProgressEvents(before:after:at:log:)` 对比前后状态生成（阶段、等级、成就、称号、图鉴点亮、图鉴完成、日常领取、新手链步骤、家园升级、段位晋级、世代增加、生病 / 治愈、岗位升星、每日委托领取、周常目标领取）。

---

## 3. 时间规则（`GameRules+Time.swift`）

常量：`maxOfflineInterval = 7 天`；`offlineAutoSleepIdleThreshold = 1 小时`；离线保底 `offlineFloor = 10.0`；低值阈值 `20.0`；健康生病阈值 `30.0`；边界吸附精度 `boundaryEpsilon = 1e-9`；醒来成长值 `3`。

### 3.1 速率总表（每小时）

家园等级加成（`homeLevel` 派生）：
- Lv2+：睡眠精力恢复 ×1.1（健康 22 / 小时；生病 11 / 小时）
- Lv3+：四维时间衰减 ×0.9（含睡眠衰减与心情附加衰减；不含健康）
- Lv4+：打工 / 学习 / 冒险成长值 ×1.2（向下取整）
- Lv5+：打工与冒险贝壳收益 ×1.15（向下取整）

| 场景 | 饱食 | 清洁 | 心情 | 精力 | 健康 |
|------|------|------|------|------|------|
| 清醒（`idle` / `working` / `studying` / `adventuring`） | −4×衰减系数 | −3×衰减系数 | −3×衰减系数；饱食 ≤ 20 额外 −2×衰减系数；清洁 ≤ 20 额外 −2×衰减系数（两项可叠加） | −4×衰减系数 | 见 3.2 |
| 睡眠（`sleeping`） | −2×衰减系数 | −1.5×衰减系数 | 不衰减（附加不生效） | +20/h；生病时 +10/h；家园 Lv2 时再 ×1.1（22 / 11）；封顶 100 | 见 3.2 |

- 衰减系数：`homeLevel >= 3 ? 0.9 : 1.0`。
- 衰减保底语义 `decayed` 与 M1 相同：`lowerBound = min(value, floor)`，结果 `max(lowerBound, value - rate * hours)`——保底只阻止继续下降，绝不抬高已低于 floor 的值；在线推进 `floor = 0`，离线结算 `floor = 10`。健康衰减同样受 `floor` 约束（离线时健康时间衰减不低于 10；完成消耗等非时间扣除不受限，最低到 0）。

### 3.2 健康与生病（派生状态，不存字段）

- 生病 = `stats.health <= 30`。
- 健康速率（清醒与睡眠相同）：
  - 饱食 > 20 且 清洁 > 20（「达标」，边界按严格大于处理；等于 20 时视为下一秒即不达标）：
    - 健康 > 30（未生病）：**+2 / 小时**，封顶 100；
    - 健康 ≤ 30（生病）：**+1 / 小时**；当健康到达 30 时（恢复中）下一瞬间即 > 30，速率切换为 +2 / 小时（实现：健康值在 `30 ± 1e-9` 内且达标时按未生病 +2 计算）。
  - 否则（饱食 < 20 或 清洁 < 20）：**−4 / 小时**（生病与否相同）。
- 健康跨越 30 的分段：仅在「生病且达标恢复」时存在速率切换事件点（+1 → 达到 30 → +2），时间推进必须在 30 处切分；健康跌破 30 时速率不变（均为 −4），无需切分但派生生病状态随之为真。
- 脱离生病（健康 > 30）时 `sicknessAidUsed` 重置为 `false`（`evaluateProgress` 中归一化）。
- 生病效果：不可开始 玩耍 / 打工 / 学习 / 冒险（进行中的打工 / 学习 / 冒险不中断，照常结算）；睡眠精力恢复减半；健康自然恢复减半（即上表 +1）；可进行 打招呼 / 喂食 / 洗澡 / 睡觉 / 吃药 / 去医院 / 求助（求助仅贝壳 < 20）。
- 治愈方式（均要求 `activity == .idle` 且生病）：
  - 感冒药：消耗背包 1 个 `cold_medicine`，健康设为 60；
  - 宠物医院：花费 30 贝壳，健康设为 80；
  - 求助：贝壳 < 20 且 `!sicknessAidUsed`，免费，健康设为 60，并置 `sicknessAidUsed = true`（随后的归一化因健康 60 > 30 重置为 false，即每次生病仅可求助一次，脱离生病后重置）；
  - 自然康复：按 3.2 健康速率恢复至 > 30（达到 30 即下一瞬间脱离生病）。

### 3.3 活动状态机与时间推进

- 活动状态：`idle` / `sleeping` / `working`（打工中）/ `studying`（学习中）/ `adventuring`（冒险中）。
- `advance(_ state: inout GameState, by seconds: TimeInterval, floor: Double, startingAt start: Date, calendar: Calendar = .current, random: RandomSource = SystemRandomSource(), log: GameEventLog? = nil, autoSleepIdleThreshold: TimeInterval? = nil)`：
  - 事件驱动循环，按时间顺序处理事件点并分段积分：
    - 清醒类（idle / working / studying / adventuring）：饱食 / 清洁越过 20 与 floor 边界、精力 / 心情到达 floor、健康恢复到达 30（+1 → +2 切换）或封顶 100、健康衰减到达 floor；打工 / 学习 / 冒险到达 `activityEndAt` 事件点。
    - 睡眠：精力回满 100（非自动入睡时自动醒：`activity = .idle`、`growthXp += 3`，随后剩余时长按清醒规则续算）、健康 30 / 100 边界、饱食 / 清洁越过 20 与 floor 边界。
    - 离线自动入睡（仅 `autoSleepIdleThreshold != nil` 时）：空闲状态累计满阈值（且尚有剩余时长）→ `activity = .sleeping`、`counters.sleep += 1`、首次记回忆录 `first_sleep`（时刻为入睡事件点）；打工 / 学习 / 冒险完成回 `idle` 或手动睡眠醒来后重新从 0 累计空闲时长；该次结算内进入的自动睡眠精力回满后保持 `sleeping` 不醒。
  - `working` / `studying` / `adventuring`：期间按清醒规则衰减（活动不中断）；到达 `activityEndAt` 时调用活动完成结算（见第 4 节）：发放收益、扣除完成消耗（`max(0, ...)`，不受 Lv3 减免与 floor 影响）；若完成时健康 ≤ 30 则派生为生病。随后判定批次续接（2026-12-29）：若 `activityRemainingCount > 0` 且下一单元满足续接条件（`working`：未生病且岗位门槛满足且 `energy >= 岗位精力消耗`；`studying`：未生病且课程未结业（非重复课未完成、可重复课当日未达上限）；`adventuring`：未生病且地点门槛满足且 `energy >= 地点精力消耗`）→ `activityRemainingCount -= 1`、`activityEndAt = 完成时刻 + 1800`，保持当前活动状态与 `activityID`（不回到 `idle`、保持专属动画 / 场景）；否则回到 `idle` 并清空 `activityID` / `activityEndAt` / `activityTotalCount` / `activityRemainingCount`，随后尝试开始预约队首（2026-12-30，见 4.16）：成功后直接进入下一项活动（保持忙碌 / 专属动画 / 场景，新活动 `activityEndAt = 完成时刻 + 1800`），失败则清空队列回 `idle`。每单元完成各自记录完成事件（`.jobCompleted` / `.courseCompleted` / `.adventureCompleted`），一个批次按单元产生多次完成事件与 toast。
  - `activityEndAt` 缺失的进行中活动：直接回到 `idle` 并清空批次字段与 `activityQueue`（防御）。
  - 批次字段（2026-12-29）：`activityTotalCount` = 批次总次数 N（批次期间不变），`activityRemainingCount` = 排队未执行的剩余次数（开始 = N−1，每续接 −1，取消剩余或批次结束清 0）；`activityEndAt` 始终为当前单元结束时刻（≤ 结算时刻 + 1800）；`activity` 为 `idle` / `sleeping` 时两字段恒为 0。
  - 取消剩余（2026-12-29）：`canCancelRemainingActivity(state) = state.activity.isOccupied && state.activityRemainingCount > 0`；`cancelRemainingActivity(&state, log:)`：不满足 → `.nothingToCancel`；否则 `cancelled = activityRemainingCount`，`activityTotalCount = activityTotalCount - cancelled`（修正为当前单元序号 k），`activityRemainingCount = 0`，记录 `.activityRemainingCancelled(title:remaining:)`（title 按 `activity` + `activityID` 查岗位 / 课程 / 地点名，未知回退 ID）；`activity` / `activityID` / `activityEndAt` 不变（当前单元照常完成并结算后回 `idle`）；不退还任何费用、不追溯已结算单元。
  - 阶段吸附：20 / 30 / floor / 100 边界在计算前与写回后按 `1e-9` 吸附，循环上限 100,000 次迭代。
  - 结束时以 `startingAt + seconds` 调用 `evaluateProgress`；活动完成事件、回忆录等使用**事件发生时刻**（`startingAt + 已处理时长`，活动完成为 `activityEndAt`）。
- 离线结算 `settleOffline(_ state: inout GameState, at now: Date, calendar: Calendar = .current, random: RandomSource = SystemRandomSource(), log: GameEventLog? = nil)`：
  - 旧长时长存档兼容（2026-12-28）：结算开始（含时钟回退分支之前）若 `activity.isOccupied` 且 `activityEndAt > now + maxActivityDuration`（`maxActivityDuration = 1800` 秒），钳制 `activityEndAt = now + 1800`；对合法 30 分钟活动（`activityEndAt <= now + 1800`）不生效；
  - `now < lastUpdatedAt`（时钟回退）→ 不结算，仅 `lastUpdatedAt = now` 并以 `at: now` 调用一次 `evaluateProgress` 刷新日常 / 周常；
  - 否则 `elapsed = min(max(0, now - lastUpdatedAt), 7 天)`，`advance(&state, by: elapsed, floor: 10, startingAt: lastUpdatedAt, ..., autoSleepIdleThreshold: offlineAutoSleepIdleThreshold)`；结算末尾若 `activity == .sleeping && energy >= 100`（离线自动入睡睡满，回到 App）则置 `energy = 100` 并 `wakeFromSleep`（`activity = .idle`、`growthXp += 3`）；随后 `lastUpdatedAt = now`，再以 `at: now` 调一次 `evaluateProgress`（保证日常刷新到当前日期）。
  - 手动入睡的离线规则不变（睡满自动醒、剩余按清醒规则续算）；自动入睡精力未满时保持 `sleeping`，回到前台后按在线睡眠规则继续睡到回满自动醒。
  - 活动在 `now` 时仍未结束则保持进行中（`activityEndAt` 与批次剩余次数不变）。
  - 批次活动离线时由 `advance` 事件循环逐单元完成结算与续接（每单元独立结算，直至队列耗尽 / 条件不足停止 / 当前单元尚未结束）；离线时长足够时批次可在离线结算内全部完成；旧长时长兼容钳制仅作用于当前单元 `activityEndAt`（≤ `now + 1800`），不影响批次字段。
  - 预约队列离线（2026-12-30）：当前活动批次结束 / 停止时由 `completeActivity` 自动开始队首预约项并把新活动 `activityEndAt = 完成时刻 + 1800` 作为下一个事件点，`advance` 循环继续逐单元结算预约项，可连续执行多项直到离线时长用完、队列清空或某项未能开始（失败清空队列回 `idle`，剩余离线时长按 `idle` 清醒规则续算）；自动开始的课程学费按开始（报名）时刻扣除，复读课当日次数按开始时刻本地日期计入。
- 在线推进（`GameStore.tick()`）与意图时间补齐（`mutate`）沿用 M1 的 `delta` 处理（`delta < 0` 仅重置 `lastUpdatedAt`；`floor = 0`），区别是现在也会传入 `log` 与 `random`；`tick` 的时钟回退分支同样调用 `evaluateProgress` 与 `recordProgressEvents` 并立即落盘。

### 3.4 日常任务 / 每日委托 / 可重复课 / 周常刷新

- 日期与周键：`dayKey(for:calendar:)` 为本地日期 `yyyy-MM-dd`；`dayNumber(for:calendar:)` 为本地日历日起自 1970-01-01 的天数（用于潮汐与每日委托选取）；`weekKey(for:calendar:)` 为本地日历周周一日期键（周一为一周起点，不依赖 `calendar.firstWeekday`）。
- `GameRules.refreshDailyIfNeeded(_ state: inout GameState, at date: Date, calendar: Calendar = .current)`：本地日期键与 `state.daily.date` 不同 → `state.daily = DailyState(date: 今天, commissionIDs: DailyCommissionCatalog.commissionIDs(for: date, calendar: calendar))`（清空日常任务、每日委托进度、复读课当日次数与领取标记并写入当日委托）；同日但 `state.daily.commissionIDs` 为空或非法（重复 / 未知 ID）→ 仅重置 `commissionIDs` 为当日列表，不动其余当日字段。
- `GameRules.refreshWeeklyIfNeeded(_ state: inout GameState, at date: Date, calendar: Calendar = .current)`：`weekKey` 与 `state.weekly.weekKey` 不同 → `state.weekly = WeeklyState(weekKey: 本周周一键)`。
- 调用点：`evaluateProgress` 开头先 `refreshDailyIfNeeded` 再 `refreshWeeklyIfNeeded`（读档结算、每次时间推进结束、每次意图、tick）；活动完成累计日常 / 委托 / 周常进度前按**事件时刻**刷新（避免跨天 / 跨周结算计入前一天 / 上一周）；`startCourse` 在门槛校验后按报名时刻刷新；`claimCommission` / `claimWeeklyGoal` 先按领取时刻刷新。
- 初始建档时 `daily.date`、`daily.commissionIDs`（建档时刻当日 2 条委托）与 `weekly.weekKey` 均按建档时刻初始化。

### 3.5 成长阶段与等级（派生）

- `GrowthStage.forXp(_:)`：0–199 `.baby`；200–799 `.juvenile`；800–1999 `.adult`；2000–4999 `.elder`；≥ 5000 `.spirit`。
- 等级 `level(forGrowthXp:) = growthXp / 100 + 1`（整除，无上限）。
- 阶段与等级不单独存储，UI 由 `state.growthXp` 推导。

---

## 4. 动作、经营与长线规则

### 4.1 起名、建档与生蛋取名

- `validateName(_:)`：去首尾空白，空返回 `nil`（M1 不变）。
- `validateGenerationName(_ raw: String, previousName: String) -> String?`：去首尾空白后非空且不等于 `previousName`（上一代名字），否则 `nil`。
- `makeInitialState(name:now:calendar:)`：同上 M1，另外 `daily.date = dayKey(now)`、`daily.commissionIDs`（建档时刻当日 2 条委托）、`weekly.weekKey`（建档时刻所在本地日历周周一）、`jobCounts = [:]`，其余新字段为默认值。
- `breedNextGeneration(_ state: inout GameState, name raw: String, at now: Date, calendar: Calendar = .current, log: GameEventLog? = nil) -> GameRuleError?`：
  - 校验顺序：`canBreed(state)`（活动空闲 且 阶段 ≥ 成年龟 且 学历 ≥ 大学）不满足 → `.requirementNotMet`；名字空 → `.invalidName`；与上一代同名 → `.nameDuplicate`。
  - 结算：上一代记录追加到 `lineage`（`generation` = 当前世代、`name` = 当前 `petName`、`startedAt` = 上一条 lineage 的 `retiredAt`，首代为 `createdAt`、`retiredAt` = now、`finalStage` / `finalLevel` = 按当前 `growthXp` 推导）；`generation += 1`；`petName = 新名字`；`stats = PetStats()`（80/80/80/80/100）；`attributes` 各项 = 上一代各项 ÷ 10（整除向下取整）；`education = .none`；`growthXp = 0`；`activity = .idle`、`activityID = nil`、`activityEndAt = nil`；`counters = GameCounters()`；`completedCourses = []`；`jobCounts = [:]`；`courseLessonProgress = [:]`；`adventureDropProgress = [:]`；`sicknessAidUsed = false`。
  - 保留：`currency`、`inventory`、`ownedDecorations`、`homeLevel`、`codex`、`achievements`、`unlockedTitles`、`equippedTitle`、`memoir`（追加 `gen_born_<世代>`）、`onboarding`（含购买标记）、`daily`（含当日日常 / 每日委托进度与复读课当日次数）、`weekly`（当周进度沿用不重置）、`createdAt`。
  - 末尾 `evaluateProgress`（世代替换后照常评估 第 2 代 / 第 3 代成就）。

### 4.2 照料动作（`GameRules+Actions.swift`）

所有动作要求 `activity == .idle`（`wake` 除外）；条件不满足或校验失败返回 `GameRuleError`，状态不变。M2 起各动作成功后在原有数值 / 成长值效果外追加：

| 动作 | 可用条件 | 追加效果 |
|------|----------|----------|
| 打招呼 `greet` | `idle && mood < 95` | 无（心情 +5、成长 +2 同 M1） |
| 喂食 `feed(itemID:)` | `idle && satiety < 95` | `counters.feed += 1`；`codex.foods` 点亮 itemID；日常 `feed_twice` 进度 +1（封顶 2）；新手链：`step == 0 && onboarding.boughtFood` → `step = 1` 且贝壳 +15；首次（`counters.feed == 1`）记回忆录 `first_feed`；每日委托（喂食动作）进度 +1 |
| 洗澡 `bath(itemID:)` | `idle && cleanliness < 95` | `counters.bath += 1`；新手链：`step == 1 && boughtCleaner` → `step = 2` 且贝壳 +15；首次记回忆录 `first_bath`；每日委托（洗澡动作）进度 +1 |
| 玩耍 `play(itemID:)` | `idle && !isSick && energy >= 15` | `counters.play += 1`；新手链：`step == 2 && boughtToy` → `step = 3` 且贝壳 +15；首次记回忆录 `first_play`；每日委托（玩耍动作）进度 +1 |
| 睡觉 `sleep` | `idle && energy < 100` | `activity = .sleeping`；`counters.sleep += 1`；首次记回忆录 `first_sleep` |
| 唤醒 `wake` | `activity == .sleeping` | `activity = .idle`；成长 +3（醒来） |

- 数值效果与道具校验顺序同 M1（条件 → 品类 → 库存 → 消耗 → 数值 → 成长值）；成功末尾调用 `evaluateProgress` 并记录进度事件。
- 成长值固定：打招呼 +2、唤醒 +3（不受潮汐与 Lv4 影响）；喂食 / 洗澡 +10、玩耍 +5（今日潮汐为照料潮时喂食 / 洗澡 +20、玩耍 +10，见 4.15）。
- 首次判定以 `counters` 自增后等于 1 为准（回忆录写入本身按 id 去重）。

### 4.3 睡觉 / 醒来与睡眠中规则

与 M1 4.4 一致，新增：睡眠精力恢复速率受生病（减半）与家园 Lv2（×1.1）影响；健康按 3.2 照常结算（睡眠中可跨越 30 进入 / 脱离生病，脱离时重置求助标记）；Lv3 衰减减免作用于睡眠衰减；离线空闲累计满 1 小时自动入睡（仅离线结算；离线期间睡满保持睡眠，回到 App 时精力已满则自动醒 +3，未满继续睡到回满自动醒；见 3.3）。

### 4.4 购买与医疗

| 动作 | Store 方法 | 规则函数 | 效果 |
|------|-----------|----------|------|
| 购买消耗品 | `buyConsumable(itemID:)` | `purchaseConsumable` | 同 M1（食品 / 清洁用品 / 玩具 / 药品均可购买扣款入库）；若品类为食品 / 清洁用品 / 玩具，分别置 `onboarding.boughtFood` / `boughtCleaner` / `boughtToy = true` |
| 购买装饰品 | `buyDecoration(itemID:)` | `purchaseDecoration` | 同 M1（永久拥有、不可重复、不入背包） |
| 吃药 | `takeMedicine()` | `takeMedicine` | 校验：未生病 → `.notSick`；非空闲 → `.conditionNotMet`；无 `cold_medicine` → `.itemMissing`。消耗 1 个；健康 = 60；归一化求助标记；`evaluateProgress` |
| 去医院 | `goHospital()` | `goHospital` | 校验：未生病 → `.notSick`；非空闲 → `.conditionNotMet`；贝壳 < 30 → `.insufficientShells`。扣 30；健康 = 80；`evaluateProgress` |
| 求助 | `requestAid()` | `requestAid` | 校验顺序：未生病 → `.notSick`；非空闲 → `.conditionNotMet`；贝壳 ≥ 20 或 `sicknessAidUsed` → `.conditionNotMet`。健康 = 60；`sicknessAidUsed = true`；`evaluateProgress`（健康 > 30 即归零标记） |

- `canTakeMedicine` = `idle && isSick && inventory["cold_medicine"] > 0`；`canHospital` = `idle && isSick && currency >= 30`；`canRequestAid` = `idle && isSick && currency < 20 && !sicknessAidUsed`。

### 4.5 打工（5 基础 + 3 专精，`Domain/JobCatalog.swift`）

- 开始条件 `canStartJob`：`idle` 且 未生病 且 满足岗位门槛 且 `energy >= 岗位精力消耗`（单次语义不变；批次上限由 `maxJobCount` 单独计算）。
- 次数上限 `maxJobCount(_:id:)`（2026-12-29）：岗位不存在或 `!canStartJob` → 0；否则基于当前 `stats` 做确定性模拟：每轮循环用与 `advance` 相同的清醒积分（`advanceAwakeStep`，`floor = 0` 保守、按 `homeLevel` 应用 Lv3 衰减与健康 / 生病规则）走完一个 30 分钟单元，再调用 `applyCosts` 扣该岗位完成消耗（精力 / 饱食 / 清洁 / 心情），累计次数 +1；下一轮前检查 未生病（`health > 30`）、门槛仍满足且 `energy >= 岗位精力消耗`，不满足即停止；循环安全上限 100（实际自然上限约 1–6 次）。
- `startJob(_:id:at:count:calendar:log:)`（`count: Int = 1`）：校验顺序：活动非空闲 → `.notIdle`；生病 → `.conditionNotMet`；岗位不存在 → `.unknownItem`；门槛不满足 → `.requirementNotMet`；精力不足 → `.insufficientEnergy`；`count` 不在 `1...maxJobCount` → `.invalidCount`。成功后 `activity = .working`、`activityID = id`、`activityEndAt = now + 时长`（不立即扣消耗）、`activityTotalCount = count`、`activityRemainingCount = count - 1`。
- 完成结算（`advance` 到达结束时刻，按完成时刻本地日期判定今日潮汐）：
  - 岗位熟练度：`jobStars(count:) = min(5, max(0, count) / 10)`（每累计完成 10 次升 1 星，5 星封顶，即 50 次满星；0 星无加成），`jobStarText(count:)` 输出如 `★☆☆☆☆ 10/20` / `★★★★★ 50/50`；本次完成按结算前 `jobCounts[job.id] ?? 0` 推导星级计贝壳，完成后 `jobCounts[job.id] = 完成前次数 + 1`；
  - 贝壳收益：`基础 × (1 + 0.05 × 星级)` → 取整 → 今日潮汐 `.workShells` 时再 ×1.3 → 取整 → `homeLevel >= 5` 时再 ×1.15 → 取整（逐步向下取整；0 星跳过星级步骤）；
  - 成长值：`基础` → 今日潮汐 `.workGrowth` 时再 ×1.5 → 取整 → `homeLevel >= 4` 时再 ×1.2 → 取整；
  - 扣除完成消耗（精力 / 饱食 / 清洁 / 心情，`max(0, ...)`，不受家园减免）；
  - `currency += 贝壳`、`growthXp += 成长值`、`counters.work += 1`、`jobCounts[job.id] += 1`、`codex.jobs` 点亮岗位 ID、日常 `work_once` 进度 +1（封顶 1）、每日委托（打工动作）与周常 `weekly_work` 进度 +1；
  - 新手链：`job.id == "flyer" && step == 3` → `step = 4` 且贝壳 +20；`job.id == "waiter" && step == 5` → `step = 6` 且贝壳 +50；
  - 首次（`counters.work == 1`）记回忆录 `first_work`；
  - 完成当前单元后按 3.3 批次续接规则：剩余次数 > 0 且 未生病 / 门槛满足 / `energy >= 岗位精力消耗` → `activityRemainingCount -= 1`、`activityEndAt = 完成时刻 + 1800`（保持 `working`）；否则回到 `idle` 并清空 `activityID` / `activityEndAt` / `activityTotalCount` / `activityRemainingCount`；`evaluateProgress`。

| 岗位 ID | 名称 | 类别 | 门槛 | 时长 | 完成消耗 | 贝壳 | 成长值 |
|---------|------|------|------|------|----------|------|--------|
| `flyer` | 发传单 | 基础 | 无 | 30 分钟 | 精力 25、饱食 10、清洁 10 | 25 | 8 |
| `waiter` | 餐厅服务员 | 基础 | 学历 小学 | 30 分钟 | 精力 20、饱食 10、清洁 8、心情 5 | 35 | 8 |
| `librarian` | 图书管理员 | 基础 | 学历 小学 且 智力 ≥ 12 | 30 分钟 | 精力 15、饱食 8、清洁 5 | 45 | 9 |
| `diving_guide` | 潜水导游 | 基础 | 学历 中学 且 体魄 ≥ 8 | 30 分钟 | 精力 15、饱食 8、清洁 6、心情 4 | 55 | 8 |
| `marine_researcher` | 海洋研究员 | 基础 | 学历 大学 且 魅力 ≥ 5 | 30 分钟 | 精力 15、饱食 6、清洁 4、心情 5 | 90 | 11 |
| `diving_coach` | 潜水教练 | 专精 | 学历 大学 且 体魄 ≥ 40 | 30 分钟 | 精力 12、饱食 5、清洁 4 | 95 | 12 |
| `aquarium_star` | 海洋馆明星 | 专精 | 学历 大学 且 魅力 ≥ 40 | 30 分钟 | 精力 12、饱食 4、清洁 3、心情 3 | 100 | 12 |
| `deep_sea_captain` | 深海考察队长 | 专精 | 学历 研究生 且 智力 ≥ 84 | 30 分钟 | 精力 10、饱食 4、清洁 3、心情 3 | 125 | 11 |

### 4.6 学习（6 基础课程 + 3 进修课程，`Domain/CourseCatalog.swift`）

- 课程字段含 `lessonCount`（短课链节数：小学 / 阅读 / 游泳 / 音乐 1 节、中学 2 节、大学 4 节、3 门进修各 4 节）；全部课程时长 30 分钟；`growth` 为每完成 1 节的成长值（2026-12-28）。
- `completedLessons(for:state:)`：不可重复课程的已完成节数 = `courseLessonProgress[course.id] ?? 0` 钳制到 `0...(lessonCount - 1)`；可重复课恒为 0；`completedLessons > 0` 即「在学课链」。
- 开始条件 `canStartCourse(_:id:at:calendar:)`：`idle` 且 未生病；在学课链（`completedLessons > 0`）可继续下一节，不再校验门槛 / 属性 / 今日次数 / 贝壳；否则须 未完成过（`!completedCourses.contains(id)` 且学历未达授予学历）且（可重复课）对应属性 < 100 且今日未上过该课 且 满足学历与属性门槛 且 `currency >= 应缴学费`（今日潮汐为学费优惠时按折后价校验）。
- 次数上限 `maxCourseCount(_:id:at:calendar:)`（2026-12-29）：课程不存在或 `!canStartCourse` → 0；可重复课 → 1（每日限 1 次）；非重复课 → `course.lessonCount - completedLessons(for: state:)`（新报名 = 总节数：中学 2、大学 / 进修 4；在学课链 = 剩余未完成节数）；不新增学习精力消耗。
- `tuition(for:at:calendar:)`：今日潮汐为 `.tuition` 时返回 `floor(tuition × 0.75)`，否则原价。
- `tuitionDue(for:state:at:calendar:)`：在学课链（`completedLessons > 0`）返回 0（学费仅在报名第 1 节时缴纳一次），否则等于 `tuition(for:at:calendar:)`。
- `hasStudiedRepeatableToday(_:courseID:at:calendar:)`：`daily.date == 当日` 且 `daily.repeatableDone` 含课程 ID；跨日恢复（本地日期变化即清除）。
- `startCourse(_:id:at:count:calendar:log:)`（`count: Int = 1`，2026-12-29 增加 `count`）：校验顺序：非空闲 → `.notIdle`；生病 → `.conditionNotMet`；课程不存在 → `.unknownItem`；在学课链续报跳过门槛 / 已完成 / 属性上限 / 今日次数 / 贝壳校验；否则：门槛（学历 / 属性）不满足 → `.requirementNotMet`；不可重复且已完成 / 学历已达 → `.alreadyCompleted`；可重复课属性 ≥ 100 → `.attributeMaxed`；按报名时刻刷新日常；可重复课今日已上过 → `.alreadyStudiedToday`；贝壳不足应缴学费 → `.insufficientShells`；`count` 不在 `1...maxCourseCount` → `.invalidCount`。**报名立即扣应缴学费**（在学课链续报扣 0，可重复课把课程 ID 追加到 `daily.repeatableDone`），`activity = .studying`、`activityID = id`、`activityEndAt = now + 30 分钟`、`activityTotalCount = count`、`activityRemainingCount = count - 1`（学费仅首次报名第 1 节缴一次，取消剩余节数或中途生病均不退学费）。
- 完成结算（按完成时刻本地日期判定今日潮汐）：
  - 成长值 = `floor(growth × (homeLevel >= 4 ? 1.2 : 1))`（不受潮汐影响）；`growthXp += 成长值`；`counters.study += 1`（每完成 1 节计 1 次学习）；日常 `study_once` 进度 +1（封顶 1）、每日委托（学习动作）与周常 `weekly_study` 进度 +1；
  - 可重复课：立即发放属性奖励（在对应复读潮（`.reading` / `.swimming` / `.music`）时翻倍 +4 → +8，封顶 100），不记回忆录、不写 `courseLessonProgress`；
  - 不可重复课（短课链）：`done = completedLessons`；若 `done + 1 < lessonCount` → 记 `courseLessonProgress[id] = done + 1`（仅存进度与已发成长值，不发属性 / 学历 / 毕业奖励）；若 `done + 1 == lessonCount`（最后一节）→ 清除 `courseLessonProgress[id]`、发放属性奖励（不翻倍，封顶 100）、发放学历（取更高等级）、`completedCourses` 追加 ID（去重）、回忆录 `course_<课程ID>`（在完成时刻）、新手链（`course.id == "primary_school" && step == 4` → `step = 5` 且贝壳 +50）；
  - 完成当前节后按 3.3 批次续接规则：剩余节数 > 0 且未生病且课程未结业 → `activityRemainingCount -= 1`、`activityEndAt = 完成时刻 + 1800`（保持 `studying`）；否则回到 `idle` 并清空 `activityID` / `activityEndAt` / `activityTotalCount` / `activityRemainingCount`；`evaluateProgress`；每节完成均记录 `.courseCompleted(courseID:growth:)`。

| 课程 ID | 名称 | 类别 | 门槛 | 时长 | 节数 | 学费 | 奖励 | 可重复 |
|---------|------|------|------|------|------|------|------|--------|
| `primary_school` | 小学课程 | 基础 | 无 | 30 分钟 | 1 | 100 | 学历 → 小学、智力 +8、每节成长值 10 | 否 |
| `middle_school` | 中学课程 | 基础 | 学历 小学 且 智力 ≥ 16 | 30 分钟 | 2 | 280 | 学历 → 中学、智力 +12、每节成长值 10 | 否 |
| `university` | 大学课程 | 基础 | 学历 中学 且 智力 ≥ 32、体魄 ≥ 12、魅力 ≥ 12 | 30 分钟 | 4 | 1200 | 学历 → 大学、智力 +16、魅力 +5、每节成长值 10 | 否 |
| `reading` | 阅读课 | 基础 | 无 | 30 分钟 | 1 | 20 | 智力 +4、成长值 5 | 是（每门每日 1 次） |
| `swimming` | 游泳课 | 基础 | 无 | 30 分钟 | 1 | 20 | 体魄 +4、成长值 5 | 是（每门每日 1 次） |
| `music` | 音乐课 | 基础 | 无 | 30 分钟 | 1 | 25 | 魅力 +4、成长值 5 | 是（每门每日 1 次） |
| `marine_studies` | 海洋学进修 | 进修 | 学历 大学 且 智力 ≥ 56 | 30 分钟 | 4 | 2400 | 学历 → 研究生、智力 +20、每节成长值 20 | 否 |
| `art_cultivation` | 艺术修养进修 | 进修 | 学历 大学 且 魅力 ≥ 20 | 30 分钟 | 4 | 800 | 魅力 +20、每节成长值 20 | 否 |
| `sports_science` | 运动科学进修 | 进修 | 学历 大学 且 体魄 ≥ 20 | 30 分钟 | 4 | 800 | 体魄 +20、每节成长值 20 | 否 |

### 4.7 联赛（`Domain/LeagueCatalog.swift`）

- 三大赛事：`intelligence` 知识竞赛（智力）、`physique` 体能大赛（体魄）、`charm` 才艺大赛（魅力）。
- 段位顺序：`bronze` 铜牌 → `silver` 银牌 → `gold` 金牌 → `platinum` 铂金 → `diamond` 钻石；五项门槛与奖励：

| 段位 ID | 名称 | 属性门槛 | 贝壳 | 成长值 |
|---------|------|----------|------|--------|
| `bronze` | 铜牌 | ≥ 12 | 20 | 5 |
| `silver` | 银牌 | ≥ 28 | 60 | 10 |
| `gold` | 金牌 | ≥ 48 | 150 | 20 |
| `platinum` | 铂金 | ≥ 72 | 400 | 40 |
| `diamond` | 钻石 | ≥ 96 | 1000 | 80 |

- 徽章 ID：`<赛事ID>_<段位ID>`（如 `intelligence_bronze`）。
- `canChallengeLeague(state, event)`：`idle` 且 未生病 且 存在下一段位（该赛事尚未达到的最高顺序段位）且 对应属性 ≥ 下一段位门槛。
- `challengeLeague(event:at:log:)`：校验：非空闲 → `.notIdle`；生病 → `.conditionNotMet`；全部段位已达成 → `.conditionNotMet`；属性未达下一段位门槛 → `.requirementNotMet`。通过后（免费、瞬时、不占活动状态）：`codex.medals` 追加下一段位徽章；`currency += 贝壳`（不加 Lv5 加成）、`growthXp += 成长值`（不加 Lv4 加成）；回忆录 `league_<赛事ID>_<段位ID>`；`evaluateProgress`（解锁钻石称号 / 成就）。
- 达到钻石：对应称号 `knowledge_king` 知识王者 / `fitness_king` 体能王者 / `talent_star` 才艺之星。

### 4.8 外出冒险（`Domain/AdventureCatalog.swift`）

- 开始条件 `canStartAdventure`：`idle` 且 未生病 且 满足地点门槛 且 `energy >= 地点精力消耗`（单次语义不变；批次上限由 `maxAdventureCount` 单独计算）。
- 次数上限 `maxAdventureCount(_:id:)`（2026-12-29）：地点不存在或 `!canStartAdventure` → 0；否则同 `maxJobCount` 的确定性模拟（每单元清醒积分走完 30 分钟 + `applyCosts` 扣地点完成消耗，下一单元前检查 未生病 / 门槛满足 / `energy >= 地点精力消耗`；循环安全上限 100）。
- `startAdventure(_:id:at:count:calendar:log:)`（`count: Int = 1`，2026-12-29 增加 `count`）：校验顺序：非空闲 → `.notIdle`；生病 → `.conditionNotMet`；地点不存在 → `.unknownItem`；门槛不满足 → `.requirementNotMet`；精力不足 → `.insufficientEnergy`；`count` 不在 `1...maxAdventureCount` → `.invalidCount`。成功后 `activity = .adventuring`、`activityID = id`、`activityEndAt = now + 时长`、`activityTotalCount = count`、`activityRemainingCount = count - 1`。
- 完成结算：
  1. 基础贝壳 = `random.nextInt(in: shellMin...shellMax)`；今日潮汐为 `.adventureShells` 时 `floor(基础 × 1.5)`；若 `homeLevel >= 5` 再 `floor(前一步结果 × 1.15)`；
  2. 成长值 = `floor(growth × (homeLevel >= 4 ? 1.2 : 1))`（不受潮汐影响）；
  3. 掉落累计（2026-12-28）：`due = (adventureDropProgress[location.id] ?? 0) + 1`；当 `due >= location.dropInterval` 时随机抽取掉落下标 `random.nextInt(in: 0...(dropIDs.count - 1))`（等概率 1 件；**先抽贝壳再抽掉落**，顺序固定以保证同种子可复现）并清除该地点计数；否则 `adventureDropProgress[location.id] = due`，本次无掉落（`dropID = ""`）；掉落表为空的地点不累计不抽取；
  4. 扣除完成消耗（`max(0, ...)`）；
  5. 发放：`currency += 贝壳`、`growthXp += 成长值`、`counters.adventure += 1`、`codex.locations` 点亮地点 ID、每日委托（冒险动作）与周常 `weekly_adventure` 进度 +1；掉落物按原规则入图鉴 / 背包（纪念品 → `codex.souvenirs` 点亮，重复获得忽略、不占背包；普通道具（食品 / 清洁用品 / 玩具 / 药品）→ `inventory[id] += 1`）；
  6. 首次（`counters.adventure == 1`）记回忆录 `first_adventure`；按 3.3 批次续接规则续接下一单元（`activityRemainingCount -= 1`、`activityEndAt = 完成时刻 + 1800`）或回到 `idle` 并清空 `activityID` / `activityEndAt` / `activityTotalCount` / `activityRemainingCount`；`evaluateProgress`。每个单元各自独立判定贝壳随机、今日潮汐、掉落在该单元完成时刻的累计与抽取。
- 随机源 `Domain/RandomSource.swift`：`nonisolated protocol RandomSource: AnyObject { func nextInt(in range: ClosedRange<Int>) -> Int }`；`SystemRandomSource`（默认，生产用）与 `SeededRandomSource(seed: UInt64)`（SplitMix64 确定性序列，测试与同种子复现用）。

| 地点 ID | 名称 | 门槛 | 时长 | 完成消耗 | 带回贝壳 | 掉落表 | 掉落间隔 | 成长值 |
|---------|------|------|------|----------|----------|--------|----------|--------|
| `shoal_walk` | 浅滩漫步 | 无 | 30 分钟 | 精力 10、饱食 5 | 8–15 | `seaweed_seed` / `soap` / `ball` | 每 2 次 | 5 |
| `coral_reef` | 珊瑚礁探索 | 阶段 ≥ 少年龟（成长值 ≥ 200） | 30 分钟 | 精力 9、饱食 4、清洁 3 | 10–18 | `small_shrimp` / `bubble_bath` / `blocks` / `coral_fragment` | 每 4 次 | 5 |
| `mangrove_hike` | 红树林远足 | 学历 小学 且 体魄 ≥ 8 | 30 分钟 | 精力 8、饱食 4、清洁 3、心情 2 | 13–23 | `fruit_platter` / `spa_package` / `frisbee` / `firefly_specimen` | 每 6 次 | 6 |
| `deep_sea_treasure` | 深海寻宝 | 学历 中学 且 智力 ≥ 20 | 30 分钟 | 精力 9、饱食 4、清洁 3、心情 2 | 25–38 | `seafood_feast` / `cold_medicine` / `rc_sailboat` / `pearl` / `deep_sea_shell` | 每 8 次 | 6 |

纪念品（`Domain/AdventureCatalog.swift`，4 件）：`coral_fragment` 珊瑚碎片、`firefly_specimen` 萤火虫标本、`pearl` 珍珠、`deep_sea_shell` 深海贝壳。

### 4.9 家园升级（`Domain/HomeCatalog.swift`）

| 等级 | 名称 | 升到该级费用 | 新增效果（累计生效） | 场景图 imageset |
|------|------|--------------|----------------------|-----------------|
| 1 | 纸箱小窝 | 初始 | — | `home_lv1_cardboard` |
| 2 | 落叶小屋 | 300 | 睡眠精力恢复 +10%（22 / 小时；生病 11 / 小时） | `home_lv2_leaves` |
| 3 | 贝壳小筑 | 1000 | 四维时间衰减 −10%（含睡眠衰减与心情附加衰减） | `home_lv3_shells` |
| 4 | 珊瑚别墅 | 3000 | 打工 / 学习 / 冒险 成长值 +20%（向下取整） | `home_lv4_coral` |
| 5 | 海洋宫殿 | 15000 | 打工与冒险 贝壳收益 +15%（向下取整） | `home_lv5_palace` |

- `canUpgradeHome(state)`：`homeLevel < 5 && currency >= 下一级费用`（不要求空闲 / 未生病）。
- `upgradeHome(&state, at: now, log:)`：已满级 → `.maxLevel`；贝壳不足 → `.insufficientShells`；扣费用、`homeLevel += 1`、记回忆录 `home_lv<新等级>`、`evaluateProgress`（乔迁之喜 / 海洋宫殿）。
- Lv4 不作用于日常任务 / 互动成长值 / 每日委托 / 周常目标；Lv5 不作用于联赛 / 图鉴奖励 / 每日委托 / 周常目标。

### 4.10 日常任务与新手任务链（`Domain/TaskCatalog.swift`）

日常任务（每日 3 个，本地日历日刷新）：

| 任务 ID | 名称 | 目标 | 进度累计时机 | 奖励 |
|---------|------|------|--------------|------|
| `feed_twice` | 投喂小能手 | 喂食 2 次 | 喂食成功 +1（封顶 2） | 贝壳 10 + 成长值 5 |
| `work_once` | 勤奋打工龟 | 完成 1 次打工 | 打工完成 +1（封顶 1） | 贝壳 15 + 成长值 5 |
| `study_once` | 好学小龟 | 完成 1 次学习 | 学习完成 +1（封顶 1） | 贝壳 10 + 成长值 5 |

- `canClaimDailyTask(state, id)`：任务存在、`daily.date == 今天`（视图调用前经 evaluate/tick 已刷新）、进度 ≥ 目标且未领取。
- `claimDailyTask(id:at:calendar:log:)`：先 `refreshDailyIfNeeded`；任务不存在 → `.unknownItem`；已领取 → `.alreadyClaimed`；进度不足 → `.taskNotComplete`。标记已领取、发放贝壳与成长值（成长值 +5 不受 Lv4 影响），`evaluateProgress`，记录 `.dailyTaskClaimed`。
- 日常任务、每日委托、周常目标任一项达成未领时 `GameRules.hasClaimableTask(state)` 为真（底部任务 Tab 红点）；全部领取或跨日 / 跨周刷新清空后消失（见 4.15）。

新手任务链（一次性、顺序解锁；`onboarding.step` 0–6 = 已完成步骤数，6 = 完成；生蛋不重置）：

| step（完成后） | 任务 | 奖励贝壳 | 完成条件 |
|----------------|------|----------|----------|
| 1 | 购买任意 1 份食品并喂食 | 15 | `step == 0 && boughtFood` 且喂食成功 |
| 2 | 买 1 个清洁用品并洗澡 | 15 | `step == 1 && boughtCleaner` 且洗澡成功 |
| 3 | 买 1 个玩具并玩耍 | 15 | `step == 2 && boughtToy` 且玩耍成功 |
| 4 | 完成 1 次「发传单」 | 20 | `step == 3` 且 `flyer` 打工完成；或到达 step 3 时 `codex.jobs` 含 `flyer`（补记） |
| 5 | 完成「小学课程」 | 50 | `step == 4` 且 `primary_school` 学习完成；或到达 step 4 时 `completedCourses` 含 `primary_school` / `education >= primary`（补记） |
| 6 | 完成 1 次「餐厅服务员」 | 50 | `step == 5` 且 `waiter` 打工完成；或到达 step 5 时 `codex.jobs` 含 `waiter`（补记）；达成成就「初次见面」 |

- 步骤达成即时发放对应贝壳奖励并记录 `.onboardingStepCompleted(step, shells)`。
- 补记归一化：`evaluateProgress` 按持久化历史事实循环补推进步骤 4–6（`codex.jobs` 含 `flyer` → step 4；`completedCourses` 含 `primary_school` 或 `education >= primary` → step 5；`codex.jobs` 含 `waiter` → step 6），提前完成的内容到达对应步骤时自动判定完成并逐级补发奖励（每步仅发一次）；保证提前完成不阻塞新手链，并可修复已卡住的存档。

### 4.11 成就与称号（`Domain/AchievementCatalog.swift`）

成就（20 项，仅记录与展示，不发放贝壳 / 成长值；达成时短提示；`evaluateProgress` 中按条件逐项幂等追加）：

| 成就 ID | 名称 | 类别 | 条件 |
|---------|------|------|------|
| `first_meet` | 初次见面 | 成长 | `onboarding.step >= 6` |
| `adult_stage` | 成年礼 | 成长 | 阶段 ≥ 成年龟（`growthXp >= 800`） |
| `elder_stage` | 长老礼 | 成长 | `growthXp >= 2000` |
| `spirit_turtle` | 灵龟传说 | 成长 | `growthXp >= 5000` |
| `primary_grad` | 小学毕业 | 学识 | `education >= primary` |
| `middle_grad` | 中学毕业 | 学识 | `education >= middle` |
| `university_grad` | 大学毕业 | 学识 | `education >= university` |
| `graduate_grad` | 研究生毕业 | 学识 | `education >= graduate` |
| `work_master` | 打工达人 | 职业 | `counters.work >= 40` |
| `specialty_debut` | 专精首秀 | 职业 | `codex.jobs` 含任一专精岗位 ID |
| `rich_500` | 小富翁 | 经济 | `currency >= 500` |
| `rich_3000` | 富甲一方 | 经济 | `currency >= 3000` |
| `first_adventure` | 首次冒险 | 冒险 | `counters.adventure >= 1` |
| `deep_sea_explorer` | 深海探险家 | 冒险 | `codex.locations` 含全部 4 地点且 `codex.souvenirs` 含全部 4 纪念品 |
| `first_medal` | 首枚奖牌 | 赛事 | `codex.medals` 非空 |
| `all_diamond` | 全钻 | 赛事 | 含 `intelligence_diamond`、`physique_diamond`、`charm_diamond` |
| `housewarming` | 乔迁之喜 | 家园 | `homeLevel >= 2` |
| `palace` | 海洋宫殿 | 家园 | `homeLevel >= 5` |
| `generation_2` | 第 2 代 | 传承 | `generation >= 2` |
| `generation_3` | 第 3 代 | 传承 | `generation >= 3` |

称号（9 个；`unlockedTitles` 追加时记回忆录 `title_<称号ID>`；4 个图鉴完成称号随图鉴完成入队 `.codexCompleted`（不重复入队 `.titleUnlocked`），其余称号入队 `.titleUnlocked`）：

| 称号 ID | 名称 | 解锁条件 |
|---------|------|----------|
| `gourmet` | 美食家 | 美食图鉴完成 |
| `work_emperor` | 打工皇帝 | 职业图鉴完成 |
| `explorer` | 探险家 | 冒险图鉴完成 |
| `all_round_champion` | 全能冠军 | 赛事徽章完成（三赛事全部钻石） |
| `knowledge_king` | 知识王者 | 知识竞赛达到钻石 |
| `fitness_king` | 体能王者 | 体能大赛达到钻石 |
| `talent_star` | 才艺之星 | 才艺大赛达到钻石 |
| `path_of_learning` | 学识之路 | 达成成就「大学毕业」 |
| `coming_of_age` | 成年礼 | 达成成就「成年礼」 |

- `equipTitle(id: String?)`：`id == nil` → 卸下；否则必须在 `unlockedTitles` 中，否则 `.titleLocked`；写入 `equippedTitle`。

### 4.12 图鉴（`codex`）与完成奖励

| 图鉴分区（`CodexSection`） | 字段 | 条目数 | 点亮条件 | 完成奖励（自动发放，幂等） |
|----------------------------|------|--------|----------|----------------------------|
| 美食图鉴 `foods` | `codex.foods` | 6（全部食品 ID） | 喂食使用过一次对应食品 | 称号 `gourmet` + 贝壳 100 |
| 职业图鉴 `jobs` | `codex.jobs` | 8（全部岗位 ID） | 完成过一次对应岗位 | 称号 `work_emperor` + 贝壳 200 |
| 冒险图鉴 `adventure` | `codex.locations` + `codex.souvenirs` | 4 地点 + 4 纪念品 | 冒险完成到访 / 首次获得纪念品 | 称号 `explorer` + 贝壳 200 |
| 赛事徽章 `medals` | `codex.medals` | 15（3 赛事 × 5 段位） | 联赛晋级 | 称号 `all_round_champion` + 贝壳 300 |

- 完成奖励在 `evaluateProgress` 中检测：对应分区全部点亮且其完成称号尚未在 `unlockedTitles` 中 → 贝壳入账（不受 Lv5 加成）、解锁称号、记回忆录、入队 `.codexCompleted(section, shells)`。
- 分区定义见 `Domain/AchievementCatalog.swift` 的 `CodexSection`（含 `displayName`、完成奖励称号与贝壳、条目列表查询）。

### 4.13 回忆录（`memoir`）

- 每条 `MemoirEntry { id, date }`；`recordMemoir(&state, id:, at:)` 按 `id` 去重追加（同一 id 只记一次）。
- 已登记的事件 ID 与文案（`GameRules.memoirText` / `memoirLine` 生成「第 N 天：文案」；N = 自 `createdAt` 起本地日历天数差 + 1，最小 1，按传入 `calendar` 计算）：

| id | 文案 |
|----|------|
| `first_feed` | 首次喂食 |
| `first_bath` | 首次洗澡 |
| `first_play` | 首次玩耍 |
| `first_sleep` | 首次睡觉 |
| `first_work` | 首次打工 |
| `first_adventure` | 首次冒险 |
| `course_primary_school` | 完成小学课程，获得小学学历 |
| `course_middle_school` | 完成中学课程，获得中学学历 |
| `course_university` | 完成大学课程，获得大学学历 |
| `course_marine_studies` | 完成海洋学进修，获得研究生学历 |
| `course_art_cultivation` | 完成艺术修养进修 |
| `course_sports_science` | 完成运动科学进修 |
| `stage_juvenile` / `stage_adult` / `stage_elder` / `stage_spirit` | 成长为少年龟 / 成年龟 / 长老龟 / 灵龟 |
| `title_<称号ID>` | 获得称号「<称号名>」 |
| `home_lv2` … `home_lv5` | 家园升级为落叶小屋 / 贝壳小筑 / 珊瑚别墅 / 海洋宫殿 |
| `league_<赛事ID>_<段位ID>` | <赛事名>晋升<段位名>（如「知识竞赛晋升铜牌」） |
| `gen_born_<世代数>` | 第 N 代诞生：<名字>（当前代为 `petName`，历代取 `lineage` 中对应 `generation` 的 `name`） |

- `evaluateProgress` 负责阶段回忆录（凡 `minXp > 0 && minXp <= 当前阶段.minXp` 的阶段均确保记录）、称号回忆录、成就、图鉴完成奖励、求助标记归一化、日常刷新；各动作 / 结算处负责首次事件、课程、家园、段位、生蛋回忆录。

### 4.14 `GameRuleError`

既有：`invalidName`、`notIdle`、`conditionNotMet`、`itemMissing`、`insufficientShells`、`alreadyOwned`、`unknownItem`。
M2/M3 新增：`notSick`、`requirementNotMet`、`insufficientEnergy`、`alreadyCompleted`、`attributeMaxed`、`maxLevel`、`alreadyClaimed`、`taskNotComplete`、`titleLocked`、`nameDuplicate`。
2026-12-21 新增：`alreadyStudiedToday`（可重复课今日已达 1 次上限）。
2026-12-29 新增：`invalidCount`（`startJob` / `startCourse` / `startAdventure` 的 `count` 不在 `1...上限`）、`nothingToCancel`（当前无进行中活动或 `activityRemainingCount == 0` 时取消剩余次数）。
2026-12-30 新增：`queueFull`（预约队列已满 3 项）、`queueBlocked`（预约校验模拟中已排队项届时无法开始，即「预约受阻」）、`notBusy`（当前无进行中的占用型活动，不可预约 / 取消预约）、`reservationNotFound`（取消预约的索引不存在）。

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
| `weekly_work` | 完成 15 次打工 | `work` | 15 | 60 / 15 |
| `weekly_study` | 完成 10 次学习 | `study` | 10 | 40 / 15 |
| `weekly_adventure` | 完成 3 次冒险 | `adventure` | 3 | 40 / 10 |

- 进度累计：`incrementWeeklyProgress(_:action:by:at:calendar:)` 先 `refreshWeeklyIfNeeded`，对动作匹配的周常目标进度 +1（封顶目标值）；打工 / 学习 / 冒险完成结算时累计。
- 领取校验 `claimWeeklyGoal(_:id:at:calendar:log:)`：先 `refreshWeeklyIfNeeded`；目标不存在 → `.unknownItem`；已领取 → `.alreadyClaimed`；进度不足 → `.taskNotComplete`；成功标记领取、发放贝壳与成长值（不受潮汐 / 家园加成）、`evaluateProgress`；`.weeklyGoalClaimed(goalID:)` 由 `recordProgressEvents` 对比生成。
- 周重置按本地日历周周一 0 点（`weekKey` 变化即重置进度与领取标记）；`canClaimWeeklyGoal` / `hasClaimableWeeklyGoal` 为纯推导；生蛋不重置当周目标。

#### 可重复课每日 1 次与红点综合

- 可重复课（`reading` / `swimming` / `music`）每门每本地自然日限报名 1 次：按报名时刻计入 `daily.repeatableDone`，本地日期变化恢复；卡片显示每日 1 次上限，达上限显示「今日已上」且禁用。复读潮属性翻倍在完成结算时按完成时刻本地日期判定。
- `GameRules.hasClaimableTask(state) = hasClaimableDailyTask(state) || hasClaimableCommission(state) || hasClaimableWeeklyGoal(state)`；`GameStore.hasClaimableTaskReward` 改用此判定 → 底部任务 Tab 红点（全部领取或跨日 / 跨周刷新后消失）。

### 4.16 活动预约执行队列（2026-12-30 新增）

- 入口与不变量：`activityQueue: [QueuedActivity]` 有序，最多 3 项（`maxQueueSize = 3`）；仅 `activity.isOccupied`（working / studying / adventuring）时可预约与取消；同一活动可重复排队（含当前进行中的活动本身）；`idle` / `sleeping` 时恒为空；生蛋传承与重置清空（`breedNextGeneration` / `makeInitialState` 置 `[]`）。
- `QueuedActivity`：`{ kind: ActivityState, id: String, count: Int }`，`kind` 仅 `.working` / `.studying` / `.adventuring`（job / course / adventure）；`count` 为预约次数 N（默认 1）。
- 活动标题 helper：`activityTitle(kind:id:)`（按 `kind` 查岗位 / 课程 / 地点名，未知回退 ID）；`activeActivityTitle` 沿用。
- 确定性投影 `projectQueue(_ state: GameState, at now: Date, calendar: Calendar = .current) -> QueueProjection`：从当前状态复制 `sim`，`time = now`，循环直到 `sim` 回到 `idle` 且队列为空（安全上限 200 轮）：
  - 若 `sim.activity.isOccupied`：取 `endAt = sim.activityEndAt`（缺失则清空活动与队列并标记 `blocked` 结束）；调用 `advance(&sim, by: endAt - time, floor: 0, startingAt: time, calendar: calendar, random: MinimumRandomSource(), log: log)`（与在线规则相同：逐单元时间衰减 / 健康 / 完成消耗 / 收益与成长值 / 学历 / 属性 / 课链进度 / 熟练度 / 掉落计数 / 今日潮汐按该单元完成时刻判定；`completeActivity` 的批次续接与预约自动开始逻辑在投影中同样生效，学费在模拟开始时刻扣除并记复读课当日次数），`time = endAt`；投影结束条件为 `sim` 回到 `idle`（队列为空或已因失败清空）。
  - `blocked = true` 条件：投影期间 `completeActivity` 的自动开始失败（本地 `GameEventLog` 中出现 `.activityQueueFailed`）或活动缺少 `activityEndAt`；`QueueProjection { state: GameState, time: Date, blocked: Bool }`。
  - 冒险带回贝壳按区间下限计：`MinimumRandomSource`（`RandomSource` 实现，`nextInt(in:)` 恒返回 `range.lowerBound`）保证模拟结果可达成；不模拟玩家主动领取的任务 / 委托 / 周常 / 联赛奖励（`completeJob` / `completeCourse` / `completeAdventure` 内的图鉴完成奖励、新手链贝壳等自动副作用照常计入）。
- 预约校验 `reservationStatus(kind:id:state:at:calendar:) -> ReservationStatus`（`{ maxCount: Int, blockReason: ReservationBlockReason? }`，纯推导）：
  1. `!state.activity.isOccupied` → `blockReason = .notBusy`（UI 不展示预约入口）；
  2. `state.activityQueue.count >= maxQueueSize` → `.queueFull`（预约已满）；
  3. `projectQueue(state, at: at, calendar: calendar)`；若 `blocked` → `.queueBlocked`（预约受阻）；
  4. 在投影结果 `proj.state` / `proj.time` 上校验候选活动：将 `proj.state` 复制为 `check`，调用对应开始函数 `startJob` / `startCourse` / `startAdventure(count: 1, at: proj.time, calendar:)`；返回错误映射 `blockReason`（`.conditionNotMet` → 生病中、`.requirementNotMet` → 未达门槛、`.insufficientEnergy` → 精力不足、`.insufficientShells` → 贝壳不足、`.alreadyCompleted` → 已完成、`.attributeMaxed` → 已满级、`.alreadyStudiedToday` → 今日已上、`.unknownItem` → 未知活动）；成功则 `maxCount = maxJobCount(proj.state, id:)` / `maxCourseCount(proj.state, id:, at: proj.time, calendar:)` / `maxAdventureCount(proj.state, id:)`。
  - `ReservationBlockReason` 标题文案：`queueFull` 预约已满、`queueBlocked` 预约受阻、`notBusy` 忙碌中、`sick` 生病中、`requirementNotMet` 未达门槛、`insufficientEnergy` 精力不足、`insufficientShells` 贝壳不足、`alreadyCompleted` 已完成、`attributeMaxed` 已满级、`alreadyStudiedToday` 今日已上、`invalidCount` 次数不足、`unknownItem` 活动不存在；`reservationFailureReason(for error: GameRuleError)` 用于自动开始失败 toast 的原因文案。
- `reserveActivity(_ state: inout, kind: ActivityState, id: String, at now: Date, count: Int = 1, calendar: Calendar = .current, log: GameEventLog? = nil) -> GameRuleError?`：校验顺序：`!isOccupied` → `.notBusy`；队列满 → `.queueFull`；投影 `blocked` → `.queueBlocked`；未知 ID → `.unknownItem`；按投影状态调用开始校验（返回对应 `GameRuleError`）；`count` 不在 `1...maxCount` → `.invalidCount`。成功追加 `QueuedActivity(kind:id:count:)`，不扣费、不占复读课当日次数、不改变当前活动，记录 `.activityReserved(title:count:)`（title 为活动名）。
- `cancelReservation(_ state: inout, at index: Int, log: GameEventLog? = nil) -> GameRuleError?`：`!isOccupied` → `.notBusy`；`index` 越界 → `.reservationNotFound`；否则移除该项（其余保留且顺序不变），记录 `.activityReservationCancelled(title:)`（title 为被取消项活动名）。
- 自动开始 `startNextQueuedActivity(_ state: inout, at now: Date, calendar: Calendar, log: GameEventLog?)`（由 `completeActivity` 在批次结束回到 `idle` 并清理批次字段后、`evaluateProgress` 之后调用）：队列为空直接返回；取出队首并从队列移除，按真实状态调用对应 `startJob` / `startCourse` / `startAdventure(count: head.count, at: now, calendar:, log:)`（与直接开始完全相同的校验与开始流程：课程此时扣学费并记复读课当日次数；次数不足 → `.invalidCount`）：成功 → 新活动成为当前活动（批次总次数 = 预约次数、剩余次数 = N − 1、`activityEndAt = now + 1800`、保持忙碌），记录 `.activityQueueStarted(title:)`；失败 → `state.activityQueue.removeAll()` 清空整个队列、保持 `idle` 与批次字段为 0，记录 `.activityQueueFailed(title:reason:)`（`reason = reservationFailureReason(for: error)`）。
- 与取消剩余的关系：`cancelRemainingActivity` 只修正当前批次字段，不读写 `activityQueue`；预约队列不受影响，当前单元完成后照常尝试开始队首。
- 事件音效：四条预约事件（`.activityReserved` / `.activityReservationCancelled` / `.activityQueueStarted` / `.activityQueueFailed`）`soundEffect == nil`。

---

## 5. 目录表（`Domain/*Catalog.swift`）

### 5.1 食品（6 种）、清洁用品（3 种）、玩具（6 种）、装饰品（6 种）

同 M1（字段与数值不变）。`ItemKind` 新增 `medicine`。`ConsumableItem` 与 `DecorationItem` 均新增 `detail`（商品详细文案，1–2 句风味介绍，与效果说明分开展示）与只读计算属性 `assetName`（`"item_\(id)"`，对应 `Assets.xcassets` 商品美术 imageset）；`DecorationItem` 不再有 `symbolName` 字段，展示改用商品美术图。详细文案全文见 `docs/superpowers/specs/2026-12-17-shop-detail-art-confirmation-design.md` §4。

- 分类（2026-12-18 评审修复）：商品分类以稳定枚举建模，不再用中文字符串比较——`ConsumableItem.category: ConsumableCategory`（`snack` 零食 / `food` 食物 / `feast` 大餐 / `cleaner` 清洁用品 / `sportToy` 运动玩具 / `puzzleToy` 益智玩具 / `modelToy` 模型玩具 / `medicine` 药品）、`DecorationItem.category: DecorationCategory`（`hanging` 挂饰 / `standing` 摆件 / `ambient` 氛围）；`categoryName` 保留为只读计算属性（返回枚举 `displayName`），展示文案不变。`ShopView` 分区过滤与 `PetHomeView` 装饰品摆放（摆件 / 非摆件）均按枚举判断。

### 5.2 药品（新增，`ItemCatalog.medicines`）

| id | 名称 | 价格 | 品类 | 效果文案 |
|----|------|------|------|----------|
| `cold_medicine` | 感冒药 | 20 | `medicine`（药品） | 治愈生病，健康恢复到 60（仅生病时可用） |

- `ItemCatalog.allConsumables = foods + cleaners + toys + medicines`；药品进背包、可在背包或宠物页生病提示条使用；`ConsumableItem.effectText`：数值效果按 M1 拼接，药品返回固定文案。
- 宠物医院为商店「服务」区条目（非道具，不入背包）：价格 30 贝壳，仅生病时可用，健康恢复到 80；常量 `ItemCatalog.hospitalName` / `hospitalFee` / `hospitalDetail`（效果文案）/ `hospitalDescription`（详细文案）/ `hospitalAssetName`（`item_hospital`）。

### 5.3 岗位 / 课程 / 联赛 / 冒险 / 家园 / 任务 / 委托 / 周常 / 成就 / 称号

见第 4 节各表；实现分别位于 `JobCatalog`、`CourseCatalog`、`LeagueCatalog`、`AdventureCatalog`、`HomeCatalog`、`TaskCatalog`、`QuestCatalog`（`DailyCommissionCatalog` / `WeeklyGoalCatalog`）、`AchievementCatalog`（含 `TitleCatalog`）；今日潮汐见 `TodayTide.swift`（声明顺序即轮换顺序）。所有目录项提供 `id`、中文 `name` 与查询辅助（`definition(id:)` / `job(id:)` / `commission(id:)` / `goal(id:)` 等）。

---

## 6. 代码引用的资源名

### 6.1 图片（`Assets.xcassets`）

- M1 已有 25 个 imageset：`turtle_{idle,hello,eat,bath,play,sleep}_{01..04}`、`home_lv1_cardboard`。
- M3 新增家园场景图（4 个，2026-12-16 已生成并导入 `Assets.xcassets`）：`home_lv2_leaves`、`home_lv3_shells`、`home_lv4_coral`、`home_lv5_palace`。归档与采用版本见 `docs/art-assets.md`。UI 在对应 imageset 缺失时回退显示 `home_lv1_cardboard`。
- 2026-12-17 新增 23 个商品美术 imageset：`item_<商品id>`（16 消耗品 + 6 装饰品：`item_seaweed_seed` … `item_starlight_projector`，另有医院服务 `item_hospital`），1024×1024 RGBA 透明底；归档与采用版本见 `docs/art-assets.md`。`ConsumableItem.assetName` / `DecorationItem.assetName` / `ItemCatalog.hospitalAssetName` 提供资源名。

### 6.2 音频（M4，`VirtualPet/VirtualPet/Audio/`）

- 短音效 14 个（`.m4a`，由 `tools/generate_audio.py` 脚本合成，随工程目录同步打包进 App）：`sfx_tap`、`sfx_purchase`、`sfx_feed`、`sfx_bath`、`sfx_play`、`sfx_hello`、`sfx_sleep`、`sfx_wake`、`sfx_levelup`、`sfx_claim`、`sfx_sick`、`sfx_heal`、`sfx_crack`、`sfx_hatch`；资源名映射见 `Domain/GameEvents.swift` 的 `SoundEffect.resourceName`。
- BGM 1 首：`bgm_main`（循环播放）。
- 播放由 `Services/AudioController.swift` 负责（`AVAudioPlayer`、`.ambient` 会话、按 `SettingsStore` 开关启停）；音频清单与使用位置见 `docs/art-assets.md`。

---

## 7. 迁移兼容与已知限制

- M1 存档读取：所有 M2/M3 新字段缺失时按默认补齐；`daily.date` 为空时在下一次 `evaluateProgress` 重置为今天；`education` 缺失回退 `.none`；`schemaVersion` 保持 `1`。
- M1 `advance` 对 `working` / `studying` / `adventuring` 空转的限制已解除；`GameRules` 各可变入口新增 `at now: Date`、`calendar`、`log` 参数（M1 测试已同步更新）。
- 在线 tick 仍每秒 `persist()`（存档仍较小）；写入失败时 toast 提示「存档保存失败」一次，写入成功后恢复可再次提示（不静默吞错，也不逐秒刷屏）。
- 时间衰减与活动结算的事件驱动分段仅在 M2 规则层实现；`advance` 的迭代上限 100,000 防异常数值死循环。
- 随机（冒险）在完成时抽取；同一种子 / 同一状态 / 同一时段可复现。
- 2026-12-21 节奏校准与轻量玩法兼容：新增 `daily.repeatableDone` / `daily.commissionIDs` / `daily.commissionProgress` / `daily.commissionClaimed`、`weekly.weekKey` / `weekly.progress` / `weekly.claimed`、`jobCounts` 均按「缺字段补默认」读取，不判损坏；旧档同日缺 `commissionIDs`（或列表异常：为空 / 重复 / 含未知 ID）时由 `refreshDailyIfNeeded` 按当日日期补齐，不动已有进度；`weekly.weekKey` 为空时首次 `evaluateProgress` 重置为本周；旧档学历 / `completedCourses` / 成就 / 称号 / 图鉴 / 回忆录不回退不补偿，后续课程与岗位按新门槛（学历 + 属性）动态判定，补属性即可继续；`jobCounts` 默认空（熟练度从 0 星累计）。
- 2026-12-28 短时长活动单元兼容：新增 `courseLessonProgress` / `adventureDropProgress` 缺失按 `[:]` 补齐、解码丢弃 `value <= 0`；旧档正在进行的打工 / 学习 / 冒险（`activityEndAt` 按旧长时长）在首次结算（`settleOffline` 开头，含时钟回退分支前）钳制为 `now + 1800` 秒（`maxActivityDuration`）；已获学历、已完成课程不回退；岗位星级按 `jobCounts` 累计次数 / 10 重算（可能高于旧档星级，`jobStarUp` 事件仅在前后星级变化时产生）；旧档已获得的冒险掉落道具与纪念品不回退，掉落计数从 0 起算；周常目标沿用当周已累计进度，目标值改为 15 / 10 / 3（已超目标的进度按目标值封顶）。
- 2026-12-29 活动次数选择兼容：新增 `activityTotalCount` / `activityRemainingCount` 缺失按 `0` 补齐；旧档进行中的打工 / 学习 / 冒险若 `activityTotalCount` 为 0 视为 1 次（当前单元照常完成、进度卡按单次显示）；`activityRemainingCount` 钳制为 `0...max(0, activityTotalCount − 1)`；`idle` / `sleeping` 读档归一为 `0` / `0`；旧档完成续接与取消剩余规则同样生效；生蛋传承随空闲清零。
- 2026-12-30 预约队列兼容：新增 `activityQueue` 缺失按 `[]` 补齐；解码逐条过滤非法条目（`kind` 非 `working` / `studying` / `adventuring`、`id` 不在对应目录）、`count` 钳制 `≥ 1`、截取前 3 项；`idle` / `sleeping` 读档归一为 `[]`；不升级 `schemaVersion`；旧档进行中的活动可立即预约；生蛋传承 / 重置清空。
