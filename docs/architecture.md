# 丸子龟（VirtualPet）架构（M1–M4 + 开局领养分幕式开场 + 游戏化视觉改版 + 任务可领取红点 + 节奏校准与轻量玩法 + 活动次数选择与取消剩余 + 活动预约执行队列）

- 状态：M1–M4 + 开局领养分幕式开场 + 游戏化视觉改版 + 任务可领取红点 + 节奏校准与轻量玩法 + 活动次数选择与取消剩余 + 活动预约执行队列实现事实源（以实际代码为准，2026-12-30 回写）
- 关系：需求见 `docs/superpowers/specs/2026-12-16-virtualpet-game-design.md`（唯一需求事实源）；字段、数值与存档细节见 `docs/data-model.md`；架构基线与边界原则见 `.qoder/rules/20-architecture.md`；素材与音频清单见 `docs/art-assets.md`
- 范围：记录已实现的 M1（照料经济）、M2（成长经营）、M3（长线系统与家园）、M4（设置 / 音频 / 打磨）、开局领养分幕式开场（四幕 + 破壳演出）、游戏化视觉改版（暖色浅色主题、内置中文圆体、场景即主界面、卡片化二级页、自绘 Tab 栏、游戏风弹窗）、日常任务可领取红点提醒、节奏校准与轻量玩法（岗位熟练度 / 今日潮汐 / 每日委托 / 周常目标 / 复读课每日限次）与短时长活动单元（2026-12-28：全部打工 / 学习 / 冒险单元 30 分钟、学历与进修短课链、冒险累计必掉、熟练度每 10 次升 1 星、周常与成就计数重定、旧档兼容）与活动次数选择与取消剩余（2026-12-29：`activityTotalCount` / `activityRemainingCount`、次数上限确定性模拟、批次逐单元续接、取消排队剩余次数、成长页卡片内次数步进器与进度卡「第 k / N 次」）与活动预约执行队列（2026-12-30：`activityQueue` 最多 3 项、`QueuedActivity`、占用型活动进行中可预约打工 / 学习 / 冒险、轮到它时确定性投影校验与次数上限、当前活动结束后自动开始、自动开始失败清空队列、成长页预约按钮 / 队列行 / 取消二次确认、离线自动执行）的模块、数据流、文件职责、渲染与已知偏差

---

## 1. 分层与依赖方向

依赖方向单向：**UI → Store → Domain / Services**；Domain 不依赖任何外层（只 `import Foundation`）。UI 不直接读写文件系统或持久化；养成逻辑、数值与时间推进全部在 Domain / Store，渲染层不持有业务状态。

工程默认 `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`、`SWIFT_APPROACHABLE_CONCURRENCY = YES`：Domain / Services 类型显式标注 `nonisolated`（可在任意线程独立测试），Store 与 UI 遵循默认 `MainActor` 隔离。

| 层 | 文件 | 职责 | 约束 |
|----|------|------|------|
| **Domain** | `Domain/GameState.swift`、`GameStateModels.swift`、各目录（`ItemCatalog` / `JobCatalog` / `CourseCatalog` / `LeagueCatalog` / `AdventureCatalog` / `HomeCatalog` / `TaskCatalog` / `QuestCatalog` / `AchievementCatalog`）、`TodayTide.swift`、`CareInteractionRules.swift`、`GameEvents.swift`、`RandomSource.swift`、`GameRules+Time/+Actions/+Activities/+Progress/+Quests.swift` | 值类型状态模型、商品 / 岗位 / 课程 / 联赛 / 冒险 / 家园 / 任务 / 成就称号图鉴目录、今日潮汐 `TodayTide`、每日委托 / 周常目标目录 `QuestCatalog`、纯静态函数 `GameRules`（时间推进与分段结算、照料动作、购买医疗、打工 / 学习 / 联赛 / 冒险 / 家园 / 任务、进度归一化、成就称号图鉴、回忆录、生蛋传承）、委托与周常规则 `GameRules+Quests`、事件定义 `GameEvent`、随机源协议 | 纯 Swift `nonisolated` 值类型与纯函数；仅 `import Foundation`；禁止 `import SwiftUI` / `UIKit`；可脱离 UI 单测 |
| **Services** | `Services/GameClock.swift`、`SaveRepository.swift`、`SettingsRepository.swift`、`AudioController.swift` | 时间来源（`GameClock`）；本地 JSON 存档读写（版本探测、损坏备份、`clear()`）；设置持久化（`GameSettings` + `UserDefaultsSettingsRepository`）；音频播放（`AVAudioPlayer`，`AVAudioSession` `.ambient`） | 时间 / 存档 / 设置协议实现为 `nonisolated`，经构造参数注入；`AudioController` 由 App 根创建并注入 UI / Store 回调；测试注入 `TestClock` / `InMemorySaveRepository` / `InMemorySettingsRepository`，Preview 注入 `Preview*Repository` |
| **Store** | `Store/GameStore.swift`、`Store/SettingsStore.swift` | `GameStore`：`@Observable` 唯一权威状态源（`state`、`isBlocked`、`notice`、`toasts`、`onSound`），读档与离线结算、可用性属性、全部意图入口、时间推进、事件 → toast / 音效、生命周期、落盘、重置存档；`SettingsStore`：`@Observable` 设置状态（音效 / BGM 开关），即时持久化，与游戏存档独立 | 不 import SwiftUI；只通过 `GameRules` 与 Services 协议协作；`SettingsStore` 不依赖 `GameStore` |
| **UI** | `VirtualPetApp.swift`、`App/RootView.swift`、`App/AppTab.swift`、`Features/*`、`Support/*` | SwiftUI 视图只读 store / settingsStore 并经意图方法改状态；5 Tab（宠物 / 成长 / 商店 / 任务 / 档案）+ 自绘导航 `GameTabBar` + 游戏风弹窗 `.gameDialog` + 卡片式 Toast + 设置页 + 开局领养四幕 / 破壳演出；`PetStageScene` 只渲染、不做业务逻辑；`Support/*` 提供主题配色字体（`GameTheme`）、背景、共享卡片 / 进度条 / 分段条 / 图标徽章、按钮样式、弹窗、Tab 栏、活动展示、倒计时、道具图标映射与 Preview 支撑 | 不直接读写持久化 / 文件系统；不在 `body` 写业务规则；图标资源通过 `Assets.xcassets` / Audio 目录名引用，不引用 `art/`、`vibe_images/` 路径 |

`GameStore` 关键接口：

- 状态：`state: GameState?`（`private(set)`）、`isBlocked: Bool`（`private(set)`）、`notice: String?`（可写，`clearNotice()` 清除）、`toasts: [GameToast]`（`private(set)`，`dismissToast(_:)` 移除）、`onSound: ((SoundEffect) -> Void)?`。
- 可用性计算属性（委托 `GameRules`，`state == nil` 时为 `false`）：`canGreet` / `canFeed` / `canBath` / `canPlay` / `canSleep` / `canWake` / `isSick` / `canTakeMedicine` / `canHospital` / `canRequestAid` / `canUpgradeHome` / `canBreed` / `hasClaimableTaskReward`（任一日常任务 / 每日委托 / 周常目标达成未领，`GameRules.hasClaimableTask`）/ `canCancelRemainingActivity`（进行中且排队剩余次数 > 0）；方法 `canStartJob(_:)`、`canStartCourse(_:)`（按 `clock.now` 判定，含复读课今日限次与折后学费）、`canStartAdventure(_:)`、`maxJobCount(id:)`、`maxCourseCount(id:)`（按 `clock.now`）、`maxAdventureCount(id:)`（次数上限）、`reservationStatus(kind:id:)`（预约状态：`maxCount` + 禁用原因，按 `clock.now` 投影）、`canReserve(kind:id:)`、`maxReserveCount(kind:id:)`、`canChallengeLeague(_:)`、`canClaimDailyTask(_:)`、`canClaimCommission(_:)`、`canClaimWeeklyGoal(_:)`；只读 `todayTide`（按 `clock.now` 的今日潮汐）、`payableTuition(for:)`（折后应缴学费）、`hasStudiedToday(courseID:)`（可重复课今日是否已上）。
- 意图入口（返回 `Bool`，表示规则错误是否为空；内部统一走 `mutate`）：`greet()`、`feed(itemID:)`、`bath(itemID:)`、`play(itemID:)`、`sleep()`、`wake()`、`buyConsumable(itemID:)`、`buyDecoration(itemID:)`、`takeMedicine()`、`goHospital()`、`requestAid()`、`startJob(id:count:)`、`startCourse(id:count:)`、`startAdventure(id:count:)`（`count` 默认 1，传所选次数）、`cancelRemainingActivity()`（取消批次排队剩余次数，`@discardableResult`）、`reserveJob(id:count:)` / `reserveCourse(id:count:)` / `reserveAdventure(id:count:)`（`count` 默认 1，入预约队列，无音效）、`cancelReservation(at:)`（按序号取消预约，`@discardableResult`）、`challengeLeague(event:)`、`upgradeHome()`、`claimDailyTask(id:)`、`claimCommission(id:)`、`claimWeeklyGoal(id:)`、`equipTitle(id:)`、`breedNextGeneration(name:)`；另有 `completeOnboarding(name:)`（建档并落盘）与 `resetSave()`（清档，不动设置）。
- 时间与生命周期：`tick()`、`handleForeground()`、`handleBackground()`。
- 界面反馈：`playUISound(_:)`（转发到 `onSound`，用于 Tab 切换、设置入口、设置开关预览等）。
- 私有：`loadInitial()`、`mutate(sound:_:)`、`emit(_:)`、`enqueueToast(_:)`、`persist()`。

`SettingsStore` 关键接口：`settings: GameSettings`（`private(set)`）、`setSoundEnabled(_:)`、`setBGMEnabled(_:)`（变更即 `repository.save`，同值不重复落盘）。

---

## 2. 数据流

### 2.1 启动与读档

`VirtualPetApp` 创建 `@State private var store = GameStore()`、`settingsStore = SettingsStore()`、`audio = AudioController()` → `RootView(store:settingsStore:audio:)`。`GameStore.init` 调用 `loadInitial()`：

- 无存档 → `state = nil` → `RootView` 显示 `OnboardingView`；
- 有存档 → `settleOffline(at: now, random: random, log:)` + `recordProgressEvents` + `persist()` + `emit(log)`（离线期间的活动完成 / 生病 / 阶段变化等转 toast 与音效）→ `state` 非空 → `RootView` 显示 5 Tab 主页；
- 损坏 → `state = nil` + `notice`（弹窗提示后回到领养流程）；
- 高版本 → `state = nil` + `isBlocked = true` + `notice`（`RootView` 显示只读阻塞文案，不显示领养页）。

读写细节见 `docs/data-model.md` 第 2 节。

冷启动阶段由系统按 `Info.plist` 的 `UILaunchScreen` 显示启动屏（`launch_background` 奶油底 + 居中 `launch_mascot` 挥手小龟，无 storyboard）；启动屏不读取存档、不参与业务状态，App 初始化完成后直接过渡到 `RootView`。

### 2.2 用户意图与单向流

```
用户点击 / 手势
  → 视图调用 store 意图（greet / feed / … / breedNextGeneration 等）或 completeOnboarding(name:)
  → GameStore.mutate(sound:_:)：
       先按 delta = now - lastUpdatedAt 以 floor 0 补齐在线时间推进（delta < 0 仅重置 lastUpdatedAt 不衰减）
       再调用对应 GameRules 纯函数校验并变更 GameState（传入 GameEventLog）
       无论成败均调用 recordProgressEvents(before:after:at:log:) 对比前后状态生成进度事件（失败意图也保留已补齐时间内触发的生病等事件）
       用新值替换 state（连同失败意图也落盘已补齐的时间）
       成功且有显式 sound 时回调 onSound
  → emit(log)：逐条事件转 toast（toastText）并按 soundEffect 回调 onSound
  → persist() → SaveRepository.save → JSONFileSaveRepository（原子写 save.json）
  → @Observable 触发视图刷新
```

- 规则失败不抛错到 UI：意图返回 `Bool`；按钮可用性由 `store.canX && !isLocked` 提前禁用，规则层再做二次校验。
- 领养：`OnboardingView` 四幕式开场（`OnboardingAct`：相遇 `meet` → 取名 `naming` → 破壳 `hatching` → 初见 `firstMeet`），流程状态只在视图内；仅第 4 幕点「带{名字}回家」调用 `store.completeOnboarding(name:)`，内部经 `GameRules.makeInitialState` 建档并立即落盘；前三幕退出 App 不产生存档。幕 3 与生蛋传承共用 `HatchPerformanceView`（`AdoptionSceneView` 场景背景 + `HatchEggView` 蛋三态 + `HatchBurstView` 粒子爆开 + `PetStageView` 小龟 idle / hello + 三句旁白 + `.crack` / `.hatch` 音效，约 4 秒单时间线；开启「减弱动态效果」省去摇晃 / 粒子 / 白闪，时间线时长不变）。
- 生蛋传承：档案页「生蛋」（`canBreed` 要求活动空闲且阶段 ≥ 成年龟、学历 ≥ 大学，忙碌中入口不显示）→ 二次确认（保留 / 重置说明）→ `GenerationNamingView`（取名必填、`validateGenerationName` 校验非空且 ≠ 上一代；「取消」放弃且不丢进度）→ 整屏 `HatchPerformanceView`（与开局相同的破壳演出，含 `adopt_nest` 背景与三句旁白；演出期间无取消按钮）→ 结束后 `store.breedNextGeneration(name:)`，失败回到取名页（`pendingName` 复位、不新增错误提示），成功触发 `.generationBorn` 事件（toast + 音效）。
- 重置存档：设置页「重置存档」→ 二次确认 `store.resetSave()`：`repository.clear()` 失败时入队「存档重置失败」toast 并返回 `false`（保留当前 `state`、`notice` 与 `toasts`）；成功后 `state = nil`、清空 `notice` 与 `toasts`；下次进入领养流程；`SettingsStore` 不受影响。

### 2.3 在线时间推进（1 秒 tick）

`RootView` 的 `.task` 循环：

```swift
store.onSound = { effect in audio.play(effect) }
audio.applySettings(settingsStore.settings)
while !Task.isCancelled {
    store.tick()
    try? await Task.sleep(for: .seconds(1))
}
```

`tick()` 仅在 `isForeground == true` 且存在 `state` 时执行：`delta = now - lastUpdatedAt`；`delta > 0` 以 `floor = 0` 调用 `GameRules.advance`（事件驱动分段：活动结束点、睡眠回满点、健康跨阈值等；不传 `autoSleepIdleThreshold`，前台空闲不会自动入睡）→ `recordProgressEvents` → 按节流落盘 → `emit(log)`；`delta == 0` 直接返回；`delta < 0` 重置 `lastUpdatedAt = now` 并落盘（不衰减）。

落盘节流（2026-12-18 评审修复）：`tick()` 每次仍更新内存状态，但仅在本次 `log.events` 非空，或距上次成功落盘 ≥ 10 秒（`tickPersistInterval`，从未成功落盘也算）时调用 `persist()`；写入失败不更新 `lastPersistAt`，下一个 tick 继续尝试（toast 仍由失败标记去重）。`mutate` / `completeOnboarding` / `handleForeground` / `handleBackground` 与 `delta < 0` 分支不受节流影响，仍立即落盘。代价：杀进程时至多丢失约 10 秒在线衰减，下次启动由 `settleOffline`（floor 10）重新结算，误差在秒级。

### 2.4 前后台生命周期

`RootView.onChange(of: scenePhase)`：

| scenePhase | 调用 | 行为 |
|------------|------|------|
| `.active` | `store.handleForeground()` + `audio.handleForeground()` | `isForeground = true`；有存档则 `settleOffline`（7 天上限、floor 10、时钟回退处理、离线空闲满 1 小时自动入睡、回前台满精力自动醒）→ 进度事件 → 落盘 → `emit`；BGM 按开关恢复 |
| `.background` | `store.handleBackground()` + `audio.handleBackground()` | `isForeground = false`；`persist()` 保存当前状态；BGM 暂停 |
| `.inactive` | 不处理 | — |

**`isForeground` 守卫存在的原因**：回到前台时 `scenePhase` 回调与 1 秒 `.task` tick 的先后顺序不受保证。若 tick 先于 `handleForeground()` 执行且无守卫，会按在线规则（floor 0）消耗掉整段离线时间，绕过离线保底（floor 10）。因此 `tick()` 在非前台时直接跳过，离线时段统一由 `handleForeground()` 的 `settleOffline` 以 floor 10 结算。这是对计划中 `scenePhase == .background → store.saveNow()` 的**有意偏离**（见第 6 节）。

### 2.5 设置与音频流

```
SettingsView 开关 → SettingsStore.setSoundEnabled / setBGMEnabled
  → repository.save（UserDefaults，键 virtualpet.settings.*）
  → RootView.onChange(of: settingsStore.settings) → audio.applySettings(settings)
       soundEnabled=false → 后续 play 直接跳过
       bgmEnabled=false → bgmPlayer.stop()；true → 按需加载并循环播放
  → SettingsView 内同时直接调用 audio.applySettings（保证音效开启预览即时生效）
GameStore 意图 / 事件 → onSound?(effect) → AudioController.play(effect)
RootView.onChange(of: selectedTab) → store.playUISound(.tap)
```

### 2.6 UI 瞬时状态

- `PetHomeView`：`pickerKind`、`pendingSelection`（sheet 选择后延迟到 `onDismiss` 启动交互）、`interaction`、`stageAction`、`isBusy`、`showHomeSheet`、`showSettings`、`rewards: [FloatingReward]`（舞台飘字，1.05 秒后自动移除；`accessibilityReduceMotion` 开启时只淡出不上浮）、`interactionSuccessTrigger`（轻交互成功判定触觉计数，`.sensoryFeedback(.impact(weight: .light), trigger:)`）、`cancelRemainingConfirmation`（取消剩余次数二次确认）；`verticalSizeClass == .compact` 时内容列改为可滚动。
- 游戏风弹窗（`.gameDialog`，替代系统 alert，状态 Bool + 计算属性 `Binding<GameDialogConfig?>`）：`RootView.noticeDialog`（`store.notice`）、`ArchiveView.breedDialog`（`showBreedConfirm`，确认后捕获 `breedPreviousName` 并打开 `showBreedNaming`）、`HomeUpgradeSheet.confirmDialog`（`showConfirm`）、`SettingsView.resetDialog`（`showResetConfirm`）、`OnboardingView.failureDialog`（`createFailed`）、`ShopView.purchaseDialog`（`pendingPurchase`，卡片价格按钮二次确认）、`ShopDetailSheet.confirmDialog`（`showConfirm`，详情购买 / 就医二次确认）、`PetHomeView.cancelRemainingDialog`（`cancelRemainingConfirmation`，标题「取消剩余 N 次？」，确认后 `store.cancelRemainingActivity()`，剩余次数归零时自动关闭）与 `GrowthView.activeDialog`（优先取消剩余确认同前；其次预约取消确认 `pendingQueueCancelIndex`，标题「取消预约「<活动名>」？」，内容「进行中的活动不受影响」，确认后 `store.cancelReservation(at:)`，队列收缩后越界自动置空）。
- `GrowthView` / `ShopView` / `ArchiveView` 的 `segment`、`TasksView` 无分段；`GrowthView` 另有 `selectedCounts: [String: Int]`（各条目卡片步进器已选次数，key = `job:<id>` / `course:<id>` / `adventure:<id>`，默认 1、按上限钳制、开始成功后清回）与 `cancelRemainingConfirmation`；`ShopView` 另有 `detailSelection: ShopDetailSelection?`（详情弹层 `.sheet`）、`pendingPurchase: ShopDetailTarget?`；`ShopDetailSheet` 另有 `showConfirm`；`ArchiveView` 的 `showBreedConfirm` / `showBreedNaming` / `breedPreviousName`（在生蛋前捕获上一代名字，避免传承后取到新名字）；`GenerationNamingView` 的 `name` / `errorText` / `pendingName`；`SettingsView` 的 `showResetConfirm`；`OnboardingView` 的 `act` / `name` / `createFailed` / `isNameFocused`（另含子视图 `OnboardingStepDots`）。
- `RootView.selectedTab: AppTab`（`.pet` / `.growth` / `.shop` / `.tasks` / `.archive`）仅用于 UI 展示、动画与防连点锁定（`isLocked = isBusy || interaction != nil`），**不是游戏状态**，不进入 `GameState`、不落盘。
- 底部 Tab 红点：`RootView` 由 `store.hasClaimableTaskReward`（= `GameRules.hasClaimableTask`：任一日常任务 / 每日委托 / 周常目标达成未领）生成 `badgeTabs`（仅 `.tasks`）传给 `GameTabBar`；全部领取或跨日 / 跨周刷新清空后消失；红点由状态实时推导，不进入 `GameState`、不落盘。
- `CareInteractionOverlay`（2026-12-21 重做为舞台内轻交互层，挂在 `stage(_:)` 渐隐遮罩之后的 `.overlay`，接收完整 `CareInteractionRequest` + `stageScale`）：喂食拖动食物到嘴边目标圈 / 洗澡滑动擦泡泡 / 玩耍上滑抛出；交互元素为所选道具商品美术图 `item_<id>` 与道具名胶囊，按舞台边长比例围绕乌龟定位（宠物方格 `p = 0.55 × S × stageScale`、中心 `(0.5S, 0.68S)`，坐标原点左上、y 向下）；成功判定通过瞬间 `onSuccessGesture` 触发轻触感并禁用取消；成功（`onSuccess`）时由 `PetHomeView.complete(_:)` 调用 `store.feed/bath/play`；取消（`onCancel`）只关闭轻交互层，不调用 store、不消耗道具、不加数值。
- 道具面板 `ItemPickerSheet` 选择道具后写入 `pendingSelection`，在 sheet `onDismiss` 时打开对应轻交互；库存为空时只显示「去商店」（切到商店 Tab，不消耗任何状态）。
- 演出时长（打招呼 1.5 秒；喂食 / 洗澡 / 玩耍 1.2 秒）只控制 `stageAction` 重置与 `isBusy` 解锁时机，不影响规则计算与落盘时机（成功即落盘）。
- `Support/CountdownViews.swift` 的 `ActivityProgressView` 用 `TimelineView` 每秒刷新，展示活动中符号 + 名称 +「第 k / N 次」（`totalCount > 1` 时）+ 倒计时 + 进度条，`remainingCount > 0` 且传入 `onCancelRemaining` 时显示「取消剩余 N 次」按钮（宠物页活动栏、成长页置顶）。

---

## 3. 组件 / 文件职责表

### App 与入口

| 文件 | 层 | 职责 |
|------|----|------|
| `VirtualPet/VirtualPet/VirtualPetApp.swift` | App 入口 | `@main` App；创建 `store`、`settingsStore`、`audio` 三个 `@State` 实例；`WindowGroup` 注入 `RootView(store:settingsStore:audio:)` |
| `VirtualPet/VirtualPet/App/AppTab.swift` | UI | 底部 5 Tab 枚举：`pet` / `growth` / `shop` / `tasks` / `archive`，含 `title` 与 `symbolName`（`GameTabBar` 展示用） |
| `VirtualPet/VirtualPet/App/RootView.swift` | UI | 根视图：阻塞文案 / `OnboardingView` / `TabView` 隐藏系统 tab bar + 外层 `safeAreaInset` 自绘 `GameTabBar` 胶囊导航（导航栏无底色带，页面渐变延伸到底部）；`GameTabBar` 传入由 `store.hasClaimableTaskReward` 推导的 `badgeTabs`（日常任务可领取时 `.tasks` 显示红点）；`TabPage` 给每个 Tab 页内容补一块与导航栏等高的透明底部 `safeAreaInset`（高度由 `onGeometryChange` 实测，首帧默认 66），避免动作栏 / 滚动内容被悬浮导航遮挡；1 秒 `.task` 调 `store.tick()` 并连接 `onSound`、应用初始设置；`onChange` 监听设置变化（应用音频）、Tab 切换（tap 音效）、`scenePhase` 生命周期（store + audio）；`store.notice` 经 `.gameDialog(noticeDialog)` 弹出；顶部 `ToastOverlay`（`store.toasts` 卡片式浮层，点击关闭，最多保留 6 条） |

### Domain

| 文件 | 职责 |
|------|------|
| `Domain/GameState.swift` | `ActivityState`、`QueuedActivity`（预约条目：`kind` / `id` / `count`，宽松解码：未知 kind → `.idle`、缺省 count → 1，`isValid` 校验目录存在且为打工 / 学习 / 冒险）、`PetStats`、`GameState`（含 `weekly`、`jobCounts`、`courseLessonProgress`、`adventureDropProgress`、`activityTotalCount` / `activityRemainingCount` 活动批次字段、`activityQueue` 预约队列）：M1–M3 字段默认值、`Codable`、解码缺省补齐与钳制（`MemoirEntry` 空 id 过滤、进度字典丢弃非正值、批次字段越界钳制与空闲归一为 0、预约队列过滤非法项并截断为 `maxQueueSize`、非占用状态清零等） |
| `Domain/GameStateModels.swift` | `PetAttributes`、`EducationLevel`、`GrowthStage`、`DailyState`（扩展：`repeatableDone` 与委托字段）、`WeeklyState`、`OnboardingState`、`GameCounters`、`CodexState`、`MemoirEntry`、`LineageRecord` |
| `Domain/ItemCatalog.swift` | `ItemKind`（含 `.medicine`）、`ConsumableCategory` / `DecorationCategory`（稳定分类枚举与 `displayName`）、`ConsumableItem`、`DecorationItem`（`categoryName` 为展示用计算属性）、`ItemCatalog`（6 食品 / 3 清洁 / 6 玩具 / 6 装饰品 / 1 药品、`allConsumables`、宠物医院常量） |
| `Domain/JobCatalog.swift` | 8 个岗位（基础 5 + 专精 3）、门槛 / 时长 / 消耗 / 收益（2026-12-28 起全部 30 分钟单元，收益与消耗按原时薪比例重定）；`deep_sea_captain` 门槛智力 ≥ 84 |
| `Domain/CourseCatalog.swift` | 9 门课程（基础 6 + 进修 3）、门槛 / 时长 / 节数（`lessonCount`：小学与可重复课 1 节、中学 2 节、大学与进修 4 节）/ 学费 / 奖励；属性门槛前置与学费重定（100 / 280 / 1200 / 2400 / 800 / 800）；2026-12-28 起全部课程 30 分钟单元、`growth` 为每节成长值 |
| `Domain/LeagueCatalog.swift` | `LeagueEvent`（3 赛事）× `LeagueTier`（5 段位）、门槛 / 奖励、徽章 ID 生成与解析、`medalName` |
| `Domain/AdventureCatalog.swift` | 4 个冒险地点 + 4 个纪念品（门槛 / 时长 / 消耗 / 收益 / 掉落 / `dropInterval` 每 2 / 4 / 6 / 8 次必掉 1 件）；2026-12-28 起全部 30 分钟单元 |
| `Domain/HomeCatalog.swift` | 5 级家园（名称 / 符号 / 场景 imageset 名 / 升级费用 / 效果文案 / 加成）；Lv2–Lv5 升级费用 300 / 1000 / 3000 / 15000 |
| `Domain/TaskCatalog.swift` | 3 项日常任务 + 6 步新手任务链（标题 / 说明 / 目标 / 奖励） |
| `Domain/QuestCatalog.swift` | `QuestAction`、6 条每日委托池（`DailyCommissionCatalog`）与确定性选取 2 条、3 条周常目标（`WeeklyGoalCatalog`；2026-12-28 起 15 / 10 / 3 次） |
| `Domain/TodayTide.swift` | 8 条今日潮汐池（声明顺序即轮换顺序）、`tide(for:calendar:)`、`displayText`、`repeatableAttribute` |
| `Domain/AchievementCatalog.swift` | 20 项成就（`AchievementDefinition`）、9 个称号（`TitleCatalog`）、`CodexSection`（4 分区、完成称号与贝壳奖励） |
| `Domain/CareInteractionRules.swift` | 轻交互按舞台边长比例的阈值与判定：喂食命中（距嘴边目标点 ≤ 0.13 × 舞台边长）、洗澡（需累计滑动 0.58 × 舞台边长、`accumulatedBathDistance`、泡泡进度 `poppedBubbleCount` 按 i/6 擦破）、玩耍（上滑 −dy > 0.27 × 舞台边长），供 `CareInteractionOverlay` 与单测共用 |
| `Domain/GameEvents.swift` | `SoundEffect`（14 种，`resourceName`）、`GameEvent`（`toastText` / `soundEffect`）、`GameEventLog`；新事件 `.jobStarUp`（无音效）/ `.commissionClaimed` / `.weeklyGoalClaimed`（`.claim`）/ `.activityRemainingCancelled(title:remaining:)`（无音效，toast「已取消剩余 N 次「活动名」」）/ `.activityReserved(title:count:)` / `.activityReservationCancelled(title:)` / `.activityQueueStarted(title:)` / `.activityQueueFailed(title:reason:)`（后四条均无音效；toast「已预约「活动名」」或「已预约「活动名」×N」、「已取消预约「活动名」」、「已开始预约的「活动名」」、「预约的「活动名」未能开始（原因），预约已取消」） |
| `Domain/RandomSource.swift` | `RandomSource` 协议、`SystemRandomSource`、`SeededRandomSource`（冒险掉落可复现）、`MinimumRandomSource`（固定返回区间下限，供预约队列投影模拟零随机性） |
| `Domain/GameRules+Time.swift` | `advance` / `settleOffline` / `offlineInterval`：事件驱动分段（活动结束点、睡眠回满点、健康阈值、离线空闲满 1 小时自动入睡）、离线自动入睡期间睡满不醒与回前台满精力自动醒、健康生病与自然恢复、家园加成、7 天上限、时钟回退、活动完成结算入口；`maxActivityDuration = 1800`（`settleOffline` 开头将旧长时长活动的 `activityEndAt` 钳制为 `now + 30 分钟`，含时钟回退分支之前）；打工 / 学习 / 冒险完成结算加入熟练度、今日潮汐、复读潮、委托与周常进度钩子；课程完成按短课链推进（每节成长值与计数，最后一节发放学历 / 属性 / 回忆录 / 新手链，可重复课保持原逻辑）；冒险完成按 `dropInterval` 累计次数满额抽取 1 件并清零计数；`completeActivity` 每单元结算后按剩余次数与续接条件（未生病 / 门槛满足 / 精力足够 / 课程未结业）续接下一单元（剩余 −1、`activityEndAt = 完成时刻 + 1800`）或回空闲并清空批次字段、随后调用 `startNextQueuedActivity` 自动开始队首预约；`maxBatchCount` / `advanceAwakeUnit` 复用清醒积分与完成消耗做次数上限确定性模拟（安全上限 100）；进行中活动缺失 `activityEndAt` 时回空闲、清批次字段并清空预约队列 |
| `Domain/GameRules+Actions.swift` | `GameRuleError`、`validateName`、`makeInitialState`、照料动作 `canX` / 执行、`purchaseConsumable` / `purchaseDecoration`、`takeMedicine` / `goHospital` / `requestAid`（含求助兜底）；`GameRuleError.alreadyStudiedToday`、照料潮成长值、委托进度钩子 |
| `Domain/GameRules+Activities.swift` | `startJob` / `startCourse` / `startAdventure` / `challengeLeague` / `upgradeHome` / `claimDailyTask` / `hasClaimableDailyTask` / 各 `canX`、活动完成结算（打工 / 学习 / 冒险）；`canStartCourse(_:id:at:calendar:)`、`tuition(for:at:calendar:)`、`tuitionDue(for:state:at:calendar:)`、`completedLessons(for:state:)`（短课链在学进度，续报跳过门槛 / 已完成 / 属性上限 / 今日次数 / 贝壳校验且应缴学费为 0）、`hasStudiedRepeatableToday`、`jobStars` / `jobStarText`（`jobStarsPerLevel = 10`，5 星封顶）；`maxJobCount` / `maxAdventureCount`（基于 `maxBatchCount` 确定性模拟）、`maxCourseCount`（课链剩余节数 / 可重复课 1 次）、`startJob` / `startCourse` / `startAdventure` 的 `count` 参数与 `1...上限` 校验（`.invalidCount`）、`canCancelRemainingActivity` / `cancelRemainingActivity`（作废排队剩余次数、修正总次数为当前单元序号并记录 `.activityRemainingCancelled`，`.nothingToCancel`）；`GameRuleError.queueFull` / `.queueBlocked` / `.notBusy` / `.reservationNotFound` |
| `Domain/GameRules+Queue.swift` | 预约执行队列规则：`maxQueueSize = 3`、`activityTitle(kind:id:)`、`QueueProjection`、`ReservationBlockReason`（12 种禁用原因与 `title` 文案）、`ReservationStatus`（`maxCount` + `blockReason`）、`projectQueue`（复制状态以 `floor: 0` + `MinimumRandomSource` 循环推进到队尾结束时刻，检测 `.activityQueueFailed` 或超时判 blocked，安全上限 200 轮，`endAt <= time` 用最小步长防早退）、`reservationStatus`（非占用 → `.notBusy`、满 3 → `.queueFull`、投影受阻 → `.queueBlocked`、未知目录项 → `.unknownItem`，否则按投影状态虚拟开始校验候选并给出 `maxCount`）、`reserveActivity`（同序校验 + `1...maxCount`，成功入队并记 `.activityReserved`，不扣费不产生副作用）、`cancelReservation`（非占用 → `.notBusy`、越界 → `.reservationNotFound`，移除并记 `.activityReservationCancelled`）、`startNextQueuedActivity`（空闲且队列非空时取队首按 kind 调 `start*`，失败归零批次字段、清空整个队列并记 `.activityQueueFailed`，成功记 `.activityQueueStarted`）、`reservationFailureReason`（规则错误 → 失败原因文案） |
| `Domain/GameRules+Progress.swift` | `evaluateProgress`（进度归一化 / 阶段 / 称号 / 回忆录 / 成就 / 图鉴完成奖励 / 刷新周常；成就「打工达人」按累计 40 次判定）、`refreshDailyIfNeeded`（跨日重置；同日委托 ID 为空 / 重复 / 未知时仅补齐当日委托）、`refreshWeeklyIfNeeded`、`dayNumber` / `weekKey`、`recordProgressEvents`（含升星与委托 / 周常领取事件）、图鉴 / 成就 / 称号查询、回忆录文案、`validateGenerationName` / `canBreed` / `breedNextGeneration`（生蛋清空 `jobCounts`、`courseLessonProgress`、`adventureDropProgress`、`activityTotalCount` / `activityRemainingCount`、`activityQueue`） |
| `Domain/GameRules+Quests.swift` | 委托 / 周常进度累计与领取校验、红点综合判定 |

### Services 与 Store

| 文件 | 职责 |
|------|------|
| `Services/GameClock.swift` | `GameClock` 协议（`now: Date`）与 `SystemClock` |
| `Services/SaveRepository.swift` | `SaveLoadResult`、`SaveRepository` 协议（`load` / `save` / `clear`）、`JSONFileSaveRepository`（默认路径 `Application Support/VirtualPet/save.json`、`VersionProbe`、损坏备份、原子写、删除存档） |
| `Services/SettingsRepository.swift` | `GameSettings`（`soundEnabled` / `bgmEnabled` 默认 `true`）、`SettingsRepository` 协议、`UserDefaultsSettingsRepository`（键 `virtualpet.settings.soundEnabled` / `virtualpet.settings.bgmEnabled`） |
| `Services/AudioController.swift` | `AVAudioPlayer` 播放：短音效播放器按 `SoundEffect` 缓存复用、BGM `bgm_main` 循环（`numberOfLoops = -1`，音量 0.35）、`.ambient` 会话（尊重静音键、`.mixWithOthers`；仅 `setCategory` 成功后置位配置标记，失败时下次播放重试）、按设置开关启停、前后台暂停 / 恢复 |
| `Store/GameStore.swift` | `@Observable` 权威状态、读档与离线结算、可用性属性、全部意图、`mutate`（失败意图仍生成进度事件）、`tick`（无事件时落盘节流 10 秒；时钟回退分支刷新日常 / 周常并立即落盘）、今日潮汐 / 折后学费 / 复读课当日状态派生（`payableTuition` 经 `tuitionDue`，在学短课链返回 0）、事件 → toast / 音效、前后台处理、`resetSave`（清档失败提示并保留状态）、`playUISound`、`persist`（记录 `lastPersistAt`） |
| `Store/SettingsStore.swift` | `@Observable` 设置状态、`setSoundEnabled` / `setBGMEnabled` 即时落盘 |

### UI（Features 与 Support）

| 文件 | 职责 |
|------|------|
| `Features/Onboarding/OnboardingView.swift` | 领养四幕容器：`OnboardingAct`（相遇 / 取名 / 破壳 / 初见）、顶部步骤点 `OnboardingStepDots`（幕 3 演出中隐藏）、旁白卡片、取名输入（自动聚焦、trim 非空校验、按钮与 submit 同校验）、主按钮 `PrimaryActionButton`、`BreathingEggView` 蛋呼吸；仅幕 4 调 `store.completeOnboarding(name:)`；失败提示经 `.gameDialog(failureDialog)`；开局本体保持系统字体与既有视觉（不在游戏化改版范围） |
| `Features/Onboarding/OnboardingCopy.swift` | 开局领养文案模板与 `{名字}` 插值（`fill(_:name:)`） |
| `Features/Onboarding/AdoptionSceneView.swift` | 领养场景组合：`AdoptionSceneMetrics`（蛋锚点 0.5176 / 0.555 与蛋宽 0.55、小龟锚点 0.5 / 0.63 与舞台 0.60、窝前圈遮挡弧中心 0.5195 / 0.6289 半径 0.21 / 0.026、蛋底接触阴影、横屏裁切锚点可见 0.58）、`AdoptionSceneLayout` 场景图映射、`adopt_nest` 等比填充 + 蛋底阴影 `NestContactShadow` + 前景槽 + 窝前圈遮挡 `NestFrontCoverShape` 遮罩 + `SparkleParticles` 漂浮星光 + `NarrationCard` 旁白卡片 / `SpeechBubble` 台词气泡（幕 4 小龟关闭阴影 / 遮挡） |
| `Features/Onboarding/HatchPerformanceView.swift` | 可复用破壳演出：`HatchPhase`（wobble / cracked / hatched）、`HatchEggView`（蛋三态 + 摇晃 / 呼吸 / 裂纹白闪）、`HatchBurstView`（光环 + 粒子爆开）、约 4 秒单时间线（旁白 / `.crack` `.hatch` 音效 / 小龟弹出与 hello / `onFinished`）；减弱动态效果降级 |
| `Features/Pet/PetHomeView.swift` | 宠物页（场景即界面，无 NavigationStack）：顶部 HUD（名字 + 称号或阶段称谓 / 阶段等级胶囊 + 等级进度条 + 经验值 / 等级行下方一行小字显示 `store.todayTide.displayText` / 贝壳胶囊（数字滚动 + 图标弹跳）/ 设置圆钮 / 家园胶囊打开升级面板）、`StatsView` 圆形仪表、满宽正方形舞台（家园场景背景按 `homeLevel` 切图、缺失回退 Lv1；忙碌时背景切活动地点场景 `scene_<地点>`、缺失回退家园，约 0.3s 淡入且减弱动态效果直接切换；四边渐隐遮罩；`PetStageView` + 装饰品覆盖层（商品美术图 `Image(item.assetName)` 透明叠加，忙碌时隐藏）；无压暗 / 中央 HUD，忙碌信息由底部活动进度卡承担；睡眠 Zzz 徽标；空闲低值气泡（生病时隐藏，由生病浮层条优先）；顶部生病浮层条内嵌吃药 / 去医院 / 求助按钮；飘字 `FloatingRewardView`；阶段 / 等级提升反馈（成长值变化跨阶段时舞台短弹跳 `bounceTrigger`，跨等级时等级胶囊弹性脉冲缩放；减弱动态效果时跳过））、动作栏（活动中替换为 `ActivityProgressView` 卡片：多次批次显示「第 k / N 次」，剩余未执行次数 > 0 时提供「取消剩余 N 次」入口与二次确认；睡眠中仅「唤醒」，否则 5 个圆形动作按钮：打招呼 / 喂食 / 洗澡 / 玩耍 / 睡觉）、道具面板、舞台内轻交互调度（成功判定触觉 `sensoryFeedback`、轻交互期间隐藏生病浮层条、`complete(_:)` 按所选道具触发 `.eat(itemID:)` / `.play(itemID:)`、传 `hasAllFrames` 做演出前缀映射）、演出锁定；紧凑高度下内容列可滚动、最大宽度 600 居中 |
| `Features/Pet/PetStageScene.swift` | 渲染（SpriteKit）：`StageLoop`（`idle` / `sleep` / `busy(animationTheme:)`）、`StageAction`（`hello` / `eat(itemID:)` / `bath` / `play(itemID:)`，`animationPrefix(hasFrames:)` 映射专属前缀与缺失兜底）、`setStageScale(_:)`、`bounce()`（阶段提升短弹跳，独立 `"bounce"` key 不打断循环 / 单次动作）、帧动画播放（`actionToken` 守卫、4 帧 / 套；`playOnce(_:prefix:completion:)` 由调用方传入已解析前缀） |
| `Features/Pet/PetStageView.swift` | `SpriteView(scene:options: [.allowsTransparency])` 桥接；同步尺寸、`stageScale`、循环与单次动作；`bounceTrigger` 变化触发 `scene.bounce()`（减弱动态效果时跳过）；`actionPrefix`（`(StageAction) -> String`，默认全视为齐全，`PetHomeView` 传入 `hasAllFrames` 判定） |
| `Features/Pet/CareInteractionOverlay.swift` | 舞台内轻交互层（`CareInteractionRequest` + `stageScale`）：喂食（拖食物到嘴边目标圈，短标签「拖到嘴边」）、洗澡（滑动擦 6 颗泡泡，短标签「滑动擦泡泡」）、玩耍（上滑抛玩具，目标标记 + 虚线轨迹 + 手势提示 + 短标签「上滑抛出」）；道具名胶囊与取消按钮（`GameSecondaryButtonStyle`）；元素用商品美术图 `item_<id>`；进度与成功判定统一走 `CareInteractionRules`；仅回调 `onSuccessGesture` / `onSuccess` / `onCancel` |
| `Features/Pet/ItemPickerSheet.swift` | 道具选择面板（游戏风卡片，无 NavigationStack/List）：按 `ItemPickerKind`（food / cleaner / toy）列库存 > 0 道具（`GameItemArt` 商品美术缩略图 + 名称 / 效果 + 数量）；库存空显示「去商店」 |
| `Features/Pet/StatsView.swift` | 5 个圆形仪表 `StatGauge`（饱食 / 清洁 / 心情 / 精力按 `GameTheme.statTint` 着色；健康粉色、生病时红色 +「生病」徽标） |
| `Features/Pet/HomeUpgradeSheet.swift` | 家园升级面板（游戏风卡片）：当前等级与效果、下一级效果与费用、升级按钮（`.gameDialog(confirmDialog)` 二次确认）、最高等级提示、贝壳余额 |
| `Features/Growth/GrowthView.swift` | 成长页（游戏风卡片，无 NavigationStack/List）：属性卡（智力 / 体魄 / 魅力 / 学历 / 等级）、`GameSegmentedBar` 分段（打工 8 / 学习 9 / 赛事 3 / 冒险 4）、进行中活动置顶 + 倒计时卡片（有预约时下方列出队列行：序号 + 活动名 +（N > 1 时）×N + 「取消」按钮，点击打开取消预约二次确认）、各条目 `GameIconBadge` 图标卡（门槛 / 收益展示 + 状态按钮：未达门槛 / 精力不足 / 贝壳不足 / 已完成 / 已满级）；岗位卡片显示熟练度星级与下一星进度；课程卡片显示折后应缴学费、短课链节数进度（第 k/N 节、已缴学费）与「继续」按钮、可重复课「每日 1 次上限」与「今日已上」禁用态；冒险卡片显示掉落间隔与累计进度（n/N）；打工 / 学习 / 冒险卡片在可开始且次数上限 ≥ 2 时显示卡片内次数步进器「次数 − N +（最多 M 次）」（默认 1，上限为 1 不显示），按钮按所选次数显示「开始 / 报名 / 继续 / 出发 ×N」（N = 1 沿用原文案），开始成功清回 1；占用型活动（打工 / 学习 / 冒险）进行中时全部打工 / 学习 / 冒险卡片按钮改为「预约」（按 `reservationStatus` 禁用并显示原因标题：预约已满 / 预约受阻 / 生病中 / 未达门槛 / 精力不足 / 贝壳不足 / 已完成 / 已满级 / 今日已上 / 次数不足 / 活动不存在），步进器上限按预约投影 `maxCount` 计算，成功调用 `store.reserveJob/reserveCourse/reserveAdventure(id:count:)`；当前进行中的同一活动卡片标题旁显示「进行中」胶囊徽标（按钮同为「预约」）；睡觉中仍显示「睡觉中」、赛事卡片仍为「忙碌中」；进行中卡片与宠物页共用「取消剩余 N 次」入口与二次确认弹窗 |
| `Features/Shop/ShopView.swift` | 商店 / 背包分段（`GameSegmentedBar`，游戏风方块卡片流）：零食 / 食物 / 大餐 / 清洁用品 / 玩具三类 / 装饰品三类 / 药品 / 医院服务分区（按规格 8.2 列序）；每区 `LazyVGrid`（iPhone 两列、iPad 自适应多列），卡片上方为正方形商品美术大图 + 下方名称 / 效果 + 底部通栏价格 / 使用按钮，库存 `×N` 与「已拥有」为美术区右上角角标；卡片信息区打开商品详情弹层（`ShopDetailSelection` → `.sheet` + `ShopDetailSheet`），价格按钮与详情购买按钮共用 `ShopPurchaseConfirm` 二次确认（`.gameDialog(purchaseDialog)`，确认前不扣款）；装饰品已拥有显示「已拥有」且无价格按钮；背包列消耗品同为方块卡片流（药品可用，卡片可看详情不提供购买） |
| `Features/Shop/ShopDetailSheet.swift` | 商品详情与二次确认：`ShopDetailTarget`（消耗品 / 装饰品 / 医院，统一暴露名称、分类、效果、详细文案、价格、`assetName`、`tint`）、`ShopDetailSelection`（详情弹层入口，含 `allowsPurchase`）、`ShopPurchaseConfirm`（`canPurchase(_:store:)` 统一判断可否购买、`config(for:store:)` 生成「确认购买「商品名」？」/「确认前往宠物医院？」弹窗文案与 `performPurchase`）、`ShopDetailSheet`（美术大图 150pt + 名称 / 分类 / 效果 / 详细文案 / 价格 + 购买按钮或「已拥有」/ 库存胶囊，`presentationDetents([.medium, .large])`，`.gameDialog(confirmDialog)`） |
| `Features/Tasks/TasksView.swift` | 任务页（游戏风卡片）：日常任务（图标徽章、进度条、领取按钮 / 已领取）+ 新手任务链（步骤状态图标、进度、奖励、当前步「进行中」标记）；「今日委托」两张卡片（按 `DailyCommissionCatalog` 解析，无法解析的 ID 跳过）与「本周目标」三张卡片（复用统一任务卡，含进度、「领取」/「已领取」） |
| `Features/Archive/ArchiveView.swift` | 档案页（游戏风卡片，无 NavigationStack）：生蛋入口（`canBreed` 时显示，`.gameDialog(breedDialog)` 二次确认列明保留 / 重置项）→ `fullScreenCover` 放入 `GenerationNamingView`；分段：图鉴（4 分区 `LazyVGrid` 图标瓦片 + 进度 + 完成奖励）、称号（佩戴 / 卸下）、成就、回忆录（倒序时间线）、世代（当前 + 历代） |
| `Features/Archive/GenerationNamingView.swift` | 新一代取名页（游戏风）：必填、`validateGenerationName` 校验（非空且 ≠ 上一代）、取消放弃、确认后整屏 `HatchPerformanceView` 破壳演出，结束后 `breedNextGeneration(name:)`；失败回到取名页 |
| `Features/Settings/SettingsView.swift` | 设置页（游戏风卡片，无 NavigationStack/Form）：音效 / BGM 开关（即时生效）、重置存档（`.gameDialog(resetDialog)` 二次确认）、关于（应用名称 + 版本号） |
| `Support/GameTheme.swift` | 游戏化视觉主题：暖色浅色配色常量（背景渐变、卡片、描边、文字、主色 / 蓝 / 橙 / 金 / 紫与语义色）、`statTint(_:)` 数值着色、`Font.game(_:weight:relativeTo:)`（Resource Han Rounded CN 内置字体）与语义化字号（`gamePageTitle` / `gameCardTitle` / `gameBody` / `gameBold` / `gameCaption` / `gameCaptionBold` / `gameNumber`） |
| `Support/GameBackground.swift` | 全局暖色渐变背景 `GameBackground` |
| `Support/GameComponents.swift` | 共享组件：`GameCard`（立体阴影加在背景形状 `fill` 上）、`GamePageHeader`、`GameSectionTitle`、`GameProgressBar`、`GameSegment` / `GameSegmentedBar`、`GameIconBadge`、`GamePressStyle`、`GameItemArt`（商品美术缩略图：透明底 PNG + 浅色圆角底） |
| `Support/GameButtonStyles.swift` | `GamePrimaryButtonStyle`、`GameSecondaryButtonStyle`（44pt 最小高度、禁用态、按压立体下沉；阴影加在背景胶囊 `fill` 上） |
| `Support/GameDialog.swift` | 游戏风弹窗：`GameDialogConfig` 与 `.gameDialog(_:)` 视图修饰符（overlay 弹窗，替代系统 alert；卡片阴影加在背景形状 `fill` 上） |
| `Support/GameTabBar.swift` | 自绘底部导航胶囊栏 `GameTabBar`（配合 `RootView` 隐藏系统 tab bar；胶囊阴影 / 描边加在背景形状上）；`badgeTabs: Set<AppTab>` 指定在对应 Tab 图标右上角叠加红点（`GameTheme.danger` + 卡片色描边）并补充无障碍标签「有可领取奖励」 |
| `Support/ItemPresentation.swift` | `ConsumableItem` / `DecorationItem` 的配色映射（`tint`），商店卡片 / 商品详情 / 背包 / 道具选择面板共用 |
| `Support/ActivityPresentation.swift` | `ActiveOccupation`（符号、名称、动画主题 = 活动 id、地点场景名、结束时刻、时长、`index` 当前单元序号 / `totalCount` 批次总次数 / `remainingCount` 排队剩余次数）与 `GameState.activeOccupation`：把 `working` / `studying` / `adventuring` 映射为展示信息（`totalCount = max(1, activityTotalCount)`，`remainingCount` 钳制到 `0...totalCount−1`，`index = totalCount − remainingCount`）；`ActivityStageScenes` 为 21 个活动主题 → 15 张地点场景 imageset 的纯函数映射表 |
| `Support/CountdownViews.swift` | `CountdownFormat`（mm:ss / h:mm:ss）、`ActivityProgressView`（`TimelineView` 每秒刷新 + 游戏字体 + `GameProgressBar`；`totalCount > 1` 显示「第 k / N 次」；`remainingCount > 0` 且传入 `onCancelRemaining` 时显示「取消剩余 N 次」按钮） |
| `Support/PreviewSupport.swift` | `#if DEBUG` 下的 `PreviewSaveRepository`、`PreviewSettingsRepository`、`GameStore.preview(state:)`、`SettingsStore.preview()` |

### 资源与工具

| 路径 | 内容 |
|------|------|
| `VirtualPet/VirtualPet/Assets.xcassets/` | 200 个 imageset：24 个基础动作序列帧（`turtle_{idle,hello,eat,bath,play,sleep}_{01..04}`）+ 84 个忙碌活动循环序列帧（`turtle_<主题>_{01..04}`，21 主题）+ 44 个道具专属演出序列帧（`turtle_<主题>_{01..04}`，11 主题：`eat_<食物id>` 6 套 + `play_<玩具id>` 5 套）+ 5 个家园场景（`home_lv1_cardboard`、`home_lv2_leaves`、`home_lv3_shells`、`home_lv4_coral`、`home_lv5_palace`）+ 15 个活动地点场景（`scene_<地点>`）+ 1 个领养场景（`adopt_nest`）+ 3 个宠物蛋三态（`turtle_egg_01` … `turtle_egg_03`）+ 23 个商品美术（`item_<商品id>`，16 消耗品 + 6 装饰品 + `item_hospital`）+ 1 个启动屏居中图（`launch_mascot`）、`AccentColor`、`AppIcon`、`launch_background`（启动屏背景色） |
| `VirtualPet/VirtualPet/Audio/` | 14 个 `sfx_*.m4a` + `bgm_main.m4a`（随目录同步打包进 App） |
| `VirtualPet/VirtualPet/Fonts/` | 内置界面字体 Resource Han Rounded CN v0.990 子集（`ResourceHanRoundedCN-{Regular,Bold,Heavy}.ttf` + `OFL.txt`，随目录同步打包进 App；清单见 `docs/art-assets.md`） |
| `VirtualPet/Info.plist` | 工程根（SRCROOT）部分 Info.plist：`UIAppFonts` 注册三项字体 + `UILaunchScreen` 启动屏字典（`UIColorName` / `UIImageName` / `UIImageRespectsSafeAreaInsets`，无 storyboard）；经 `INFOPLIST_FILE` 与 Xcode 自动生成的 Info.plist 合并（不可放入同步目录，否则与生成产物冲突） |
| `tools/generate_audio.py` | 音频合成脚本（Python 标准库 + `afconvert`），完整重建全部 `.m4a` |
| `tools/slice_item_sheet.py` | 商品美术 2×2 套图切片脚本（切 4 格 512→1024 LANCZOS，按 `item_<id>_v1.png` 命名） |

### 测试与验证

| 文件 | 内容 | 用例数 |
|------|------|--------|
| `VirtualPet/VirtualPetTests/GameStateTests.swift` | 初始默认值（含新字段为空）、缺字段补齐与越界钳制（含进度字典丢弃非正值）、Codable 往返、旧档 `daily` 仅旧字段与 `jobCounts` 过滤非正值、旧档学历保留（不回退）且补属性后可继续 | 5 |
| `VirtualPet/VirtualPetTests/ActivityBatchTests.swift` | 次数上限模拟（打工 / 冒险精力与健康、课程课链与每日限次）、开始次数校验与批次字段、批次连续执行逐单元结算与续接、生病 / 精力不足停止、离线逐单元结算、无结束时刻清理、取消剩余（仅排队次数、当前单元保留、跨活动标题与未知 ID 回退、无音效事件）、生蛋清空批次字段、解码归一化与往返 | 22 |
| `VirtualPet/VirtualPetTests/ActivityQueueTests.swift` | 预约状态与禁用原因（非占用 / 满队 / 投影受阻 / 生病 / 门槛 / 精力 / 贝壳 / 已完成 / 满级 / 今日已上 / 次数不足 / 未知项）、投影当前活动与队列条目（`maxCount`、潮汐学费、跨日复读课）、入队无副作用与重复 / 当前活动可预约、校验错误状态不变、投影模拟收益 / 成长 / 掉落 / 计数 / 时间、队列后续受阻判定、逐项取消、批次完成后自动开始与连续续接、自动开始失败清空队列（贝壳不足 / 生病 / 次数不足）、按实际开始日扣学费、取消剩余不影响队列、离线自动执行与失败清空、解码归一化、生蛋 / 初始状态清空队列、四事件 toast 文案与静音、Store 预约 / 取消 / tick 自动开始与失败原因 toast | 26 |
| `VirtualPet/VirtualPetTests/ItemCatalogTests.swift` | 食品 / 清洁 / 玩具 / 装饰品 / 药品目录与规格一致、稳定分类枚举与展示文案、详细文案与 `assetName`、查询、ID 唯一、`effectText`、23 个商品美术 imageset 已入库 | 10 |
| `VirtualPet/VirtualPetTests/GameRulesTimeTests.swift` | 清醒衰减、心情附加衰减与阈值跨越、离线保底不抬高、睡眠自动醒与成长值、7 天上限与回退、时钟回退（不衰减且刷新日常 / 委托）、重复离线结算、非 idle 不推进、零 / 负区间、离线空闲满 1 小时自动入睡（边界 / 睡满保持 / 回前台自动醒 / 活动结束再计时 / 手动睡眠续算 / 前台不触发）、旧长时长活动首次结算钳制为当前时刻 + 30 分钟（含时钟回退分支前、合法 30 分钟活动不钳制） | 22 |
| `VirtualPet/VirtualPetTests/GameRulesActionsTests.swift` | 取名校验与建档、打招呼、喂食、洗澡 / 玩耍、睡眠 / 唤醒、购买消耗品 / 装饰品 | 6 |
| `VirtualPet/VirtualPetTests/GameRulesActionsM2Tests.swift` | 吃药 / 医院 / 求助兜底、生病自然恢复、动作追加计数 / 图鉴 / 新手链 / 回忆录、新手链提前完成级联补记 | 10 |
| `VirtualPet/VirtualPetTests/GameRulesHealthTimeTests.swift` | 健康衰减 / 生病阈值、分段离线（活动结束点、睡眠回满点、健康跨阈值）、家园加成 | 14 |
| `VirtualPet/VirtualPetTests/GameRulesActivitiesTests.swift` | 打工 / 学习门槛与完成结算、活动期间锁定、联赛晋级、冒险固定种子掉落与每 N 次必掉（计数清零）、家园升级（逐级费用与余额）、日常任务与领取、可领取判定与跨天刷新、短课链逐节结算与续报 | 16 |
| `VirtualPet/VirtualPetTests/GameRulesProgressTests.swift` | 阶段 / 等级推导、成就（含打工达人 40 次门槛）、称号、图鉴点亮与完成奖励、回忆录、生蛋传承（继承 / 保留 / 重置 / 校验 / 世代记录 / 需活动空闲，清空 `jobCounts` / `courseLessonProgress` / `adventureDropProgress`）、新手链补记归一化与旧档修复 | 12 |
| `VirtualPet/VirtualPetTests/TodayTideTests.swift` | 潮汐顺序与文案、按本地日期轮换、本地午夜翻面、`dayNumber` / `weekKey`、照料潮 / 冒险潮结算、冒险潮按完成时刻跨日判定、潮汐不作用项 | 8 |
| `VirtualPet/VirtualPetTests/CoursePacingTests.swift` | 学费优惠潮、复读课每日 1 次、复读潮翻倍（含音乐课）、按完成日期判定、属性满级优先、`.alreadyStudiedToday` 优先于贝壳不足、Store 派生今日潮汐 / 折后学费 / 今日已上、短课链学费仅首次缴纳一次与逐节推进、学费优惠潮仅作用首节、续报时 Store 应缴学费为 0 | 11 |
| `VirtualPet/VirtualPetTests/JobProficiencyTests.swift` | 星级与文案（含负次数）、按完成前次数计星、取整、与潮汐 / 家园叠乘顺序、升星事件（5 星封顶不重复升星） | 6 |
| `VirtualPet/VirtualPetTests/QuestTests.swift` | 委托 / 周常目录与选取、刷新与旧档补齐（含非法 / 重复委托 ID 重置）、进度累计与封顶、失败照料不推进委托进度、领取校验与跨日刷新、周常领取事件、刷新钩子、不受潮汐 / 家园影响、红点综合 | 12 |
| `VirtualPet/VirtualPetTests/ActivityCatalogTests.swift` | 岗位 / 课程 / 联赛 / 冒险 / 家园 / 任务 / 成就 / 称号目录与规格一致、查询 | 6 |
| `VirtualPet/VirtualPetTests/GameStoreEventsTests.swift` | 事件 → toast / 音效映射、生病与治愈、日常领取、失败意图仍产生进度事件、清档失败保留状态并提示、任务可领取状态推导（完成 / 领取 / 重置）、委托 / 周常领取事件与红点、冒险归来 toast 仅在实际掉落时附带掉落物 | 11 |
| `VirtualPet/VirtualPetTests/SaveRepositoryTests.swift` | 缺失文件、保存的 JSON 含 schemaVersion、目录创建与往返、损坏备份、非法 schemaVersion、高版本优先于非法正文、只读不覆盖、缺字段补默认、`clear()` | 8 |
| `VirtualPet/VirtualPetTests/GameStoreTests.swift` | 空仓库与领养、读档离线结算并落盘、tick 在线推进与落盘、时钟回退、tick 时钟回退刷新日常 / 委托、前后台规则差异、后台忽略 tick、意图流、损坏 / 高版本处理、失败意图补齐时间、领养后 tick、mutate 时钟回退、存档失败提示一次直到写入恢复、tick 无事件落盘节流、进度事件即时落盘、批次次数上限 / 选择次数开始 / 取消剩余 toast 与落盘 / tick 批次续接 / 完成后续取消 / 已自然完成取消失败 | 21 |
| `VirtualPet/VirtualPetTests/CareInteractionRulesTests.swift` | 喂食嘴边命中与按舞台边长缩放、玩耍上滑比例阈值、洗澡累计距离与完成阈值、泡泡进度 6 等分 | 5 |
| `VirtualPet/VirtualPetTests/StageActionTests.swift` | 进食 / 玩耍道具专属前缀映射（皮球沿用 `turtle_play`）、缺帧回退通用前缀、`hello` / `bath` 固定前缀不查资源、全目录食物玩具映射、每帧时长、11 套 44 帧与兜底帧已入库 | 7 |
| `VirtualPet/VirtualPetTests/SettingsStoreTests.swift` | 设置默认开启、开关即时落盘与同值不重复写、仓库恢复、重置存档保留设置、`UserDefaultsSettingsRepository` 往返 | 5 |
| `VirtualPet/VirtualPetTests/ActivityPresentationTests.swift` | 21 个活动 → 动画主题（= 活动 id）与地点场景映射（8 岗位 / 9 课程 / 4 冒险）、21 主题归并 15 场景、空闲 / 睡眠 / 未知 id 无展示、映射的 84 张动画帧与 15 张场景 imageset 确实已入库、批次 `index` / `totalCount` / `remainingCount` 派生与越界钳制 | 8 |
| `VirtualPet/VirtualPetTests/ShopDetailTests.swift` | 商品详情目标文案与资源映射、二次确认弹窗文案、确认前不扣款与确认后扣款 / 入拥有 | 3 |
| `VirtualPet/VirtualPetTests/TestSupport.swift` | 测试替身：`TestClock`、`InMemorySaveRepository`（可设 `failsSave` / `failsClear` 模拟写入 / 清档失败）、`SaveStubError`、`TestCalendar`、`StubRandomSource`、`TideDates`（潮汐 / 委托 / 周几测试日期） | — |
| `VirtualPet/VirtualPetUITests/VirtualPetUITests.swift` | 空占位类（模板用例已移除）；不运行，仅在用户明确要求时补充 | — |

单元测试合计 **254** 个（2026-12-30 实测：0 失败，0 跳过）。

验证命令（仓库根目录执行）：

```bash
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests
```

预期：`** BUILD SUCCEEDED **`（0 警告）且 `** TEST SUCCEEDED **`（254 个单元测试，0 失败）。UI 测试仅在用户明确要求时运行；模拟器人工验收由用户完成。

---

## 4. 渲染（SpriteKit 舞台）

- `PetStageView` 经 `SpriteView(scene:options: [.allowsTransparency])` 把 `PetStageScene` 嵌入 SwiftUI；场景 `scaleMode = .resizeFill`、`backgroundColor = .clear`；`petNode` 尺寸为舞台短边 55% × `stageScale`（由 `state.stage.scale` 传入：幼龟 0.8× / 少年龟 0.9× / 成年及以上 1.0×），位置 `(width / 2, height * 0.32)`（2026-12-17 按用户反馈先后由 0.45 → 0.38 → 0.32 下移，使小龟位于家园窝体前方偏下、不再遮挡窝体）；`resize(to:)` 与 `setStageScale(_:)` 跟随 SwiftUI 尺寸 / 阶段变化。
- 循环（`StageLoop`）：
  - `idle` → 前缀 `turtle_idle`，每帧 0.4s；`sleep` → 前缀 `turtle_sleep`，每帧 0.6s；`busy(animationTheme:)` → 前缀 `turtle_<主题>`（主题 = 活动 id），每帧 0.4s。
  - 以 key `"loop"` 运行 `.repeatForever` 序列动画，`restore: false`（保持最后一帧贴图，避免循环首尾闪回）。
  - `setLoop`：目标相同且 `"loop"` 动作在播则跳过；更新目标 `loop` 后，若当前有单次动作（存在 `"action"` key）在播则只记录新循环，待动作结束后回到 `self.loop`。
- 单次动作（`StageAction`）：`hello` / `bath` 固定前缀 `turtle_hello` / `turtle_bath`（不参与兜底）；`eat(itemID:)` → `turtle_eat_<itemID>`、`play(itemID:)` → `turtle_play`（`ball`）或 `turtle_play_<itemID>`，专属 4 帧 imageset 不齐全（`hasFrames` 注入，由 `PetHomeView.hasAllFrames` 提供）时回退 `turtle_eat` / `turtle_play`；每帧时长 `hello` 0.35s，其余 0.30s。SpriteKit 场景不感知资源存在性，`playOnce(_:prefix:completion:)` 接收调用方解析好的前缀。
  - `playOnce` 生成新的 `actionToken`（`UUID`），移除 `"loop"` 与 `"action"` 旧动作，以 key `"action"` 播放一次序列动画（`restore: true`）；完成闭包先校验 token 与当前一致才恢复循环并回调（防止旧动作回调覆盖新动作）。
- 帧纹理命名：`String(format: "%@_%02d", prefix, index)`，`index` 为 1...4（6 套基础前缀 + 21 套活动主题 + 11 套道具专属前缀各 4 帧，共 152 个 imageset；`frameCounts` 未登记的新前缀默认 4 帧）。
- 场景不持有 `GameState`、不计算数值、不推进时间，仅响应 SwiftUI 传入的 `loop` / `action` / `stageScale`。
- 舞台背景由 `PetHomeView` 用 SwiftUI `Image(decorative: stageImageName(state))` 提供（背景图不进 VoiceOver 朗读，忙碌信息由活动进度卡读出）：忙碌（`state.activeOccupation != nil`）且对应活动地点场景 imageset（`scene_<地点>`）存在时用活动地点场景，否则回退家园场景；家园场景按 `homeLevel` 取 `HomeCatalog.home(level:).imageName`（`home_lv1_cardboard` … `home_lv5_palace`），`homeLevel > 1` 且对应 imageset 缺失时回退 `home_lv1_cardboard`；`Image.resizable().scaledToFill()` 填充裁切。背景以 `.id(stageImageName(state))` + `.transition(.opacity)` + `.animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: stageImageName(state))` 实现约 0.3s 淡入切换（减弱动态效果时直接切换）。忙碌循环：`state.activeOccupation` 非空且 `turtle_<主题>_01..04` 四个 imageset 全部存在（`UIImage(named:)`，存在性判定进程内缓存，避免每秒重绘重复查表）时传 `.busy(animationTheme:)`，任一缺失回退 `.idle`；空闲 `.idle`、睡眠 `.sleep`。舞台为满宽正方形（`.aspectRatio(1, contentMode: .fit)`），经纵向 + 横向两层渐隐渐变 `.mask` 让场景图四边融入页面背景（不再圆角硬切）。装饰品覆盖层用 `ItemCatalog.ownedDecorations(in:)` + SF Symbols（挂饰 / 氛围在上方、摆件在下方），忙碌时隐藏，不参与点击（`.allowsHitTesting(false)`）。
- 舞台叠加态：忙碌时不显示压暗与中央 HUD（活动名 / 倒计时 / 进度由底部动作栏 `ActivityProgressView` 承担）；睡眠显示 Zzz 徽标；空闲低值时右上角显示短气泡（肚子饿了 / 想洗澡 / 想玩 / 困了）；生病且非轻交互时舞台顶部浮层条显示生病胶囊与吃药 / 去医院 / 求助按钮（轻交互期间隐藏）；动作成功后在舞台中央飘出 `FloatingRewardView`（数值变化摘要，1.05 秒上浮淡出，减弱动态效果时只淡出）；轻交互（`interaction != nil`）时舞台之上叠加 `CareInteractionOverlay`（挂在两层渐隐遮罩与生病浮层条之后，元素不被渐隐冲淡）。
- 外观与字体：App 锁定暖色浅色外观（工程设置 `INFOPLIST_KEY_UIUserInterfaceStyle = Light`，不跟随系统暗色）；全部游戏化页面文字经 `Font.game(_:weight:)` 使用内置 Resource Han Rounded CN（`UIAppFonts` 注册见 `VirtualPet/Info.plist`），开局领养四幕本体保持系统字体。
- 立体阴影约定：SwiftUI `.shadow` 是内容级投影，挂在容器上会给文字 / 图标各自投影出重影；因此 `GameCard` / `GameTabBar` / `.gameDialog` / 按钮样式 / `StatsView` 仪表 / `PetHomeView` 各胶囊与圆钮等所有硬阴影统一加在背景形状的 `fill` 上（`Shape().fill(...).shadow(radius: 0, x: 0, y: 2~4)` 放在 `.background(...)` 内），前景文字与图标不再被投影。
- **当前资源状态**：24 个基础序列帧 + 84 个忙碌循环序列帧 + 44 个道具专属演出序列帧 + 5 个家园场景 + 15 个活动地点场景 + 1 个领养场景 + 3 个宠物蛋三态 + 23 个商品美术（`item_<商品id>`，16 消耗品 + 6 装饰品 + `item_hospital`，已随人工验收（用户 2026-12-18 反馈基本完毕））+ 1 个启动屏居中图 imageset（共 200 个，已导入 `Assets.xcassets`）；归档与采用版本见 `docs/art-assets.md`（忙碌动画与活动地点场景为 2026-12-17 新增；11 套道具专属演出序列为 2026-12-21 新增，采用前经用户看图确认，待人工验收；Lv2–Lv5 场景图、领养场景与蛋三态已随人工验收，用户 2026-12-18 反馈基本完毕）。
- 开局领养：`adopt_nest` 场景按 1024×1536 构图以等比铺满（等效 `scaledToFill`）计算尺寸，并按 `AdoptionSceneMetrics` 对位前景（蛋宽 = 场景宽 × 0.55，蛋锚点 (0.5176, 0.555) 对准窝口；小龟舞台边长 = 场景宽 × 0.60，锚点 (0.5, 0.63)；横屏裁切锚点可见 0.58，含 `anchorVisibleY` 纵向偏移）；蛋融入场景的融合层：蛋底接触阴影（暖深棕椭圆 + 高斯模糊，位于蛋下），窝前圈遮挡（重绘 `adopt_nest` 并以 `NestFrontCoverShape` 宽弧以下区域做 mask 盖在蛋上，遮住蛋底一截、像坐进窝里）——幕 1 / 2 / 3 启用，幕 4 小龟关闭；蛋三态 `turtle_egg_01..03`（v2 素材）由 SwiftUI `Image` 切换 + `TimelineView` 驱动摇晃 / 呼吸 / 白闪；小龟复用 `PetStageView`（先传 `action: nil`，出场 0.45s 后切 `.hello` 触发单次打招呼，再 `idle` 循环）；粒子与光效由 `Canvas` 程序绘制。

---

## 5. 音频

- 资源：`VirtualPet/VirtualPet/Audio/` 下 14 个短音效（`sfx_tap` / `sfx_purchase` / `sfx_feed` / `sfx_bath` / `sfx_play` / `sfx_hello` / `sfx_sleep` / `sfx_wake` / `sfx_levelup` / `sfx_claim` / `sfx_sick` / `sfx_heal` / `sfx_crack` / `sfx_hatch`）+ 1 首循环 `bgm_main`；全部由 `tools/generate_audio.py` 合成（原创，无第三方素材），清单与使用位置见 `docs/art-assets.md`。
- 播放：`Services/AudioController.swift`。首次播放时配置 `AVAudioSession` `.ambient` + `.mixWithOthers`（`setCategory` 成功后才标记已配置并异步 `activate`；失败则下次播放重试）；短音效按 `SoundEffect` 缓存 `AVAudioPlayer` 并 `currentTime = 0` 重播；BGM `numberOfLoops = -1`、音量 0.35；后台 `pause`、前台 `play` 续播；`applySettings` 按开关停用音效 / 停止或启动 BGM。
- 映射：
  - 意图显式音效：`greet` → `.hello`、`feed` → `.feed`、`bath` → `.bath`、`play` → `.play`、`sleep` → `.sleep`、`wake` → `.wake`、`buyConsumable` / `buyDecoration` → `.purchase`、`equipTitle` → `.tap`。
  - 事件音效（`GameEvent.soundEffect`）：阶段 / 等级提升 → `.levelUp`；生病 → `.sick`；治愈（吃药 / 医院 / 求助 / 自然自愈）→ `.heal`；活动完成、成就 / 称号解锁、图鉴完成、日常 / 新手链领取、每日委托 / 周常目标领取、家园升级、联赛晋级、世代诞生 → `.claim`；岗位升星 `.jobStarUp` → 无音效。
  - 界面反馈：Tab 切换、设置入口、设置页音效开启预览 → `.tap`。
- 开关：`SettingsStore` 持久化（默认开启，重置存档不清除）；`RootView.onChange(of: settingsStore.settings)` 与 `SettingsView` 开关回调同时调用 `audio.applySettings`。

---

## 6. 与计划的偏差与已知限制

| 项 | 计划 / 预期 | 实际实现与原因 |
|----|-------------|----------------|
| 时间规则边界 | 按阈值步进 | `advanceAwakeStep` / `advanceSleepStep` 增加边界吸附（`boundaryEpsilon = 1e-9`）并移除极小步长提前返回：避免浮点累积误差（如停在 `20.000000000000014`）算出近 0 步长导致后续整段时间被跳过；`GameRulesTimeTests` 覆盖阈值跨越与重复离线结算 |
| 损坏备份 | 移动原文件 | 移动失败时返回 `.corrupted(backupURL: nil)` 且原文件保留不删除（不静默丢档） |
| 前后台 | `.background → store.saveNow()` | 以 `isForeground` 守卫 + `handleBackground()` / `handleForeground()` 替代 `saveNow()`，避免前台 1 秒 tick 与 `scenePhase == .active` 时序竞态绕过离线保底（详见 2.4）；`.inactive` 不处理 |
| 舞台动画 | `playOnce` 直接串接回调；循环 `restore: true` | 单次动作以 `"action"` key 管理并加 `actionToken` 守卫；循环动画改为 `restore: false` 避免循环首尾闪回；动作播放期间切换循环延迟到动作结束生效；阶段缩放经 `setStageScale` 同步 |
| 舞台小龟位置 | 垂直位置 `height * 0.45` | 2026-12-17 用户反馈小龟与家园窝体重合违和，`PetStageScene.layoutPet()` 垂直位置改为 `height * 0.32`（先后 0.45 → 0.38 → 0.32，更靠下、位于窝体前方）；对家园、活动地点场景与开局领养（复用 `PetStageView`）一并生效，观感已随用户模拟器验收（2026-12-18 反馈基本完毕） |
| M2 规则扩展 | 动作函数仅处理基础照料 | 为支持日常任务 / 图鉴 / 新手链 / 回忆录，动作与活动函数新增 `at now: Date`、`calendar`、`log` 参数；`GameRules` 各扩展统一标 `nonisolated` |
| 生蛋取名页 | 破壳演出复用 | 2026-12-17 起 `EggHatchAnimation` 删除，改为与开局幕 3 共用 `HatchPerformanceView`（整屏 `adopt_nest` 场景 + 蛋三态 + 旁白 + 音效）；`GenerationNamingView` 通过 `fullScreenCover` 展示，上一代名字在打开前捕获 |
| 图鉴完成称号事件 | 称号解锁统一入队 `.titleUnlocked` | 4 个图鉴完成称号随图鉴完成入队 `.codexCompleted`，不重复入队 `.titleUnlocked`（`recordProgressEvents` 跳过 `codexTitleIDs`）；回忆录与 `unlockedTitles` 照常记录 |
| 音频数量 | 规格（2026-12-17 校准后）约 14 个短音效 + 1–2 首 BGM | 实现 14 个短音效（含 `.crack` / `.hatch`）+ 1 首 BGM（`bgm_main`，无第二首）；`SoundEffect.resourceName` 与 `Audio/` 文件名一一对应 |
| 开局领养开场 | 按 2026-12-17 设计改为四幕式开场（原为单页取名 + 1.2 秒孵化） | 已实现四幕式开场（`OnboardingCopy` / `AdoptionSceneView` / `HatchPerformanceView` / `OnboardingView`；`GenerationNamingView` 复用破壳演出）；蛋三态换 v2 素材 + 窝前圈遮挡 / 蛋底接触阴影（蛋宽 0.55 坐进窝里，幕 4 小龟关闭）；素材、文案、节奏与设备适配已随用户模拟器人工验收（2026-12-18 反馈基本完毕） |
| 界面布局 | 每视图含 Preview；44pt 热区；横竖屏 / iPad 验收 | 2026-12-17 游戏化视觉改版经用户确认后重做：暖色浅色锁定主题 + 内置中文圆体、宠物页场景即界面（顶部 HUD、圆形仪表、满宽正方形渐隐舞台、生病浮层条、5 圆动作按钮、飘字）、其余 Tab 与二级面板卡片化、自绘 `GameTabBar`、系统 alert 全部换 `.gameDialog`（`OnboardingView` 仅错误弹窗替换，开局本体保持原视觉与系统字体）。`CareInteractionOverlay` 已补 `#Preview`；宠物页支持紧凑高度滚动与最大宽度 600 居中，其余页面最大宽度 700 居中；全部页面的横竖屏、iPad 实际布局、热区与动效由用户人工验收（2026-12-18 反馈基本完毕；AI 不宣称已验证） |
| 首页顶部 HUD 截断 | 左列（名字+称号 / 等级+成长条+经验）与右列（货币+设置 / 家园）横向并排 | 2026-12-17 用户反馈首页等级与称号文字被压缩成省略号：`PetHomeView.topHUD` 改为两行通栏（第 1 行：名字 + 称号胶囊、货币 + 设置；第 2 行：等级胶囊 + 成长条 + 经验文本、家园按钮）；胶囊 / 经验 / 货币 / 家园文字加 `fixedSize` 不再省略，成长条宽度改为 `minWidth 36 / maxWidth 92` 可伸缩吸收挤压；iPhone 18 Pro（402pt）与 iPhone 17e（390pt）模拟器实测普通与极端数据（长名字 / 4 字称号 / Lv.52 / 7 位货币）均完整显示 |
| 界面字体 | 原计划全部系统字体（SF + 苹方） | 2026-12-17 经用户确认引入开源 Resource Han Rounded CN v0.990（SIL OFL 1.1，子集 7552 字、3 字重，内置 `Fonts/`），登记 `docs/art-assets.md`；属随 App 附带字体资源，非第三方代码依赖；子集外生僻字需重新子集化 |
| 数值试玩校准 | 规格 M4 要求试玩校准 | 未由 AI 执行：数值按规格与 `docs/data-model.md` 实现并经单测覆盖，实际手感与数值校准列入用户模拟器验收 |
| 素材（场景图） | Lv2–Lv5 场景图入库 | 已完成（2026-12-16）：ImageGen 以 Lv1 为风格参考生成、去水印检查（无水印）、归档 `art/scenes/home_lv{2..5}_v1.png`、导入 `Assets.xcassets`、登记 `docs/art-assets.md`；画面观感已随用户人工验收（2026-12-18 反馈基本完毕） |
| 验收 | 模拟器 / 真机人工验收 | 用户 2026-12-18 反馈验收基本完毕（AI 不宣称已验证；不得以编译 / 单测通过等同于 UI / 音频 / 真机验收）；遗留事项已逐项处理，详见 `docs/acceptance-checklist.md` I 节。TestFlight 本机发布配置已补齐（2026-12-17）：隐私清单 `PrivacyInfo.xcprivacy`（UserDefaults CA92.1，不追踪、不收集数据）、`ITSAppUsesNonExemptEncryption = NO`、最低版本 iOS 27.0；`PreviewSupport` 去 `#if DEBUG` 以通过 Release 编译；已实测 Release archive + `app-store-connect` 导出 IPA（Apple Distribution 签名 + Store 描述文件）通过；App Store Connect 记录已建（App ID 6848489327，2026-12-17）；构建 1.0 (1) 已上传并提交 TestFlight Beta 版审核（2026-12-17）；2026-12-18 验收后遗留事项修复并重建上传 1.0 (2)；2026-12-21 代码评审修复与 12-21 全部改动后重建上传 1.0 (3)；2026-12-28 短时长活动单元改动后重建上传 1.0 (4)；2026-12-29 活动次数选择与取消剩余改动后重建上传 1.0 (5)；2026-12-30 活动预约执行队列改动后重建上传 1.0 (6)；TestFlight 测试信息已填（隐私政策 `docs/privacy-policy.md`、反馈邮箱 379128008@qq.com、联系人沿用账号信息）；已建内部群组 `开发自测`（已邀请 postmaster@onsoft.cn）与外部群组 `玩家测试`（公开链接 https://testflight.apple.com/join/tUMvXqAy，审核通过后可加入）；仅 TestFlight 分发、不上架 App Store（用户 2026-12-18 确认），App 隐私 / 类别 / 年龄分级不处理 |
| 发布配置 | TestFlight / App Store 分发 | `TARGETED_DEVICE_FAMILY = 1,2`（iPhone + iPad，iPad 端要求 iPadOS 27.0+，共用同一部署目标）；`CFBundleShortVersionString = 1.0` / `CFBundleVersion = 6`；`ITSAppUsesNonExemptEncryption = NO`；隐私清单声明仅使用 `UserDefaults`（CA92.1）；上传用 `xcodebuild -exportArchive`（`destination = upload`，Xcode 账号 `postmaster@onsoft.cn` 会话）；1.0 (1) 已于 2026-12-17 上传成功并提交 TestFlight Beta 版审核；1.0 (2) 已于 2026-12-18 上传成功；1.0 (3) 已于 2026-12-21 上传成功；1.0 (4) 已于 2026-12-28 上传成功；1.0 (5) 已于 2026-12-29 上传成功；1.0 (6) 已于 2026-12-30 上传成功（仅 TestFlight 分发，不上架 App Store） |
| 落盘 | 每次状态变更与结算后持久化 | 2026-12-18 评审修复后：`tick()` 无进度事件时最多每 10 秒落盘一次（事件 / 意图 / 前后台切换 / 时钟回退仍立即落盘，写入失败下个 tick 重试）；写入失败时 toast「存档保存失败」提示一次，写入成功后恢复可再次提示（`GameStoreTests.testSaveFailureShowsToastOnceUntilSaveSucceedsAgain`、`testTickThrottlesPersistWithoutEvents`、`testTickPersistsImmediatelyWhenProgressEventsOccur`） |
| 测试数量 | M1 预估 34 个 | 现共 254 个单元测试（M1 49 个 + M2 / M3 / M4 新增 63 个 + 忙碌动画映射 7 个 + 商店详情与二次确认 5 个 + 离线自动入睡 6 个 + 轻交互阈值 4 个 + 存档失败提示 1 个 + 评审修复 6 个 + 新手链提前完成补记 3 个 + 任务可领取红点 2 个 + 节奏校准与轻量玩法 28 个 + 收尾评审补强 10 个 + 照料轻交互重做与道具专属演出 8 个 + 短时长活动单元 9 个 + 活动次数选择与取消剩余 29 个 + 活动预约执行队列 26 个 − 已删除模板占位 2 个），全部通过 |
| 健康恢复阈值边界 | 规格 4.3 原写「饱食 ≥ 20 且 清洁 ≥ 20」 | 2026-12-18 规格措辞校准为严格大于 20（4.3 / 4.7 / 8.3 / 13 节），与实现（`> 20 + eps`）及 `docs/data-model.md` 3.2 一致：数值连续衰减，恰好等于 20 的瞬间之后即低于阈值，边界按不恢复（衰减侧）处理 |
| 商店分区顺序 | 规格 8.2 列序：食品 → 清洁 → 玩具 → 装饰 → 药品 → 医院服务 | 2026-12-18 已按规格列序调整 `ShopView.shopCards`（零食 / 食物 / 大餐 → 清洁用品 → 玩具三类 → 装饰品三类 → 药品 → 医院服务） |
| 低值气泡与生病 | 规格 4.9 任一数值 < 50 弹气泡 | 生病时顶栏生病横幅优先，低值气泡仅在未生病时显示（`PetHomeView.lowStatBubble` 条件含 `!state.isSick`）；2026-12-18 已回写规格 4.9 |
| 阶段 / 等级提升反馈 | 规格 6.3 阶段变化弹跳 + 称谓提示；等级提升数字跳动 + 轻提示 | 2026-12-18 补齐：跨阶段时 `PetStageView.bounceTrigger` 触发 `PetStageScene.bounce()` 短弹跳，跨等级时等级胶囊弹性脉冲缩放（`PetHomeView.levelPulse`），称谓 / 等级 toast 与 `levelUp` 音效照旧；减弱动态效果时跳过动画 |
| 轻交互单测 | M1 验收要求单测覆盖轻交互成功 / 取消判定 | 2026-12-18 已将喂食 / 洗澡 / 玩耍的手势阈值与完成判定抽离为 `Domain/CareInteractionRules.swift` 纯函数，`CareInteractionOverlay` 调用同一规则，新增 `CareInteractionRulesTests` 4 项单测 |
| 生蛋条件 | 规格 7.6 原仅阶段 ≥ 成年龟 且 学历 ≥ 大学 | 2026-12-18 评审修复：规格 7.6 补充「活动空闲」；`canBreed` 增加 `activity == .idle`，忙碌中入口隐藏、规则层返回 `.requirementNotMet`，不再静默丢弃进行中活动（含预扣学费） |
| 意图失败进度事件 | 原 `mutate` 仅成功时调用 `recordProgressEvents` | 2026-12-18 起无论成功失败均对比前后状态生成进度事件：失败意图补齐在线时间期间触发的生病等提示不再丢失（事件由状态 diff 生成，对失败路径安全） |
| 重置存档失败 | 原 `try? repository.clear()` 吞错且恒返回 true | 2026-12-18 起 `clear()` 抛错时提示「存档重置失败」并返回 `false`，当前 `state` / `notice` 保留；成功路径仍清空 state / notice / toasts |
| 商品分类 | 原 `ShopView` / `PetHomeView` 按中文 `categoryName` 字符串比较 | 2026-12-18 起改用 `ConsumableCategory` / `DecorationCategory` 稳定枚举，`categoryName` 保留为展示用计算属性（文案不变） |
| 音频会话配置 | 原先置 `isSessionConfigured = true` 再 `try? setCategory` | 2026-12-18 起仅 `setCategory` 成功后置位并异步 `activate`，失败则下次播放重试（系统调用无单测，经编译与既有播放路径验证） |
| 节奏校准与轻量玩法 | 试玩反馈 2 天解锁最高学历与岗位 | 2026-12-21 已按评审通过的规格实现：属性门槛前置、可重复课每门每日 1 次、学费 100 / 280 / 1200 / 2400 / 800 / 800、家园 Lv2–Lv5 300 / 1000 / 3000 / 15000、岗位熟练度星级、今日潮汐 8 条、每日委托 2 条、周常目标 3 条；旧档不回退不补偿；新增 28 个单测。评审遗留修复（2026-12-21）：委托 ID 非法（空 / 重复 / 未知）时同日仅补齐当日委托、`settleOffline` / `tick` 时钟回退分支刷新日常与周常、`canStartCourse` 与 `startCourse` 门控对称（`.alreadyStudiedToday` 优先于贝壳不足）、`TasksView` 跳过无法解析的委托 ID、加成系数常量集中定义；并补强 10 个单测（共 182）；模拟器人工验收待用户完成 |
| 照料轻交互重做与道具专属演出 | 原整屏暗色遮罩轻交互（固定 SF Symbol / 圆点、上滑无引导）+ 通用 4 帧吃草莓 / 玩皮球演出 | 2026-12-21 按设计重做：`CareInteractionOverlay` 改为挂在 `stage(_:)` 渐隐遮罩之后的舞台内轻交互层，元素按舞台边长比例围绕乌龟定位并改用商品美术图 `item_<id>` + 道具名胶囊，玩耍加目标标记 / 轨迹 / 手势提示 / 「上滑抛出」，成功判定瞬间轻触感（`.sensoryFeedback(.impact(weight: .light))`），减弱动态效果降级，取消移到舞台右上角且成功过渡中禁用，轻交互期间隐藏生病浮层条；`CareInteractionRules` 改为比例阈值 + 泡泡进度；`StageAction` 携带 itemID 并经 `animationPrefix(hasFrames:)` 映射专属前缀、缺帧回退 `turtle_eat` / `turtle_play`；新增 11 套 × 4 帧素材（44 帧，用户看图确认后入库，待人工验收）；不改存档 / 数值 / 规则 |
| 短时长活动单元 | 原打工 / 学习 / 冒险 1–4 小时长单元，用户反馈一点就要数小时不能玩（2026-12-28 确认方案） | 2026-12-28 已按规格实现：全部打工（8 岗位）/ 课程（9 门）/ 冒险（4 地点）改为 30 分钟单元，单次贝壳、消耗、成长值按原时薪比例重定；非重复学历 / 进修课改短课链（`lessonCount`：中学 2 节、大学 4 节、进修 4 节），首次报名一次缴清学费并校验门槛，后续节免费跳过门槛 / 已完成 / 属性上限 / 今日次数 / 贝壳校验，每节发成长值与学习计数，最后一节发学历 / 属性 / `completedCourses` / 回忆录 / 新手链，进度存 `courseLessonProgress`（结业 / 生蛋清零），课程卡片显示进度与「继续」按钮；冒险掉落改为每累计 N 次必掉 1 件（`dropInterval` 2 / 4 / 6 / 8，掉落表等概率抽取并清零计数，进度存 `adventureDropProgress`）；计数口径每 30 分钟单元计 1 次：熟练度每 10 次升 1 星（5 星 50 次满星）、打工达人 40 次、周常 15 / 10 / 3 次；冒险归来 toast 仅在实际掉落时附带掉落物；旧档缺字段按空补齐，进行中旧长时长活动在 `settleOffline` 开头（含时钟回退分支前）钳制 `activityEndAt = now + 1800`；新增 9 个单测（共 199），规格 / 数据模型 / 架构 / 测试计数同步；UI 人工验收待用户完成 |
| 活动次数选择与取消剩余 | 原打工 / 学习 / 冒险仅单次执行、进行中不可取消 | 2026-12-29 已按规格实现：新增存档字段 `activityTotalCount` / `activityRemainingCount`（解码兜底：进行中旧档视为 1 次、剩余钳制 `0...total−1`、`idle` / `sleeping` 归一 0；回空闲 / 生蛋清 0）；`maxJobCount` / `maxAdventureCount` 复用 `advanceAwakeStep` + `applyCosts` 确定性模拟连续单元（安全上限 100，生病 / 门槛 / 精力不足 / 时间衰减计入上限），`maxCourseCount` 按课链剩余节数（可重复课 1 次）；`startJob` / `startCourse` / `startAdventure` 增加 `count`（默认 1）并校验 `.invalidCount`；`completeActivity` 每单元结算后续接下一单元（剩余 −1、结束时刻顺延 30 分钟）或回空闲清空批次字段，中途生病 / 条件不足自动停止，离线逐单元结算；`cancelRemainingActivity` 仅作废排队剩余次数（总次数修正为当前单元序号、记录无音效 toast 事件，当前单元照常完成，`.nothingToCancel` 表示无可取消）；`GameStore` 暴露 `maxJobCount` / `maxCourseCount` / `maxAdventureCount` / `canCancelRemainingActivity` / `cancelRemainingActivity()` 与 `start*` 的 `count` 参数；`PetHomeView` / `GrowthView` 进度卡「第 k / N 次」+「取消剩余 N 次」入口及二次确认弹窗，`GrowthView` 卡片内次数步进器（可开始且上限 ≥ 2 时显示，默认 1，按钮「×N」）；新增 29 个单测（共 228），规格 / 数据模型 / 架构 / 验收清单 / AGENTS.md / 规则同步；UI 人工验收待用户完成 |
| 活动预约执行队列 | 原占用型活动（打工 / 学习 / 冒险）进行中不能预约后续活动 | 2026-12-30 已按规格实现：新增存档字段 `activityQueue: [QueuedActivity]`（`kind` / `id` / `count`，宽松解码：未知 kind → `.idle`、缺省 count → 1、过滤非法项并截断为 3、空闲 / 睡眠清零，`schemaVersion` 仍为 1）；`GameRules+Queue` 提供 `projectQueue`（复制状态以 `floor: 0` + `MinimumRandomSource` 推进模拟当前与队列各条目完成时刻，安全上限 200 轮）、`reservationStatus`（4 步校验：非占用 `.notBusy` → 满 3 `.queueFull` → 投影受阻 `.queueBlocked` → 未知项 `.unknownItem` → 投影状态虚拟开始校验候选并给出 `maxCount` 与 `blockReason`）、`reserveActivity`（同序校验 + `1...maxCount` 校验，入队不扣费不占复读、无副作用）、`cancelReservation`（逐项移除）、`startNextQueuedActivity`（自动开始队首，失败清空整个队列并保持空闲）；`completeActivity` 回空闲后自动调用 `startNextQueuedActivity`（批次逐单元结束后自动开始，离线 `settleOffline` 借此跨时段连续执行与结算）；`advance` 缺失 `activityEndAt` 防御与 `breedNextGeneration` 清空队列；`GameStore` 暴露 `reservationStatus(kind:id:)` / `canReserve(kind:id:)` / `maxReserveCount(kind:id:)` 与 `reserveJob/reserveCourse/reserveAdventure(id:count:)` / `cancelReservation(at:)`；`GrowthView` 忙碌时卡片按钮改「预约」（禁用时显示原因）、步进器按投影上限、当前活动卡片标题旁「进行中」徽标、「进行中」卡片内列预约队列行与取消二次确认（`activeDialog`）；新增 4 条静音事件（已预约 / 已取消预约 / 已开始预约的 / 预约未能开始）；新增 26 个单测（共 254），规格 / 数据模型（已先行提交 7cc62e7）/ 架构 / 验收清单 / AGENTS.md / 规则同步；UI 人工验收待用户完成 |
