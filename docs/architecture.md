# VirtualPet 架构（M1）

- 状态：M1 实现事实源（以实际代码为准）
- 关系：需求见 `docs/superpowers/specs/2026-12-16-virtualpet-game-design.md`（唯一需求事实源）；字段、数值与存档细节见 `docs/data-model.md`；架构基线与边界原则见 `.qoder/rules/20-architecture.md`
- 范围：仅记录 M1（照料经济）已实现的模块、数据流、文件职责、渲染与已知偏差；M2–M4 系统不在本文件展开

---

## 1. 分层与依赖方向

依赖方向单向：**UI → Store → Domain / Services**；Domain 不依赖任何外层（只 `import Foundation`）。UI 不直接读写文件系统或持久化；养成逻辑、数值与时间推进全部在 Domain / Store，渲染层不持有业务状态。

工程默认 `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`、`SWIFT_APPROACHABLE_CONCURRENCY = YES`：Domain / Services 类型显式标注 `nonisolated`（可在任意线程独立测试），Store 与 UI 遵循默认 `MainActor` 隔离。

| 层 | 文件 | 职责 | 约束 |
|----|------|------|------|
| **Domain** | `Domain/GameState.swift`、`Domain/ItemCatalog.swift`、`Domain/GameRules+Time.swift`、`Domain/GameRules+Actions.swift` | 值类型状态模型（`ActivityState`、`PetStats`、`GameState`）、商品目录（`ItemCatalog`）、`GameRules` 纯静态函数（时间推进、离线结算、动作与购买规则、取名校验） | 纯 Swift `nonisolated` 值类型与纯函数；仅 `import Foundation`；禁止 `import SwiftUI` / `UIKit`；可脱离 UI 单测 |
| **Services** | `Services/GameClock.swift`（`GameClock` 协议、`SystemClock`）；`Services/SaveRepository.swift`（`SaveLoadResult`、`SaveRepository` 协议、`JSONFileSaveRepository`） | 时间来源与本地 JSON 存档读写（路径、版本探测、损坏备份、原子写） | `nonisolated` 协议 + 实现；通过 `GameStore` 初始化参数注入；测试注入 `TestClock` / `InMemorySaveRepository`，Preview 注入 `PreviewSaveRepository` |
| **Store** | `Store/GameStore.swift` | `@Observable` 唯一权威状态源：持有 `state`（`private(set) var state: GameState?`）、`isBlocked`、`notice`；启动读档与离线结算、可用性计算属性、全部意图入口、时间推进（`tick` / `mutate`）、前后台生命周期、落盘 | 不 import SwiftUI；只通过 `GameRules` 与 `SaveRepository` / `GameClock` 协作 |
| **UI** | `VirtualPetApp.swift`、`App/RootView.swift`、`Features/*`、`Support/PreviewSupport.swift` | SwiftUI 视图只读 `store` 并通过 `store` 意图方法改状态；轻交互、弹层、演出为 UI 瞬时状态；`PetStageScene` 只渲染、不做业务逻辑 | 不直接读写持久化 / 文件系统；不在 `body` 写业务规则 |

`GameStore` 关键接口：

- 状态：`state: GameState?`（`private(set)`）、`isBlocked: Bool`（`private(set)`）、`notice: String?`（可写，`clearNotice()` 清除）。
- 可用性计算属性：`canGreet` / `canFeed` / `canBath` / `canPlay` / `canSleep` / `canWake`（委托 `GameRules.canX`，`state == nil` 时为 `false`）。
- 意图入口（均返回 `Bool`，表示规则错误是否为空；内部统一走 `mutate`）：`greet()`、`feed(itemID:)`、`bath(itemID:)`、`play(itemID:)`、`sleep()`、`wake()`、`buyConsumable(itemID:)`、`buyDecoration(itemID:)`；另有 `completeOnboarding(name:)`（不受 `mutate` 管辖，负责建档并落盘）。
- 时间与生命周期：`tick()`、`handleForeground()`、`handleBackground()`。
- 私有：`loadInitial()`、`mutate(_:)`、`persist()`。

---

## 2. 数据流

### 2.1 启动与读档

`VirtualPetApp` 创建 `@State private var store = GameStore()`（默认注入 `SystemClock()` 与 `JSONFileSaveRepository()`）→ `GameStore.init` 调用 `loadInitial()`：

- 无存档 → `state = nil` → `RootView` 显示 `OnboardingView`；
- 有存档 → `settleOffline(at: now)` + `persist()` → `state` 非空 → `RootView` 显示双 Tab 主页；
- 损坏 → `state = nil` + `notice`（弹窗提示后回到领养流程）；
- 高版本 → `state = nil` + `isBlocked = true` + `notice`（`RootView` 显示只读阻塞文案，不显示领养页）。

读写细节见 `docs/data-model.md` 第 2 节。

### 2.2 用户意图与单向流

```
用户点击 / 手势
  → 视图调用 store 意图（greet / feed / bath / play / sleep / wake / buyConsumable / buyDecoration）
    或领养完成时调用 store.completeOnboarding(name:)
  → GameStore.mutate：
       先按 delta = now - lastUpdatedAt 以 floor 0 补齐在线时间推进（delta < 0 仅重置 lastUpdatedAt 不衰减）
       再调用对应 GameRules 纯函数校验并变更 GameState
       用新值替换 state（连同失败意图也落盘已补齐的时间）
  → persist() → SaveRepository.save → JSONFileSaveRepository（原子写 save.json）
  → @Observable 触发视图刷新
```

- 规则失败不抛错到 UI：意图返回 `Bool`；按钮可用性由 `store.canX && !isLocked` 提前禁用，规则层再做二次校验。
- 领养：`OnboardingView` 仅在孵化动画（1.2 秒）结束后调用 `store.completeOnboarding(name:)`，内部经 `GameRules.makeInitialState` 建档并立即落盘；成功前退出 App 不产生存档。

### 2.3 在线时间推进（1 秒 tick）

`RootView` 的 `.task` 循环：

```swift
while !Task.isCancelled {
    store.tick()
    try? await Task.sleep(for: .seconds(1))
}
```

`tick()` 仅在 `isForeground == true` 且存在 `state` 时执行：`delta = now - lastUpdatedAt`；`delta > 0` 以 `floor = 0` 调用 `GameRules.advance` 并落盘；`delta == 0` 直接返回；`delta < 0` 重置 `lastUpdatedAt = now` 并落盘（不衰减）。

### 2.4 前后台生命周期

`RootView.onChange(of: scenePhase)`：

| scenePhase | 调用 | 行为 |
|------------|------|------|
| `.active` | `store.handleForeground()` | `isForeground = true`；有存档则 `settleOffline(at: now)`（7 天上限、floor 10、时钟回退处理）并立即落盘 |
| `.background` | `store.handleBackground()` | `isForeground = false`；`persist()` 保存当前状态 |
| `.inactive` | 不处理 | — |

**`isForeground` 守卫存在的原因**：回到前台时 `scenePhase` 回调与 1 秒 `.task` tick 的先后顺序不受保证。若 tick 先于 `handleForeground()` 执行且无守卫，会按在线规则（floor 0）消耗掉整段离线时间，绕过离线保底（floor 10）。因此 `tick()` 在非前台时直接跳过，离线时段统一由 `handleForeground()` 的 `settleOffline` 以 floor 10 结算。这是对计划中 `scenePhase == .background → store.saveNow()` 的**有意偏离**（见第 5 节）。

### 2.5 UI 瞬时状态

- `PetHomeView` 的 `isBusy`、`interaction`、`pendingSelection`（sheet 选择后延迟到 `onDismiss` 启动覆盖层的传值）、`stageAction`、`pickerKind`；`OnboardingView` 的 `name`、`isHatching`；`ShopView` 的 `segment`；`RootView` 的 `selectedTab` 仅用于 UI 展示、动画与防连点锁定（`isLocked = isBusy || interaction != nil`），**不是游戏状态**，不进入 `GameState`、不落盘。
- `CareInteractionOverlay`（喂食上拖 / 洗澡滑动擦泡泡 / 玩耍上滑）仅在手势成功（`onSuccess`）时由 `PetHomeView.complete(_:)` 调用 `store.feed/bath/play`；取消（`onCancel`）只关闭覆盖层，不调用 store、不消耗道具、不加数值。
- 道具面板 `ItemPickerSheet` 选择道具后写入 `pendingSelection`，在 sheet `onDismiss` 时打开对应轻交互；库存为空时只显示「去商店」（切到商店 Tab，不消耗任何状态）。
- 演出时长（打招呼 1.5 秒；喂食 / 洗澡 / 玩耍 1.2 秒）只控制 `stageAction` 重置与 `isBusy` 解锁时机，不影响规则计算与落盘时机（成功即落盘）。

---

## 3. 组件 / 文件职责表

### App 与源码

| 文件 | 层 | 职责 |
|------|----|------|
| `VirtualPet/VirtualPet/VirtualPetApp.swift` | App 入口 | `@main` App；`@State private var store = GameStore()`；`WindowGroup` 注入 `RootView(store:)` |
| `VirtualPet/VirtualPet/App/RootView.swift` | UI | 根视图：`store.isBlocked` 显示阻塞文案；`store.state == nil` 显示 `OnboardingView`；否则双 Tab（宠物 / 商店）；1 秒 `.task` 调 `store.tick()`；`scenePhase` 生命周期分发；`store.notice` 弹窗 |
| `VirtualPet/VirtualPet/Domain/GameState.swift` | Domain | `ActivityState`、`PetStats`、`GameState`：字段默认值、`Codable`、解码缺省补齐与钳制 |
| `VirtualPet/VirtualPet/Domain/ItemCatalog.swift` | Domain | `ItemKind`、`ConsumableItem`（含 `effectText`）、`DecorationItem`、`ItemCatalog`（6 食品 / 3 清洁 / 6 玩具 / 6 装饰品与查询辅助） |
| `VirtualPet/VirtualPet/Domain/GameRules+Time.swift` | Domain | `advance`、`settleOffline`、`offlineInterval`：清醒 / 睡眠推进、阈值与保底分段、7 天上限、时钟回退、醒来成长值 |
| `VirtualPet/VirtualPet/Domain/GameRules+Actions.swift` | Domain | `GameRuleError`、`validateName`、`makeInitialState`、动作 `canX` / 执行函数、`purchaseConsumable` / `purchaseDecoration`、道具扣减 |
| `VirtualPet/VirtualPet/Services/GameClock.swift` | Services | `GameClock` 协议（`now: Date`）与 `SystemClock` |
| `VirtualPet/VirtualPet/Services/SaveRepository.swift` | Services | `SaveLoadResult`、`SaveRepository` 协议、`JSONFileSaveRepository`（默认路径 `Application Support/VirtualPet/save.json`、`VersionProbe` 版本探测、损坏备份 `.corrupt-<毫秒>.json`、原子写） |
| `VirtualPet/VirtualPet/Store/GameStore.swift` | Store | `@Observable` 权威状态、读档与离线结算、可用性属性、意图、`mutate`、`tick`、前后台处理、`persist` |
| `VirtualPet/VirtualPet/Features/Onboarding/OnboardingView.swift` | UI | 领养蛋与取名页：输入去空白非空才可点「确认」；1.2 秒孵化动画（`EggHatchAnimation`）后调用 `store.completeOnboarding(name:)`，失败回退输入态；未完成不产生存档 |
| `VirtualPet/VirtualPet/Features/Pet/PetHomeView.swift` | UI | 宠物页：名字 / 贝壳 / 固定「纸箱小窝 Lv.1」、四维条（`StatsView`）、舞台（`home_lv1_cardboard` 背景 + `PetStageView` + 装饰品覆盖层）、动作栏（睡眠中仅「唤醒」）、道具面板与轻交互调度、演出锁定 |
| `VirtualPet/VirtualPet/Features/Pet/PetStageScene.swift` | 渲染（SpriteKit） | `StageLoop`（`idle` / `sleep`）、`StageAction`（`hello` / `eat` / `bath` / `play`）、`SKScene` 帧动画播放：`"loop"` / `"action"` 动作 key、`actionToken` 守卫、4 帧/套取纹理；不含业务逻辑 |
| `VirtualPet/VirtualPet/Features/Pet/PetStageView.swift` | UI 桥接 | 用 `SpriteView(scene:options: [.allowsTransparency])` 嵌入 `PetStageScene`；同步尺寸（`resize`）、循环（`setLoop`）与单次动作（`playOnce`） |
| `VirtualPet/VirtualPet/Features/Pet/CareInteractionOverlay.swift` | UI | 喂食（上拖到嘴边：`height < -140` 且 `abs(width) < 120`）、洗澡（滑动累计距离 ≥ 220）、玩耍（上滑 `height < -100`）三项轻交互覆盖层与取消按钮；仅回调 `onSuccess` / `onCancel` |
| `VirtualPet/VirtualPet/Features/Pet/ItemPickerSheet.swift` | UI | 道具选择面板：按 `ItemPickerKind`（food / cleaner / toy）列库存 > 0 的道具（名称、`effectText`、余量）；库存空显示「去商店」 |
| `VirtualPet/VirtualPet/Features/Shop/ShopView.swift` | UI | 商店 / 背包分段：按分类分区（零食 / 食物 / 大餐；清洁用品；玩具三类；装饰品三类）、购买按钮（贝壳不足禁用）、装饰品已拥有显示「已拥有」不显示购买按钮；背包仅列消耗品 |
| `VirtualPet/VirtualPet/Support/PreviewSupport.swift` | DEBUG 支持 | `#if DEBUG` 下的 `PreviewSaveRepository` 与 `GameStore.preview(state:)`，仅用于 SwiftUI Preview（内存仓库不写磁盘） |

### 测试与验证

| 文件 | 内容 | 用例数 |
|------|------|--------|
| `VirtualPet/VirtualPetTests/GameStateTests.swift` | 初始默认值、缺字段补齐与越界钳制、Codable 往返 | 3 |
| `VirtualPet/VirtualPetTests/ItemCatalogTests.swift` | 食品 / 清洁 / 玩具 / 装饰品目录与规格一致、查询、ID 唯一、`effectText` | 6 |
| `VirtualPet/VirtualPetTests/GameRulesTimeTests.swift` | 清醒衰减、心情附加衰减与阈值跨越、离线保底不抬高、睡眠自动醒与成长值、7 天上限与回退、时钟回退、重复离线结算、非 idle 不推进、零 / 负区间 | 13 |
| `VirtualPet/VirtualPetTests/GameRulesActionsTests.swift` | 取名校验与建档、打招呼、喂食、洗澡 / 玩耍、睡眠 / 唤醒、购买消耗品 / 装饰品 | 6 |
| `VirtualPet/VirtualPetTests/SaveRepositoryTests.swift` | 缺失文件、保存的 JSON 含 schemaVersion、目录创建与往返、损坏备份、非法 schemaVersion、高版本优先于非法正文、只读不覆盖、缺字段补默认 | 8 |
| `VirtualPet/VirtualPetTests/GameStoreTests.swift` | 空仓库与领养、读档离线结算并落盘、tick 在线推进与落盘、时钟回退、前后台规则差异、后台忽略 tick、意图流、损坏 / 高版本处理、失败意图补齐时间、领养后 tick、mutate 时钟回退 | 11 |
| `VirtualPet/VirtualPetTests/TestSupport.swift` | 测试替身：`TestClock`、`InMemorySaveRepository` | — |
| `VirtualPet/VirtualPetTests/VirtualPetTests.swift` | Xcode 模板用例 | 2 |
| `VirtualPet/VirtualPetUITests/VirtualPetUITests.swift` | Xcode 模板 UI 测试；M1 不运行，仅在用户明确要求时运行 / 补充 | 2（不运行） |

单元测试合计 **49** 个。

验证命令（仓库根目录执行）：

```bash
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests
```

预期：`** BUILD SUCCEEDED **` 且 `** TEST SUCCEEDED **`（49 个单元测试，0 失败，0 跳过）。UI 测试仅在用户明确要求时运行；模拟器人工验收由用户完成。

---

## 4. 渲染（SpriteKit 舞台）

- `PetStageView` 经 `SpriteView(scene:options: [.allowsTransparency])` 把 `PetStageScene` 嵌入 SwiftUI；场景 `scaleMode = .resizeFill`、`backgroundColor = .clear`；`petNode` 尺寸为舞台短边 55%，位置 `(width / 2, height * 0.45)`；`resize(to:)` 跟随 SwiftUI 尺寸变化。
- 循环（`StageLoop`）：
  - `idle` → 前缀 `turtle_idle`，每帧 0.4s；`sleep` → 前缀 `turtle_sleep`，每帧 0.6s。
  - 以 key `"loop"` 运行 `.repeatForever` 序列动画，`restore: false`（保持最后一帧贴图，避免循环首尾闪回）。
  - `setLoop`：目标相同且 `"loop"` 动作在播则跳过；更新目标 `loop` 后，若当前有单次动作（存在 `"action"` key）在播则只记录新循环，待动作结束后回到 `self.loop`。
- 单次动作（`StageAction`）：`hello` / `eat` / `bath` / `play` → 前缀 `turtle_hello` / `turtle_eat` / `turtle_bath` / `turtle_play`；每帧时长 `hello` 0.35s，其余 0.30s。
  - `playOnce` 生成新的 `actionToken`（`UUID`），移除 `"loop"` 与 `"action"` 旧动作，以 key `"action"` 播放一次序列动画（`restore: true`）；完成闭包先校验 token 与当前一致才恢复循环并回调（防止旧动作回调覆盖新动作）。
- 帧纹理命名：`String(format: "%@_%02d", prefix, index)`，`index` 为 1...4（6 套前缀各 4 帧，共 24 个 imageset）。
- 场景不持有 `GameState`、不计算数值、不推进时间，仅响应 SwiftUI 传入的 `loop` / `action`。
- 舞台背景由 `PetHomeView` 用 SwiftUI `Image("home_lv1_cardboard")` 提供，装饰品覆盖层用 `ItemCatalog.ownedDecorations(in:)` + SF Symbols（挂饰 / 氛围在上方、摆件在下方），均不参与点击（`.allowsHitTesting(false)`）。
- **当前资源状态**：上述 24 个序列帧 imageset 与 `home_lv1_cardboard` 已导入 `Assets.xcassets`（共 25 个，2026-12-16）；归档与采用版本见 `docs/art-assets.md`。

---

## 5. 与计划的偏差与已知限制

| 项 | 计划 / 预期 | 实际实现与原因 |
|----|-------------|----------------|
| Task 2 时间规则 | 按阈值步进 | `advanceIdleStep` 增加边界吸附（`boundaryEpsilon = 1e-9`）并移除极小步长提前返回（bugfix）：避免浮点累积误差（如停在 `20.000000000000014`）算出近 0 步长导致后续整段时间被跳过；`GameRulesTimeTests` 增加阈值跨越与重复离线结算用例（13 个，计划 7 个） |
| Task 4 损坏备份 | 移动原文件 | 移动失败时返回 `.corrupted(backupURL: nil)` 且原文件保留不删除（不静默丢档） |
| Task 5 前后台 | `.background → store.saveNow()` | 以 `isForeground` 守卫 + `handleBackground()` / `handleForeground()` 替代 `saveNow()`，避免前台 1 秒 tick 与 `scenePhase == .active` 时序竞态绕过离线保底（详见 2.4）；`.inactive` 不处理 |
| Task 7 舞台动画 | `playOnce` 直接串接回调；循环 `restore: true` | 单次动作以 `"action"` key 管理并加 `actionToken` 守卫；循环动画改为 `restore: false` 避免循环首尾闪回；动作播放期间切换循环延迟到动作结束生效 |
| Task 8 轻交互与布局 | 每视图含 Preview；44pt 热区与横竖屏验收 | `CareInteractionOverlay` 未提供 `#Preview`；部分按钮 / 热区依赖 `.frame(minWidth/minHeight: 44)`，横竖屏与 iPad 大屏下的布局与热区打磨（计划 Task 10 Step 4 第 8 条）尚未完成，留待 M4 打磨与全设备验收 |
| 心情附加衰减阈值 | 规格 4.3 原写饱食 / 清洁 `< 20` 额外 −2/小时 | 代码实现为 `<= 20`；经用户确认（2026-12-16）规格 4.3 已回写为 `≤ 20`，代码无需变更 |
| 素材（Task 0） | 25 个 imageset 入库并登记 `docs/art-assets.md` | 已完成（2026-12-16）：6 套 × 4 帧动作序列与 Lv1 场景图归档至 `art/`，25 个 imageset 导入 `Assets.xcassets`，`docs/art-assets.md` 已登记采用版本（序列帧 v1、Lv1 场景图 v1） |
| 验收 | 计划 Task 10 Step 4 模拟器人工验收 | 待用户执行确认；不得以编译 / 单测通过等同于 UI 验收 |
| 测试数量 | 计划预估 34 个 | 实际 49 个单元测试（模板 2 + GameState 3 + ItemCatalog 6 + Time 13 + Actions 6 + Save 8 + Store 11），全部通过 |
| 落盘 | 每次状态变更与结算后持久化 | `tick()` 每秒落盘一次（存档 < 2KB，可接受）；写入错误被 `try?` 吞掉，无失败提示 |

---

## 6. M1 范围之外（M2–M4，不预留空实现）

以下系统属于后续里程碑，M1 代码中不包含实现、不预留占位字段或空方法：

- **M2**：成长 Tab、健康 / 生病 / 治疗（药品 / 医院 / 自然恢复 / 求助）、打工 5 岗位、学习 6 课程、属性 / 学历、成长值阶段与等级、活动状态机（`working` / `studying` 结算）、分段离线结算、日常任务 / 新手任务链 / 成就、每日重置。
- **M3**：进修学院与专精岗位、联赛 3×5 段位、冒险 4 地点（`adventuring`）、家园 Lv2–Lv5 升级 / 加成 / 场景图、图鉴 / 称号 / 成就扩展 / 回忆录、生蛋传承与世代历史、新增成长 / 任务 / 档案 Tab。
- **M4**：设置页（音效 / BGM 开关、重置存档、关于）、音效与 BGM 接入、表现打磨（含横竖屏 / 热区）、数值试玩校准、测试补齐、真机验证与发布准备。
