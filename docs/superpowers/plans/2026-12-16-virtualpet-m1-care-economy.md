# VirtualPet M1（照料经济）Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 交付可运行、可单测的 M1 版本：领养蛋 + 必填取名孵化、宠物页与 SpriteKit 舞台（6 套逐帧序列）、四维照料（打招呼 / 喂食 / 洗澡 / 玩耍 / 睡觉，含 B7 三项轻交互）、3 类 6 种食品 / 3 种清洁用品 / 3 类 6 种玩具 / 3 类 6 种装饰品的商店与背包、100 贝壳经济、本地 JSON 存档与四维离线结算。

**Architecture:** 纯 Swift 值类型领域层（`GameState` + `ItemCatalog` + `GameRules`），不 import SwiftUI / UIKit；协议化的 `GameClock` 与 `SaveRepository`（本地 JSON + 版本号 + 损坏备份 + 缺字段默认补齐 + 越界钳制 + 高版本只读）；`@Observable GameStore` 作为唯一状态源与意图入口，UI 经它驱动并观察刷新；`PetStageScene`（SpriteKit `SKScene`）只渲染状态与播放序列帧，由 `PetStageView` 经 `SpriteView` 嵌入 SwiftUI。M1 只有「宠物」「商店」两个 Tab（档案 / 成长 / 任务留给 M2–M3）。

**Tech Stack:** Swift 5 语言模式（`SWIFT_APPROACHABLE_CONCURRENCY=YES`、`SWIFT_DEFAULT_ACTOR_ISOLATION=MainActor`）、SwiftUI、SpriteKit、XCTest；无第三方依赖；最低 iOS 27.2；Xcode 27.3。

**提交门禁：** 项目规则要求未经用户明确同意不得 commit / push / 建 PR。执行本计划时，每个任务末尾的「Commit」步骤仅在用户已明确授权提交时执行；未授权则跳过提交、保留工作区改动并在阶段末统一向用户确认提交信息。禁止 push。

**验证命令（在仓库根目录执行，均非交互后台运行）：**

- 编译：`xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build`
- 单元测试：`xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests`
- 禁止默认执行含 UI 测试的全量 `test`；UI 测试只在用户明确要求时运行。

**需求来源：** `docs/superpowers/specs/2026-12-16-virtualpet-game-design.md`（唯一需求事实源）。M1 验收对照规格第 4、5.2、5.3、5.4、6.4.1、8.1、8.2（M1 相关部分）、8.3 交互 1/7/13、10、11.1、11.2、12（M1）、13 第 1、2、6、9、10、11 条。

---

## 文件结构（M1 结束后）

```
VirtualPet/VirtualPet/
  VirtualPetApp.swift                     修改：注入 GameStore，根视图 RootView
  ContentView.swift                       删除（模板占位）
  App/RootView.swift                      新建：根分支（领养 / 主界面 / 高版本阻塞）、1s tick、前台离线结算、提示
  Domain/GameState.swift                  新建：ActivityState、PetStats、GameState（含解码默认与钳制）
  Domain/ItemCatalog.swift                新建：ItemKind、ConsumableItem、DecorationItem、6+3+6+6 商品静态目录
  Domain/GameRules+Time.swift             新建：四维衰减、睡眠、离线结算（floor 10）与 7 天上限、时钟回退
  Domain/GameRules+Actions.swift          新建：取名、打招呼/喂食/洗澡/玩耍/睡觉/唤醒、购买消耗品/装饰品
  Services/GameClock.swift                新建：GameClock 协议与 SystemClock
  Services/SaveRepository.swift           新建：SaveLoadResult、SaveRepository 协议、JSONFileSaveRepository
  Store/GameStore.swift                   新建：@Observable 单一状态源与意图入口
  Features/Onboarding/OnboardingView.swift 新建：领养蛋、必填取名、孵化演出
  Features/Pet/PetHomeView.swift          新建：顶部信息、四维条、舞台容器、动作栏、道具面板与轻交互调度
  Features/Pet/PetStageScene.swift        新建：SpriteKit 场景，idle/sleep 循环 + hello/eat/bath/play 单次动画
  Features/Pet/PetStageView.swift         新建：SpriteView 包装与尺寸/循环/动作更新
  Features/Pet/CareInteractionOverlay.swift 新建：B7 三项轻交互覆盖层（拖动喂食 / 滑动擦泡泡 / 上滑抛球）
  Features/Pet/ItemPickerSheet.swift      新建：道具选择面板（库存为空 → 去商店）
  Features/Shop/ShopView.swift            新建：商店/背包分段、商品分组、购买、已拥有/不占背包
  Support/PreviewSupport.swift            新建：仅 DEBUG 的 Preview 存档仓库与 GameStore.preview()
  Assets.xcassets/                        Task 0 导入 24 帧序列图与 1 张 Lv1 家园场景图（25 个 imageset）
VirtualPet/VirtualPetTests/
  TestSupport.swift                       新建：TestClock、InMemorySaveRepository
  GameStateTests.swift                    新建
  ItemCatalogTests.swift                  新建
  GameRulesTimeTests.swift                新建
  GameRulesActionsTests.swift             新建
  SaveRepositoryTests.swift               新建
  GameStoreTests.swift                    新建
docs/architecture.md                      新建：模块划分、依赖方向、数据流、M1 文件职责
docs/data-model.md                        新建：GameState JSON 结构、字段默认/钳制、商品 ID 表
docs/art-assets.md                        修改：登记序列帧与 Lv1 场景图、App 采用版本
.qoder/rules/20-architecture.md           修改：回填模块划分与 M1 架构
.qoder/rules/40-art-assets.md             修改：扩展序列帧命名与场景图目录（需用户确认）
```

**依赖顺序：** Task 0（素材，可并行）→ Task 1 领域模型/目录 → Task 2 时间规则 → Task 3 动作/购买规则 → Task 4 存档仓库 → Task 5 GameStore → Task 6 根视图与领养页 → Task 7 SpriteKit 舞台 → Task 8 宠物页（含道具面板、轻交互、动作栏、装饰品展示）→ Task 9 商店/背包 → Task 10 文档回填与验收。每个任务的测试文件路径均以仓库根目录为相对路径。

---

### Task 0: M1 素材准备与入库（需用户确认后归档）

**Files:**
- Modify: `.qoder/rules/40-art-assets.md`（新增序列帧命名与场景图目录约定）
- Modify: `docs/art-assets.md`（登记本任务归档文件与 App 采用版本）
- Create: `art/actions/turtle_{idle,hello,eat,bath,play,sleep}_v1_{01,02,03,04}.png`（6 套 × 4 帧 = 24 个文件）
- Create: `art/scenes/home_lv1_v1.png`（Lv1 家园场景图）
- Create: `VirtualPet/VirtualPet/Assets.xcassets/turtle_{idle,hello,eat,bath,play,sleep}_{01,02,03,04}.imageset/`（24 个 imageset）
- Create: `VirtualPet/VirtualPet/Assets.xcassets/home_lv1_cardboard.imageset/`（1 个 imageset）

**约束：** `art/`、`vibe_images/` 已有文件只读，不覆盖、不删除、不重命名；新素材全部去「AI 生成」水印；未经用户确认不把新图导入 App。本任务需先向用户展示候选图并获确认；若用户尚未确认，后续任务的编译与单测不依赖实际图片（`SKTexture(imageNamed:)` / `Image("home_lv1_cardboard")` 缺失只影响模拟器画面，不影响编译），但 M1 验收前必须完成本任务。

- [ ] **Step 1: 确认命名扩展并更新规则**

在 `.qoder/rules/40-art-assets.md` 的命名规范处补充（保留原有单图命名不变）：

- 逐帧序列源文件：`art/actions/<角色>_<主题>_v<版本>_<两位帧号>.png`（例：`turtle_idle_v1_01.png`）
- 家园场景图：`art/scenes/home_lv<n>_v<版本>.png`（Lv1 为 `home_lv1_v1.png`），`art/scenes/` 为新增正式素材目录
- 序列帧主题与帧数登记：`idle`(4) / `hello`(4) / `eat`(4) / `bath`(4) / `play`(4) / `sleep`(4)

在 `docs/art-assets.md` 增加「M1 动作序列（4 帧/套）」表：6 套主题、源文件路径模式、App imageset 前缀（`turtle_idle_01`…`turtle_sleep_04`）、状态「待生成/待确认/已确认」；并增加「家园场景图」表登记 `home_lv1_v1.png` → `home_lv1_cardboard`。

- [ ] **Step 2: 生成并去水印归档**

以 `art/concepts/turtle_chibi_base_v2.png` 为角色基准，分别参考 `art/actions/turtle_hello_v1.png`、`turtle_eat_v1.png`、`turtle_bath_v1.png`、`turtle_play_v1.png`、`turtle_sleep_v1.png` 的动作语义，生成 6 套各 4 帧动作序列与 1 张 Lv1 家园场景图（纸箱小窝氛围，无乌龟主体，避免遮挡舞台中央乌龟位置）。每张图满足：1024×1024、RGBA 透明 PNG（场景图可用不透明 PNG）；逐帧角色比例与位置一致；序列帧已去除「AI 生成」水印。将候选图先展示给用户确认，确认后写入上述 `art/actions/` 与 `art/scenes/` 新文件（不覆盖旧文件）。

- [ ] **Step 3: 导入 Assets.xcassets**

为每个确认后的 PNG 建立 imageset（目录名即 imageset 名，内部 PNG 同名）：

- `art/actions/turtle_<theme>_v1_<NN>.png` → `Assets.xcassets/turtle_<theme>_<NN>.imageset/turtle_<theme>_<NN>.png`
- `art/scenes/home_lv1_v1.png` → `Assets.xcassets/home_lv1_cardboard.imageset/home_lv1_cardboard.png`

每个 imageset 的 `Contents.json` 内容（以 `turtle_idle_01` 为例，其余仅替换 `filename`）：

```json
{
  "images" : [
    {
      "filename" : "turtle_idle_01.png",
      "idiom" : "universal"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
```

- [ ] **Step 4: 更新清单并验证文件**

在 `docs/art-assets.md` 把 24 帧与场景图状态改为「已确认并入库」，注明「App 采用版本：序列帧 v1、Lv1 场景图 v1」，并在原旧单帧条目备注「保留为源图，App 采用序列帧 v1」。

Run:

```bash
for f in art/actions/turtle_*_v1_0*.png art/scenes/home_lv1_v1.png; do sips -g pixelWidth -g pixelHeight -g hasAlpha "$f"; done
ls VirtualPet/VirtualPet/Assets.xcassets | sort
```

Expected: 25 个文件均为 1024×1024；`Assets.xcassets` 下出现 `turtle_bath_01`…`turtle_sleep_04` 与 `home_lv1_cardboard` 共 25 个新 imageset。

- [ ] **Step 5: 验证编译**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build`

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 6: Commit（需先获用户同意提交）**

```bash
git add .qoder/rules/40-art-assets.md docs/art-assets.md art/actions art/scenes VirtualPet/VirtualPet/Assets.xcassets
git commit -m "feat(assets): 归档并导入 M1 动作序列帧与 Lv1 家园场景图"
```

---

### Task 1: 领域模型、商品目录与初始状态（纯 Swift）

**Files:**
- Create: `VirtualPet/VirtualPet/Domain/GameState.swift`
- Create: `VirtualPet/VirtualPet/Domain/ItemCatalog.swift`
- Create: `VirtualPet/VirtualPetTests/GameStateTests.swift`
- Create: `VirtualPet/VirtualPetTests/ItemCatalogTests.swift`

- [ ] **Step 1: 写失败测试**

创建 `VirtualPet/VirtualPetTests/GameStateTests.swift`：

```swift
import XCTest
@testable import VirtualPet

final class GameStateTests: XCTestCase {
    func testInitialStateDefaults() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let state = GameState(createdAt: now, petName: "小龟")
        XCTAssertEqual(state.schemaVersion, 1)
        XCTAssertEqual(state.petName, "小龟")
        XCTAssertEqual(state.createdAt, now)
        XCTAssertEqual(state.lastUpdatedAt, now)
        XCTAssertEqual(state.stats, PetStats())
        XCTAssertEqual(state.stats.satiety, 80)
        XCTAssertEqual(state.stats.cleanliness, 80)
        XCTAssertEqual(state.stats.mood, 80)
        XCTAssertEqual(state.stats.energy, 80)
        XCTAssertEqual(state.stats.health, 100)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertNil(state.activityID)
        XCTAssertNil(state.activityEndAt)
        XCTAssertEqual(state.currency, 100)
        XCTAssertTrue(state.inventory.isEmpty)
        XCTAssertTrue(state.ownedDecorations.isEmpty)
        XCTAssertEqual(state.growthXp, 0)
    }

    func testDecodeFillsMissingFieldsAndClampsOutOfRangeValues() throws {
        let json = """
        {
          "schemaVersion": 1,
          "createdAt": 0,
          "lastUpdatedAt": 0,
          "petName": "阿龟",
          "stats": { "satiety": 150, "cleanliness": -20 },
          "currency": -5,
          "inventory": { "seaweed": 2, "soap": 0 },
          "growthXp": -3
        }
        """.data(using: .utf8)!
        let state = try JSONDecoder().decode(GameState.self, from: json)
        XCTAssertEqual(state.petName, "阿龟")
        XCTAssertEqual(state.stats.satiety, 100)
        XCTAssertEqual(state.stats.cleanliness, 0)
        XCTAssertEqual(state.stats.mood, 80)
        XCTAssertEqual(state.stats.energy, 80)
        XCTAssertEqual(state.stats.health, 100)
        XCTAssertEqual(state.currency, 0)
        XCTAssertEqual(state.inventory, ["seaweed": 2])
        XCTAssertEqual(state.ownedDecorations, [])
        XCTAssertEqual(state.growthXp, 0)
        XCTAssertEqual(state.activity, .idle)
    }

    func testCodableRoundTrip() throws {
        var state = GameState(createdAt: Date(timeIntervalSince1970: 100), petName: "团团")
        state.stats.mood = 42
        state.inventory["ball"] = 3
        state.ownedDecorations = ["shell_wind_chime"]
        state.growthXp = 12
        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(GameState.self, from: data)
        XCTAssertEqual(decoded, state)
    }
}
```

创建 `VirtualPet/VirtualPetTests/ItemCatalogTests.swift`：

```swift
import XCTest
@testable import VirtualPet

final class ItemCatalogTests: XCTestCase {
    func testFoodCatalogMatchesSpec() {
        XCTAssertEqual(ItemCatalog.foods.map(\.id), [
            "seaweed_seed", "small_shrimp", "seaweed", "turtle_food", "fruit_platter", "seafood_feast"
        ])
        XCTAssertEqual(ItemCatalog.foods.map(\.price), [3, 4, 8, 12, 25, 60])
        let seed = ItemCatalog.consumable(id: "seaweed_seed")!
        XCTAssertEqual(seed.satiety, 10)
        XCTAssertEqual(seed.mood, 0)
        let shrimp = ItemCatalog.consumable(id: "small_shrimp")!
        XCTAssertEqual(shrimp.satiety, 15)
        XCTAssertEqual(shrimp.mood, 1)
        let turtleFood = ItemCatalog.consumable(id: "turtle_food")!
        XCTAssertEqual(turtleFood.satiety, 40)
        XCTAssertEqual(turtleFood.mood, 3)
        let feast = ItemCatalog.consumable(id: "seafood_feast")!
        XCTAssertEqual(feast.satiety, 80)
        XCTAssertEqual(feast.mood, 15)
    }

    func testCleanerAndToyCatalogsMatchSpec() {
        XCTAssertEqual(ItemCatalog.cleaners.map(\.price), [6, 15, 40])
        XCTAssertEqual(ItemCatalog.cleaners.map(\.cleanliness), [30, 50, 100])
        XCTAssertEqual(ItemCatalog.cleaners[1].mood, 5)
        XCTAssertEqual(ItemCatalog.cleaners[2].mood, 10)
        XCTAssertEqual(ItemCatalog.toys.map(\.price), [10, 16, 20, 28, 40, 55])
        XCTAssertEqual(ItemCatalog.toys.map(\.mood), [35, 45, 50, 60, 70, 85])
        XCTAssertTrue(ItemCatalog.toys.allSatisfy { $0.kind == .toy })
    }

    func testDecorationCatalogMatchesSpec() {
        XCTAssertEqual(ItemCatalog.decorations.map(\.id), [
            "shell_wind_chime", "starfish_painting", "seaweed_pot", "coral_ornament",
            "warm_night_light", "starlight_projector"
        ])
        XCTAssertEqual(ItemCatalog.decorations.map(\.price), [30, 50, 40, 80, 60, 100])
        XCTAssertEqual(ItemCatalog.decorations.map(\.categoryName), ["挂饰", "挂饰", "摆件", "摆件", "氛围", "氛围"])
        XCTAssertEqual(ItemCatalog.ownedDecorations(in: ["coral_ornament", "shell_wind_chime"]).map(\.id),
                       ["shell_wind_chime", "coral_ornament"])
    }

    func testConsumablesLookup() {
        XCTAssertEqual(ItemCatalog.allConsumables.count, 15)
        XCTAssertEqual(ItemCatalog.consumable(id: "soap")?.kind, .cleaner)
        XCTAssertEqual(ItemCatalog.consumable(id: "frisbee")?.mood, 45)
        XCTAssertNil(ItemCatalog.consumable(id: "shell_wind_chime"))
        XCTAssertNil(ItemCatalog.decoration(id: "seaweed"))
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests`

Expected: 编译失败 `cannot find 'GameState' in scope` / `cannot find 'ItemCatalog' in scope`。

- [ ] **Step 3: 实现 GameState.swift**

```swift
import Foundation

enum ActivityState: String, Codable, Equatable {
    case idle, sleeping, working, studying, adventuring
}

struct PetStats: Codable, Equatable {
    var satiety: Double
    var cleanliness: Double
    var mood: Double
    var energy: Double
    var health: Double

    init(
        satiety: Double = 80,
        cleanliness: Double = 80,
        mood: Double = 80,
        energy: Double = 80,
        health: Double = 100
    ) {
        self.satiety = satiety
        self.cleanliness = cleanliness
        self.mood = mood
        self.energy = energy
        self.health = health
    }

    enum CodingKeys: String, CodingKey {
        case satiety, cleanliness, mood, energy, health
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        satiety = min(100, max(0, try container.decodeIfPresent(Double.self, forKey: .satiety) ?? 80))
        cleanliness = min(100, max(0, try container.decodeIfPresent(Double.self, forKey: .cleanliness) ?? 80))
        mood = min(100, max(0, try container.decodeIfPresent(Double.self, forKey: .mood) ?? 80))
        energy = min(100, max(0, try container.decodeIfPresent(Double.self, forKey: .energy) ?? 80))
        health = min(100, max(0, try container.decodeIfPresent(Double.self, forKey: .health) ?? 100))
    }
}

struct GameState: Codable, Equatable {
    var schemaVersion: Int
    var createdAt: Date
    var lastUpdatedAt: Date
    var petName: String
    var stats: PetStats
    var activity: ActivityState
    var activityID: String?
    var activityEndAt: Date?
    var currency: Int
    var inventory: [String: Int]
    var ownedDecorations: [String]
    var growthXp: Int

    enum CodingKeys: String, CodingKey {
        case schemaVersion, createdAt, lastUpdatedAt, petName, stats
        case activity, activityID, activityEndAt, currency, inventory
        case ownedDecorations, growthXp
    }

    init(createdAt: Date, petName: String) {
        self.schemaVersion = 1
        self.createdAt = createdAt
        self.lastUpdatedAt = createdAt
        self.petName = petName
        self.stats = PetStats()
        self.activity = .idle
        self.activityID = nil
        self.activityEndAt = nil
        self.currency = 100
        self.inventory = [:]
        self.ownedDecorations = []
        self.growthXp = 0
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        let created = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        createdAt = created
        lastUpdatedAt = try container.decodeIfPresent(Date.self, forKey: .lastUpdatedAt) ?? created
        petName = try container.decodeIfPresent(String.self, forKey: .petName) ?? "小龟"
        stats = try container.decodeIfPresent(PetStats.self, forKey: .stats) ?? PetStats()
        activity = try container.decodeIfPresent(ActivityState.self, forKey: .activity) ?? .idle
        activityID = try container.decodeIfPresent(String.self, forKey: .activityID)
        activityEndAt = try container.decodeIfPresent(Date.self, forKey: .activityEndAt)
        currency = max(0, try container.decodeIfPresent(Int.self, forKey: .currency) ?? 100)
        let rawInventory = try container.decodeIfPresent([String: Int].self, forKey: .inventory) ?? [:]
        inventory = rawInventory.filter { $0.value > 0 }
        ownedDecorations = try container.decodeIfPresent([String].self, forKey: .ownedDecorations) ?? []
        growthXp = max(0, try container.decodeIfPresent(Int.self, forKey: .growthXp) ?? 0)
    }
}
```

- [ ] **Step 4: 实现 ItemCatalog.swift**

```swift
import Foundation

enum ItemKind: String, Codable, Equatable {
    case food, cleaner, toy
}

struct ConsumableItem: Identifiable, Equatable {
    let id: String
    let name: String
    let price: Int
    let kind: ItemKind
    let categoryName: String
    var satiety: Double = 0
    var cleanliness: Double = 0
    var mood: Double = 0

    var effectText: String {
        var parts: [String] = []
        if satiety > 0 { parts.append("饱食 +\(Int(satiety))") }
        if cleanliness > 0 { parts.append("清洁 +\(Int(cleanliness))") }
        if mood > 0 { parts.append("心情 +\(Int(mood))") }
        return parts.joined(separator: "、")
    }
}

struct DecorationItem: Identifiable, Equatable {
    let id: String
    let name: String
    let price: Int
    let categoryName: String
    let symbolName: String
}

enum ItemCatalog {
    static let foods: [ConsumableItem] = [
        .init(id: "seaweed_seed", name: "海草种子", price: 3, kind: .food, categoryName: "零食", satiety: 10),
        .init(id: "small_shrimp", name: "小虾米", price: 4, kind: .food, categoryName: "零食", satiety: 15, mood: 1),
        .init(id: "seaweed", name: "海草", price: 8, kind: .food, categoryName: "食物", satiety: 30),
        .init(id: "turtle_food", name: "龟粮", price: 12, kind: .food, categoryName: "食物", satiety: 40, mood: 3),
        .init(id: "fruit_platter", name: "水果拼盘", price: 25, kind: .food, categoryName: "大餐", satiety: 50, mood: 8),
        .init(id: "seafood_feast", name: "海鲜大餐", price: 60, kind: .food, categoryName: "大餐", satiety: 80, mood: 15)
    ]

    static let cleaners: [ConsumableItem] = [
        .init(id: "soap", name: "普通香皂", price: 6, kind: .cleaner, categoryName: "清洁用品", cleanliness: 30),
        .init(id: "bubble_bath", name: "泡泡浴液", price: 15, kind: .cleaner, categoryName: "清洁用品", cleanliness: 50, mood: 5),
        .init(id: "spa_package", name: "SPA 套餐", price: 40, kind: .cleaner, categoryName: "清洁用品", cleanliness: 100, mood: 10)
    ]

    static let toys: [ConsumableItem] = [
        .init(id: "ball", name: "皮球", price: 10, kind: .toy, categoryName: "运动玩具", mood: 35),
        .init(id: "frisbee", name: "飞盘", price: 16, kind: .toy, categoryName: "运动玩具", mood: 45),
        .init(id: "blocks", name: "积木", price: 20, kind: .toy, categoryName: "益智玩具", mood: 50),
        .init(id: "puzzle", name: "拼图", price: 28, kind: .toy, categoryName: "益智玩具", mood: 60),
        .init(id: "rc_sailboat", name: "遥控帆船", price: 40, kind: .toy, categoryName: "模型玩具", mood: 70),
        .init(id: "rc_submarine", name: "遥控潜水艇", price: 55, kind: .toy, categoryName: "模型玩具", mood: 85)
    ]

    static let decorations: [DecorationItem] = [
        .init(id: "shell_wind_chime", name: "贝壳风铃", price: 30, categoryName: "挂饰", symbolName: "bell.fill"),
        .init(id: "starfish_painting", name: "海星挂画", price: 50, categoryName: "挂饰", symbolName: "star.fill"),
        .init(id: "seaweed_pot", name: "海草盆栽", price: 40, categoryName: "摆件", symbolName: "leaf.fill"),
        .init(id: "coral_ornament", name: "珊瑚摆件", price: 80, categoryName: "摆件", symbolName: "crown.fill"),
        .init(id: "warm_night_light", name: "暖光小夜灯", price: 60, categoryName: "氛围", symbolName: "lightbulb.fill"),
        .init(id: "starlight_projector", name: "星空投影灯", price: 100, categoryName: "氛围", symbolName: "sparkles")
    ]

    static let allConsumables: [ConsumableItem] = foods + cleaners + toys

    static func consumable(id: String) -> ConsumableItem? {
        allConsumables.first { $0.id == id }
    }

    static func decoration(id: String) -> DecorationItem? {
        decorations.first { $0.id == id }
    }

    static func ownedDecorations(in order: [String]) -> [DecorationItem] {
        decorations.filter { order.contains($0.id) }
    }
}
```

- [ ] **Step 5: 跑测试确认通过**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests`

Expected: `GameStateTests` 3 个用例与 `ItemCatalogTests` 4 个用例全部 PASS（加上模板 `VirtualPetTests` 用例），`** TEST SUCCEEDED **`。

- [ ] **Step 6: Commit（需先获用户同意提交）**

```bash
git add VirtualPet/VirtualPet/Domain/GameState.swift VirtualPet/VirtualPet/Domain/ItemCatalog.swift VirtualPet/VirtualPetTests/GameStateTests.swift VirtualPet/VirtualPetTests/ItemCatalogTests.swift
git commit -m "feat(domain): 添加游戏状态模型与 M1 商品目录"
```

---

### Task 2: 时间推进、睡眠与离线结算规则

**Files:**
- Create: `VirtualPet/VirtualPet/Domain/GameRules+Time.swift`
- Create: `VirtualPet/VirtualPetTests/GameRulesTimeTests.swift`

- [ ] **Step 1: 写失败测试**

```swift
import XCTest
@testable import VirtualPet

final class GameRulesTimeTests: XCTestCase {
    private func makeState() -> GameState {
        GameState(createdAt: Date(timeIntervalSince1970: 1_800_000_000), petName: "小龟")
    }

    func testAwakeDecayOneHour() {
        var state = makeState()
        GameRules.advance(&state, by: 3600, floor: 0)
        XCTAssertEqual(state.stats.satiety, 76, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 77, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 77, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 76, accuracy: 0.0001)
    }

    func testLowSatietyAndCleanlinessAddMoodPenalty() {
        var state = makeState()
        state.stats.satiety = 18
        state.stats.cleanliness = 12
        state.stats.mood = 80
        GameRules.advance(&state, by: 3600, floor: 0)
        XCTAssertEqual(state.stats.satiety, 14, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 9, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 73, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 76, accuracy: 0.0001)
    }

    func testOfflineFloorOnlyStopsDecayAndNeverRaisesStats() {
        var state = makeState()
        state.stats.satiety = 5
        state.stats.cleanliness = 12
        state.stats.mood = 80
        state.stats.energy = 80
        GameRules.advance(&state, by: 3600, floor: 10)
        XCTAssertEqual(state.stats.satiety, 5, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 10, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 73, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 76, accuracy: 0.0001)
    }

    func testSleepingAddsEnergyNoMoodDecayAndAutoWakesWithGrowth() {
        var state = makeState()
        state.activity = .sleeping
        state.stats.energy = 90
        state.stats.satiety = 80
        state.stats.cleanliness = 80
        state.stats.mood = 80
        state.growthXp = 0
        GameRules.advance(&state, by: 7200, floor: 0)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertEqual(state.growthXp, 3)
        XCTAssertEqual(state.stats.energy, 94, accuracy: 0.0001)
        XCTAssertEqual(state.stats.satiety, 73, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 74.75, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 75.5, accuracy: 0.0001)
    }

    func testOfflineIntervalCapsAtSevenDaysAndHandlesRollback() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(GameRules.offlineInterval(from: start, to: start.addingTimeInterval(3600)), 3600)
        XCTAssertEqual(GameRules.offlineInterval(from: start, to: start.addingTimeInterval(8 * 86400)), 7 * 86400)
        XCTAssertEqual(GameRules.offlineInterval(from: start, to: start.addingTimeInterval(-60)), 0)
    }

    func testSettleOfflineAppliesFloorAndResetsTimestamp() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        var state = GameState(createdAt: start, petName: "小龟")
        state.lastUpdatedAt = start
        state.stats.satiety = 12
        let now = start.addingTimeInterval(3600)
        GameRules.settleOffline(&state, at: now)
        XCTAssertEqual(state.stats.satiety, 10, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 77, accuracy: 0.0001)
        XCTAssertEqual(state.lastUpdatedAt, now)
    }

    func testSettleOfflineOnClockRollbackDoesNotDecay() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        var state = GameState(createdAt: start, petName: "小龟")
        state.lastUpdatedAt = start.addingTimeInterval(3600)
        let earlier = start
        GameRules.settleOffline(&state, at: earlier)
        XCTAssertEqual(state.stats, PetStats())
        XCTAssertEqual(state.lastUpdatedAt, earlier)
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/GameRulesTimeTests`

Expected: 编译失败 `cannot find 'GameRules' in scope`。

- [ ] **Step 3: 实现 GameRules+Time.swift**

```swift
import Foundation

enum GameRules {}

extension GameRules {
    static let maxOfflineInterval: TimeInterval = 7 * 24 * 60 * 60

    static func offlineInterval(from start: Date, to end: Date) -> TimeInterval {
        min(max(0, end.timeIntervalSince(start)), maxOfflineInterval)
    }

    static func advance(_ state: inout GameState, by seconds: TimeInterval, floor: Double) {
        guard seconds > 0 else { return }
        var remaining = seconds
        var iterations = 0
        while remaining > 0.000001 && iterations < 10_000 {
            iterations += 1
            if state.activity == .sleeping {
                if state.stats.energy >= 100 {
                    wakeFromSleep(&state)
                    continue
                }
                let hoursToFull = (100 - state.stats.energy) / 20
                let stepSeconds = min(remaining, hoursToFull * 3600)
                let hours = stepSeconds / 3600
                state.stats.satiety = decayed(state.stats.satiety, rate: 2, hours: hours, floor: floor)
                state.stats.cleanliness = decayed(state.stats.cleanliness, rate: 1.5, hours: hours, floor: floor)
                state.stats.energy = min(100, state.stats.energy + 20 * hours)
                remaining -= stepSeconds
                if state.stats.energy >= 99.999999 {
                    state.stats.energy = 100
                    wakeFromSleep(&state)
                }
                continue
            }
            guard state.activity == .idle else { return }
            let consumed = advanceIdleStep(&state.stats, maxHours: remaining / 3600, floor: floor)
            guard consumed > 0 else { return }
            remaining -= consumed * 3600
        }
    }

    static func settleOffline(_ state: inout GameState, at now: Date) {
        guard now >= state.lastUpdatedAt else {
            state.lastUpdatedAt = now
            return
        }
        let elapsed = offlineInterval(from: state.lastUpdatedAt, to: now)
        advance(&state, by: elapsed, floor: 10)
        state.lastUpdatedAt = now
    }

    private static func advanceIdleStep(_ stats: inout PetStats, maxHours: Double, floor: Double) -> Double {
        let satiety = stats.satiety
        let cleanliness = stats.cleanliness
        let mood = stats.mood
        let energy = stats.energy
        let moodRate = 3.0 + (satiety <= 20 ? 2.0 : 0) + (cleanliness <= 20 ? 2.0 : 0)
        var step = maxHours
        if satiety > 20 { step = min(step, (satiety - 20) / 4) }
        if cleanliness > 20 { step = min(step, (cleanliness - 20) / 3) }
        if satiety > floor { step = min(step, (satiety - floor) / 4) }
        if cleanliness > floor { step = min(step, (cleanliness - floor) / 3) }
        if energy > floor { step = min(step, (energy - floor) / 4) }
        if mood > floor { step = min(step, (mood - floor) / moodRate) }
        if step <= 0.000000000001 {
            return maxHours
        }
        stats.satiety = decayed(satiety, rate: 4, hours: step, floor: floor)
        stats.cleanliness = decayed(cleanliness, rate: 3, hours: step, floor: floor)
        stats.energy = decayed(energy, rate: 4, hours: step, floor: floor)
        stats.mood = decayed(mood, rate: moodRate, hours: step, floor: floor)
        return step
    }

    private static func decayed(_ value: Double, rate: Double, hours: Double, floor: Double) -> Double {
        let lowerBound = min(value, floor)
        return max(lowerBound, value - rate * hours)
    }

    private static func wakeFromSleep(_ state: inout GameState) {
        state.activity = .idle
        state.growthXp += 3
    }
}
```

- [ ] **Step 4: 跑测试确认通过**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/GameRulesTimeTests`

Expected: 7 个用例全部 PASS，`** TEST SUCCEEDED **`。

- [ ] **Step 5: Commit（需先获用户同意提交）**

```bash
git add VirtualPet/VirtualPet/Domain/GameRules+Time.swift VirtualPet/VirtualPetTests/GameRulesTimeTests.swift
git commit -m "feat(domain): 实现四维时间衰减、睡眠与离线结算规则"
```

---

### Task 3: 照料动作、购买与取名规则

**Files:**
- Create: `VirtualPet/VirtualPet/Domain/GameRules+Actions.swift`
- Create: `VirtualPet/VirtualPetTests/GameRulesActionsTests.swift`

- [ ] **Step 1: 写失败测试**

```swift
import XCTest
@testable import VirtualPet

final class GameRulesActionsTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeState() -> GameState {
        GameState(createdAt: now, petName: "小龟")
    }

    func testValidateNameAndMakeInitialState() {
        XCTAssertEqual(GameRules.validateName("  团团 \n"), "团团")
        XCTAssertNil(GameRules.validateName("   "))
        XCTAssertNil(GameRules.makeInitialState(name: " \n ", now: now))
        let state = GameRules.makeInitialState(name: " 团团 ", now: now)
        XCTAssertEqual(state?.petName, "团团")
        XCTAssertEqual(state?.currency, 100)
        XCTAssertEqual(state?.createdAt, now)
        XCTAssertEqual(state?.lastUpdatedAt, now)
        XCTAssertEqual(state?.stats, PetStats())
        XCTAssertEqual(state?.activity, .idle)
        XCTAssertEqual(state?.growthXp, 0)
    }

    func testGreetingConditionsAndEffects() {
        var state = makeState()
        state.stats.mood = 94
        XCTAssertTrue(GameRules.canGreet(state))
        XCTAssertNil(GameRules.greet(&state))
        XCTAssertEqual(state.stats.mood, 99)
        XCTAssertEqual(state.growthXp, 2)

        state.stats.mood = 95
        XCTAssertFalse(GameRules.canGreet(state))
        XCTAssertEqual(GameRules.greet(&state), .conditionNotMet)
        XCTAssertEqual(state.growthXp, 2)

        state.activity = .sleeping
        state.stats.mood = 50
        XCTAssertEqual(GameRules.greet(&state), .conditionNotMet)
    }

    func testFeedConsumesItemAndCapsStats() {
        var state = makeState()
        state.inventory["turtle_food"] = 1
        state.stats.satiety = 90
        state.stats.mood = 99
        XCTAssertTrue(GameRules.canFeed(state))
        XCTAssertNil(GameRules.feed(&state, itemID: "turtle_food"))
        XCTAssertEqual(state.stats.satiety, 100)
        XCTAssertEqual(state.stats.mood, 100)
        XCTAssertEqual(state.growthXp, 10)
        XCTAssertNil(state.inventory["turtle_food"])

        XCTAssertEqual(GameRules.feed(&state, itemID: "turtle_food"), .conditionNotMet)
        state.stats.satiety = 50
        XCTAssertEqual(GameRules.feed(&state, itemID: "turtle_food"), .itemMissing)
        state.inventory["soap"] = 1
        XCTAssertEqual(GameRules.feed(&state, itemID: "soap"), .unknownItem)
        state.stats.satiety = 95
        state.inventory["seaweed"] = 1
        XCTAssertEqual(GameRules.feed(&state, itemID: "seaweed"), .conditionNotMet)
    }

    func testBathAndPlayConditionsAndEffects() {
        var state = makeState()
        state.inventory["bubble_bath"] = 1
        state.stats.cleanliness = 60
        state.stats.mood = 50
        XCTAssertNil(GameRules.bath(&state, itemID: "bubble_bath"))
        XCTAssertEqual(state.stats.cleanliness, 100)
        XCTAssertEqual(state.stats.mood, 55)
        XCTAssertEqual(state.growthXp, 10)
        XCTAssertNil(state.inventory["bubble_bath"])
        state.stats.cleanliness = 95
        XCTAssertFalse(GameRules.canBath(state))

        state = makeState()
        state.inventory["ball"] = 1
        state.stats.energy = 14
        XCTAssertFalse(GameRules.canPlay(state))
        XCTAssertEqual(GameRules.play(&state, itemID: "ball"), .conditionNotMet)
        state.stats.energy = 15
        state.stats.mood = 50
        XCTAssertNil(GameRules.play(&state, itemID: "ball"))
        XCTAssertEqual(state.stats.energy, 0)
        XCTAssertEqual(state.stats.mood, 85)
        XCTAssertEqual(state.growthXp, 5)
        XCTAssertNil(state.inventory["ball"])
    }

    func testSleepAndWakeRules() {
        var state = makeState()
        XCTAssertTrue(GameRules.canSleep(state))
        XCTAssertNil(GameRules.sleep(&state))
        XCTAssertEqual(state.activity, .sleeping)
        XCTAssertEqual(state.growthXp, 0)
        XCTAssertFalse(GameRules.canGreet(state))
        XCTAssertEqual(GameRules.sleep(&state), .conditionNotMet)
        XCTAssertTrue(GameRules.canWake(state))
        XCTAssertNil(GameRules.wake(&state))
        XCTAssertEqual(state.activity, .idle)
        XCTAssertEqual(state.growthXp, 3)
        XCTAssertEqual(GameRules.wake(&state), .conditionNotMet)

        state.stats.energy = 100
        XCTAssertFalse(GameRules.canSleep(state))
        XCTAssertEqual(GameRules.sleep(&state), .conditionNotMet)
    }

    func testPurchaseConsumableAndDecoration() {
        var state = makeState()
        XCTAssertNil(GameRules.purchaseConsumable(&state, itemID: "seaweed_seed"))
        XCTAssertEqual(state.currency, 97)
        XCTAssertEqual(state.inventory["seaweed_seed"], 1)
        XCTAssertNil(GameRules.purchaseConsumable(&state, itemID: "seaweed_seed"))
        XCTAssertEqual(state.inventory["seaweed_seed"], 2)
        XCTAssertEqual(state.currency, 94)

        state.currency = 2
        XCTAssertEqual(GameRules.purchaseConsumable(&state, itemID: "seaweed_seed"), .insufficientShells)
        XCTAssertEqual(state.currency, 2)
        XCTAssertEqual(GameRules.purchaseConsumable(&state, itemID: "unknown"), .unknownItem)

        state.currency = 100
        XCTAssertNil(GameRules.purchaseDecoration(&state, itemID: "shell_wind_chime"))
        XCTAssertEqual(state.currency, 70)
        XCTAssertEqual(state.ownedDecorations, ["shell_wind_chime"])
        XCTAssertEqual(GameRules.purchaseDecoration(&state, itemID: "shell_wind_chime"), .alreadyOwned)
        XCTAssertEqual(state.currency, 70)
        XCTAssertEqual(state.ownedDecorations, ["shell_wind_chime"])
        XCTAssertEqual(GameRules.purchaseDecoration(&state, itemID: "unknown"), .unknownItem)
        state.currency = 10
        XCTAssertEqual(GameRules.purchaseDecoration(&state, itemID: "starfish_painting"), .insufficientShells)
        XCTAssertEqual(state.currency, 10)
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/GameRulesActionsTests`

Expected: 编译失败 `cannot find 'GameRules' in scope` 或 `value of type 'GameRules.Type' has no member ...`。

- [ ] **Step 3: 实现 GameRules+Actions.swift**

```swift
import Foundation

enum GameRuleError: Error, Equatable {
    case invalidName
    case notIdle
    case conditionNotMet
    case itemMissing
    case insufficientShells
    case alreadyOwned
    case unknownItem
}

extension GameRules {
    static func validateName(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    static func makeInitialState(name raw: String, now: Date) -> GameState? {
        guard let name = validateName(raw) else { return nil }
        return GameState(createdAt: now, petName: name)
    }

    static func canGreet(_ state: GameState) -> Bool {
        state.activity == .idle && state.stats.mood < 95
    }

    static func greet(_ state: inout GameState) -> GameRuleError? {
        guard canGreet(state) else { return .conditionNotMet }
        state.stats.mood = min(100, state.stats.mood + 5)
        state.growthXp += 2
        return nil
    }

    static func canFeed(_ state: GameState) -> Bool {
        state.activity == .idle && state.stats.satiety < 95
    }

    static func feed(_ state: inout GameState, itemID: String) -> GameRuleError? {
        guard canFeed(state) else { return .conditionNotMet }
        guard let item = ItemCatalog.consumable(id: itemID), item.kind == .food else { return .unknownItem }
        guard (state.inventory[itemID] ?? 0) > 0 else { return .itemMissing }
        consume(&state.inventory, id: itemID)
        state.stats.satiety = min(100, state.stats.satiety + item.satiety)
        state.stats.mood = min(100, state.stats.mood + item.mood)
        state.growthXp += 10
        return nil
    }

    static func canBath(_ state: GameState) -> Bool {
        state.activity == .idle && state.stats.cleanliness < 95
    }

    static func bath(_ state: inout GameState, itemID: String) -> GameRuleError? {
        guard canBath(state) else { return .conditionNotMet }
        guard let item = ItemCatalog.consumable(id: itemID), item.kind == .cleaner else { return .unknownItem }
        guard (state.inventory[itemID] ?? 0) > 0 else { return .itemMissing }
        consume(&state.inventory, id: itemID)
        state.stats.cleanliness = min(100, state.stats.cleanliness + item.cleanliness)
        state.stats.mood = min(100, state.stats.mood + item.mood)
        state.growthXp += 10
        return nil
    }

    static func canPlay(_ state: GameState) -> Bool {
        state.activity == .idle && state.stats.energy >= 15
    }

    static func play(_ state: inout GameState, itemID: String) -> GameRuleError? {
        guard canPlay(state) else { return .conditionNotMet }
        guard let item = ItemCatalog.consumable(id: itemID), item.kind == .toy else { return .unknownItem }
        guard (state.inventory[itemID] ?? 0) > 0 else { return .itemMissing }
        consume(&state.inventory, id: itemID)
        state.stats.mood = min(100, state.stats.mood + item.mood)
        state.stats.energy = max(0, state.stats.energy - 15)
        state.growthXp += 5
        return nil
    }

    static func canSleep(_ state: GameState) -> Bool {
        state.activity == .idle && state.stats.energy < 100
    }

    static func sleep(_ state: inout GameState) -> GameRuleError? {
        guard canSleep(state) else { return .conditionNotMet }
        state.activity = .sleeping
        return nil
    }

    static func canWake(_ state: GameState) -> Bool {
        state.activity == .sleeping
    }

    static func wake(_ state: inout GameState) -> GameRuleError? {
        guard canWake(state) else { return .conditionNotMet }
        state.activity = .idle
        state.growthXp += 3
        return nil
    }

    static func purchaseConsumable(_ state: inout GameState, itemID: String) -> GameRuleError? {
        guard let item = ItemCatalog.consumable(id: itemID) else { return .unknownItem }
        guard state.currency >= item.price else { return .insufficientShells }
        state.currency -= item.price
        state.inventory[item.id, default: 0] += 1
        return nil
    }

    static func purchaseDecoration(_ state: inout GameState, itemID: String) -> GameRuleError? {
        guard let item = ItemCatalog.decoration(id: itemID) else { return .unknownItem }
        guard !state.ownedDecorations.contains(itemID) else { return .alreadyOwned }
        guard state.currency >= item.price else { return .insufficientShells }
        state.currency -= item.price
        state.ownedDecorations.append(item.id)
        return nil
    }

    private static func consume(_ inventory: inout [String: Int], id: String) {
        let remaining = (inventory[id] ?? 0) - 1
        if remaining > 0 {
            inventory[id] = remaining
        } else {
            inventory[id] = nil
        }
    }
}
```

- [ ] **Step 4: 跑测试确认通过**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/GameRulesActionsTests`

Expected: 6 个用例全部 PASS，`** TEST SUCCEEDED **`。

- [ ] **Step 5: Commit（需先获用户同意提交）**

```bash
git add VirtualPet/VirtualPet/Domain/GameRules+Actions.swift VirtualPet/VirtualPetTests/GameRulesActionsTests.swift
git commit -m "feat(domain): 实现照料动作、购买与取名规则"
```

---

### Task 4: 时钟与本地 JSON 存档仓库

**Files:**
- Create: `VirtualPet/VirtualPet/Services/GameClock.swift`
- Create: `VirtualPet/VirtualPet/Services/SaveRepository.swift`
- Create: `VirtualPet/VirtualPetTests/SaveRepositoryTests.swift`

- [ ] **Step 1: 写失败测试**

```swift
import XCTest
@testable import VirtualPet

final class SaveRepositoryTests: XCTestCase {
    private var directory: URL!
    private var fileURL: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("VirtualPetTests-\(UUID().uuidString)", isDirectory: true)
        fileURL = directory.appendingPathComponent("save.json")
    }

    override func tearDownWithError() throws {
        if let directory {
            try? FileManager.default.removeItem(at: directory)
        }
    }

    func testLoadMissingFileReturnsEmpty() {
        let repo = JSONFileSaveRepository(fileURL: fileURL)
        XCTAssertEqual(repo.load(), .empty)
    }

    func testSaveCreatesDirectoryAndRoundTrips() throws {
        let repo = JSONFileSaveRepository(fileURL: fileURL)
        var state = GameState(createdAt: Date(timeIntervalSince1970: 100), petName: "团团")
        state.stats.energy = 55
        state.inventory["seaweed"] = 2
        state.ownedDecorations = ["shell_wind_chime"]
        try repo.save(state)
        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path))
        XCTAssertEqual(repo.load(), .loaded(state))
    }

    func testCorruptedFileIsBackedUpNotSilentlyDeleted() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let corrupt = Data("{ not valid json".utf8)
        try corrupt.write(to: fileURL)
        let repo = JSONFileSaveRepository(fileURL: fileURL)
        let result = repo.load()
        guard case .corrupted(let backupURL) = result else {
            return XCTFail("expected corrupted result, got \(result)")
        }
        XCTAssertNotNil(backupURL)
        XCTAssertEqual(try Data(contentsOf: backupURL!), corrupt)
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path))
    }

    func testUnsupportedVersionIsReadOnlyNotOverwritten() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let raw = Data("{\"schemaVersion\":2}".utf8)
        try raw.write(to: fileURL)
        let repo = JSONFileSaveRepository(fileURL: fileURL)
        XCTAssertEqual(repo.load(), .unsupportedVersion(2))
        XCTAssertEqual(try Data(contentsOf: fileURL), raw)
    }

    func testMissingFieldsAreFilledWithDefaults() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let raw = Data("{\"schemaVersion\":1,\"createdAt\":0,\"petName\":\"阿龟\"}".utf8)
        try raw.write(to: fileURL)
        let repo = JSONFileSaveRepository(fileURL: fileURL)
        guard case .loaded(let state) = repo.load() else {
            return XCTFail("expected loaded result")
        }
        XCTAssertEqual(state.petName, "阿龟")
        XCTAssertEqual(state.stats, PetStats())
        XCTAssertEqual(state.currency, 100)
        XCTAssertTrue(state.inventory.isEmpty)
        XCTAssertTrue(state.ownedDecorations.isEmpty)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertEqual(state.lastUpdatedAt, state.createdAt)
    }
}
```

同时创建 `VirtualPet/VirtualPetTests/TestSupport.swift`：

```swift
import Foundation
@testable import VirtualPet

final class TestClock: GameClock {
    var now: Date
    init(_ now: Date) {
        self.now = now
    }
}

final class InMemorySaveRepository: SaveRepository {
    var loadResult: SaveLoadResult
    private(set) var savedStates: [GameState] = []

    init(_ loadResult: SaveLoadResult = .empty) {
        self.loadResult = loadResult
    }

    func load() -> SaveLoadResult {
        loadResult
    }

    func save(_ state: GameState) throws {
        savedStates.append(state)
        loadResult = .loaded(state)
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/SaveRepositoryTests`

Expected: 编译失败 `cannot find 'JSONFileSaveRepository' in scope` / `cannot find type 'GameClock'`。

- [ ] **Step 3: 实现 GameClock.swift**

```swift
import Foundation

protocol GameClock {
    var now: Date { get }
}

struct SystemClock: GameClock {
    var now: Date { Date() }
}
```

- [ ] **Step 4: 实现 SaveRepository.swift**

```swift
import Foundation

enum SaveLoadResult: Equatable {
    case empty
    case loaded(GameState)
    case corrupted(backupURL: URL?)
    case unsupportedVersion(Int)
}

protocol SaveRepository {
    func load() -> SaveLoadResult
    func save(_ state: GameState) throws
}

struct JSONFileSaveRepository: SaveRepository {
    static let currentVersion = 1
    let fileURL: URL
    private let fileManager: FileManager

    init(fileURL: URL = JSONFileSaveRepository.defaultFileURL(), fileManager: FileManager = .default) {
        self.fileURL = fileURL
        self.fileManager = fileManager
    }

    static func defaultFileURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base
            .appendingPathComponent("VirtualPet", isDirectory: true)
            .appendingPathComponent("save.json")
    }

    func load() -> SaveLoadResult {
        guard fileManager.fileExists(atPath: fileURL.path) else { return .empty }
        do {
            let data = try Data(contentsOf: fileURL)
            let probe = try JSONDecoder().decode(VersionProbe.self, from: data)
            if let version = probe.schemaVersion, version > Self.currentVersion {
                return .unsupportedVersion(version)
            }
            let state = try JSONDecoder().decode(GameState.self, from: data)
            return .loaded(state)
        } catch {
            let backupURL = makeBackupURL()
            if let backupURL {
                try? fileManager.moveItem(at: fileURL, to: backupURL)
            }
            return .corrupted(backupURL: backupURL)
        }
    }

    func save(_ state: GameState) throws {
        try fileManager.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try JSONEncoder().encode(state)
        try data.write(to: fileURL, options: .atomic)
    }

    private func makeBackupURL() -> URL? {
        let stamp = Int(Date().timeIntervalSince1970 * 1000)
        return fileURL.deletingLastPathComponent()
            .appendingPathComponent("save.corrupt-\(stamp).json")
    }
}

private struct VersionProbe: Decodable {
    let schemaVersion: Int?
}
```

- [ ] **Step 5: 跑测试确认通过**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/SaveRepositoryTests`

Expected: 5 个用例全部 PASS，`** TEST SUCCEEDED **`。

- [ ] **Step 6: Commit（需先获用户同意提交）**

```bash
git add VirtualPet/VirtualPet/Services/GameClock.swift VirtualPet/VirtualPet/Services/SaveRepository.swift VirtualPet/VirtualPetTests/TestSupport.swift VirtualPet/VirtualPetTests/SaveRepositoryTests.swift
git commit -m "feat(services): 添加可注入时钟与本地 JSON 存档仓库"
```

---

### Task 5: GameStore 单一状态源

**Files:**
- Create: `VirtualPet/VirtualPet/Store/GameStore.swift`
- Create: `VirtualPet/VirtualPetTests/GameStoreTests.swift`

- [ ] **Step 1: 写失败测试**

```swift
import XCTest
@testable import VirtualPet

final class GameStoreTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    func testEmptyRepositoryStartsWithoutStateAndRequiresValidName() {
        let repo = InMemorySaveRepository(.empty)
        let store = GameStore(clock: TestClock(base), repository: repo)
        XCTAssertNil(store.state)
        XCTAssertFalse(store.completeOnboarding(name: "   "))
        XCTAssertNil(store.state)
        XCTAssertTrue(repo.savedStates.isEmpty)
        XCTAssertTrue(store.completeOnboarding(name: " 团团 "))
        XCTAssertEqual(store.state?.petName, "团团")
        XCTAssertEqual(store.state?.currency, 100)
        XCTAssertEqual(store.state?.lastUpdatedAt, base)
        XCTAssertEqual(repo.savedStates.last?.petName, "团团")
    }

    func testLoadAppliesOfflineSettlementAndPersists() {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.lastUpdatedAt = base
        let repo = InMemorySaveRepository(.loaded(saved))
        let clock = TestClock(base.addingTimeInterval(3600))
        let store = GameStore(clock: clock, repository: repo)
        XCTAssertEqual(store.state?.stats.satiety ?? 0, 76, accuracy: 0.0001)
        XCTAssertEqual(store.state?.stats.mood ?? 0, 77, accuracy: 0.0001)
        XCTAssertEqual(store.state?.lastUpdatedAt, clock.now)
        XCTAssertEqual(repo.savedStates.last?.lastUpdatedAt, clock.now)
    }

    func testTickAdvancesOnlineWithoutFloorAndPersists() {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.lastUpdatedAt = base
        saved.stats.satiety = 5
        let repo = InMemorySaveRepository(.loaded(saved))
        let clock = TestClock(base)
        let store = GameStore(clock: clock, repository: repo)
        clock.now = base.addingTimeInterval(3600)
        store.tick()
        XCTAssertEqual(store.state?.stats.satiety ?? 0, 1, accuracy: 0.0001)
        XCTAssertEqual(store.state?.lastUpdatedAt, clock.now)
        XCTAssertEqual(repo.savedStates.last?.lastUpdatedAt, clock.now)
    }

    func testClockRollbackOnTickResetsTimestampWithoutDecay() {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.lastUpdatedAt = base.addingTimeInterval(3600)
        let repo = InMemorySaveRepository(.loaded(saved))
        let clockEarlier = TestClock(base)
        let store = GameStore(clock: clockEarlier, repository: repo)
        // 首次加载时 now < lastUpdatedAt，触发回退保护：不衰减并重置时间
        XCTAssertEqual(store.state?.stats, PetStats())
        XCTAssertEqual(store.state?.lastUpdatedAt, base)
        clockEarlier.now = base.addingTimeInterval(-10)
        store.tick()
        XCTAssertEqual(store.state?.stats, PetStats())
        XCTAssertEqual(store.state?.lastUpdatedAt, base.addingTimeInterval(-10))
    }

    func testForegroundUsesOfflineFloorWhileTickUsesOnlineRules() {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.lastUpdatedAt = base
        saved.stats.satiety = 12
        let repo = InMemorySaveRepository(.loaded(saved))
        let clock = TestClock(base)
        let store = GameStore(clock: clock, repository: repo)
        clock.now = base.addingTimeInterval(3600)
        store.handleForeground()
        XCTAssertEqual(store.state?.stats.satiety ?? 0, 10, accuracy: 0.0001)
        XCTAssertEqual(store.state?.lastUpdatedAt, clock.now)
        XCTAssertEqual(repo.savedStates.last?.stats.satiety ?? 0, 10, accuracy: 0.0001)
    }

    func testCareAndPurchaseIntentsFlowThroughRules() {
        let repo = InMemorySaveRepository(.empty)
        let clock = TestClock(base)
        let store = GameStore(clock: clock, repository: repo)
        XCTAssertTrue(store.completeOnboarding(name: "小龟"))
        XCTAssertTrue(store.buyConsumable(itemID: "soap"))
        XCTAssertEqual(store.state?.currency, 94)
        XCTAssertTrue(store.bath(itemID: "soap"))
        XCTAssertEqual(store.state?.stats.cleanliness, 100)
        XCTAssertEqual(store.state?.growthXp, 10)
        XCTAssertFalse(store.bath(itemID: "soap"))
        XCTAssertEqual(store.state?.growthXp, 10)

        XCTAssertTrue(store.greet())
        XCTAssertEqual(store.state?.growthXp, 12)
        XCTAssertTrue(store.buyDecoration(itemID: "shell_wind_chime"))
        XCTAssertFalse(store.buyDecoration(itemID: "shell_wind_chime"))
        XCTAssertEqual(store.state?.ownedDecorations, ["shell_wind_chime"])
        XCTAssertTrue(store.sleep())
        XCTAssertEqual(store.state?.activity, .sleeping)
        XCTAssertFalse(store.greet())
        XCTAssertTrue(store.wake())
        XCTAssertEqual(store.state?.growthXp, 15)
    }

    func testCorruptedAndUnsupportedSaveHandling() {
        let corruptedRepo = InMemorySaveRepository(.corrupted(backupURL: nil))
        let corruptedStore = GameStore(clock: TestClock(base), repository: corruptedRepo)
        XCTAssertNil(corruptedStore.state)
        XCTAssertFalse(corruptedStore.isBlocked)
        XCTAssertNotNil(corruptedStore.notice)
        corruptedStore.clearNotice()
        XCTAssertNil(corruptedStore.notice)

        let blockedRepo = InMemorySaveRepository(.unsupportedVersion(2))
        let blockedStore = GameStore(clock: TestClock(base), repository: blockedRepo)
        XCTAssertNil(blockedStore.state)
        XCTAssertTrue(blockedStore.isBlocked)
        XCTAssertFalse(blockedStore.completeOnboarding(name: "小龟"))
        XCTAssertNil(blockedStore.state)
        XCTAssertTrue(blockedRepo.savedStates.isEmpty)
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/GameStoreTests`

Expected: 编译失败 `cannot find 'GameStore' in scope`。

- [ ] **Step 3: 实现 GameStore.swift**

```swift
import Foundation
import Observation

@Observable
final class GameStore {
    private(set) var state: GameState?
    private(set) var isBlocked = false
    var notice: String?

    private let clock: GameClock
    private let repository: SaveRepository

    init(clock: GameClock = SystemClock(), repository: SaveRepository = JSONFileSaveRepository()) {
        self.clock = clock
        self.repository = repository
        loadInitial()
    }

    var canGreet: Bool { state.map { GameRules.canGreet($0) } ?? false }
    var canFeed: Bool { state.map { GameRules.canFeed($0) } ?? false }
    var canBath: Bool { state.map { GameRules.canBath($0) } ?? false }
    var canPlay: Bool { state.map { GameRules.canPlay($0) } ?? false }
    var canSleep: Bool { state.map { GameRules.canSleep($0) } ?? false }
    var canWake: Bool { state.map { GameRules.canWake($0) } ?? false }

    @discardableResult
    func completeOnboarding(name: String) -> Bool {
        guard !isBlocked else { return false }
        guard let initial = GameRules.makeInitialState(name: name, now: clock.now) else { return false }
        state = initial
        persist()
        return true
    }

    func tick() {
        guard var current = state else { return }
        let now = clock.now
        let delta = now.timeIntervalSince(current.lastUpdatedAt)
        if delta < 0 {
            current.lastUpdatedAt = now
            state = current
            persist()
            return
        }
        guard delta > 0 else { return }
        GameRules.advance(&current, by: delta, floor: 0)
        current.lastUpdatedAt = now
        state = current
        persist()
    }

    func handleForeground() {
        guard var current = state else { return }
        GameRules.settleOffline(&current, at: clock.now)
        state = current
        persist()
    }

    func saveNow() {
        persist()
    }

    func clearNotice() {
        notice = nil
    }

    @discardableResult
    func greet() -> Bool {
        mutate { GameRules.greet(&$0) }
    }

    @discardableResult
    func feed(itemID: String) -> Bool {
        mutate { GameRules.feed(&$0, itemID: itemID) }
    }

    @discardableResult
    func bath(itemID: String) -> Bool {
        mutate { GameRules.bath(&$0, itemID: itemID) }
    }

    @discardableResult
    func play(itemID: String) -> Bool {
        mutate { GameRules.play(&$0, itemID: itemID) }
    }

    @discardableResult
    func sleep() -> Bool {
        mutate { GameRules.sleep(&$0) }
    }

    @discardableResult
    func wake() -> Bool {
        mutate { GameRules.wake(&$0) }
    }

    @discardableResult
    func buyConsumable(itemID: String) -> Bool {
        mutate { GameRules.purchaseConsumable(&$0, itemID: itemID) }
    }

    @discardableResult
    func buyDecoration(itemID: String) -> Bool {
        mutate { GameRules.purchaseDecoration(&$0, itemID: itemID) }
    }

    private func loadInitial() {
        switch repository.load() {
        case .empty:
            state = nil
        case .loaded(var loaded):
            GameRules.settleOffline(&loaded, at: clock.now)
            state = loaded
            persist()
        case .corrupted:
            state = nil
            notice = "存档损坏，已重新开始"
        case .unsupportedVersion:
            state = nil
            isBlocked = true
            notice = "存档版本过高，无法读取"
        }
    }

    private func mutate(_ body: (inout GameState) -> GameRuleError?) -> Bool {
        guard var current = state else { return false }
        let now = clock.now
        let delta = now.timeIntervalSince(current.lastUpdatedAt)
        if delta > 0 {
            GameRules.advance(&current, by: delta, floor: 0)
            current.lastUpdatedAt = now
        } else if delta < 0 {
            current.lastUpdatedAt = now
        }
        let error = body(&current)
        state = current
        persist()
        return error == nil
    }

    private func persist() {
        guard let state, !isBlocked else { return }
        try? repository.save(state)
    }
}
```

- [ ] **Step 4: 跑测试确认通过**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/GameStoreTests`

Expected: 7 个用例全部 PASS，`** TEST SUCCEEDED **`。

- [ ] **Step 5: Commit（需先获用户同意提交）**

```bash
git add VirtualPet/VirtualPet/Store/GameStore.swift VirtualPet/VirtualPetTests/GameStoreTests.swift
git commit -m "feat(store): 添加 GameStore 单一状态源与意图入口"
```

---

### Task 6: App 入口、根视图与领养起名孵化页

**Files:**
- Modify: `VirtualPet/VirtualPet/VirtualPetApp.swift`
- Delete: `VirtualPet/VirtualPet/ContentView.swift`
- Create: `VirtualPet/VirtualPet/App/RootView.swift`
- Create: `VirtualPet/VirtualPet/Features/Onboarding/OnboardingView.swift`
- Create: `VirtualPet/VirtualPet/Support/PreviewSupport.swift`

- [ ] **Step 1: 修改 App 入口并删除模板 ContentView**

`VirtualPet/VirtualPet/VirtualPetApp.swift` 替换为：

```swift
import SwiftUI

@main
struct VirtualPetApp: App {
    @State private var store = GameStore()

    var body: some Scene {
        WindowGroup {
            RootView(store: store)
        }
    }
}
```

Run: `rm VirtualPet/VirtualPet/ContentView.swift`

- [ ] **Step 2: 实现 PreviewSupport.swift**

```swift
#if DEBUG
import Foundation

final class PreviewSaveRepository: SaveRepository {
    var result: SaveLoadResult
    init(_ result: SaveLoadResult = .empty) {
        self.result = result
    }
    func load() -> SaveLoadResult { result }
    func save(_ state: GameState) throws {}
}

extension GameStore {
    static func preview(state: GameState? = nil) -> GameStore {
        let now = Date()
        let base = state ?? GameState(createdAt: now, petName: "小龟")
        return GameStore(
            clock: SystemClock(),
            repository: PreviewSaveRepository(.loaded(base))
        )
    }
}
#endif
```

- [ ] **Step 3: 实现 OnboardingView.swift**

```swift
import SwiftUI

struct OnboardingView: View {
    let store: GameStore
    @State private var name = ""
    @State private var isHatching = false

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            if isHatching {
                EggHatchAnimation()
            } else {
                Ellipse()
                    .fill(Color(red: 0.96, green: 0.93, blue: 0.82))
                    .frame(width: 120, height: 150)
                    .overlay(Ellipse().stroke(Color.brown.opacity(0.25), lineWidth: 2))
                TextField("给宠物取名", text: $name)
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 280)
                    .submitLabel(.done)
                Button("确认") {
                    isHatching = true
                    Task {
                        try? await Task.sleep(for: .seconds(1.2))
                        if !store.completeOnboarding(name: name) {
                            isHatching = false
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
                .frame(minHeight: 44)
                .disabled(trimmedName.isEmpty)
            }
            Spacer()
        }
        .padding()
    }
}

private struct EggHatchAnimation: View {
    @State private var wobble = false

    var body: some View {
        VStack(spacing: 12) {
            Ellipse()
                .fill(Color(red: 0.96, green: 0.93, blue: 0.82))
                .frame(width: 120, height: 150)
                .overlay(Ellipse().stroke(Color.brown.opacity(0.25), lineWidth: 2))
                .rotationEffect(.degrees(wobble ? 8 : -8))
                .animation(.easeInOut(duration: 0.15).repeatCount(8, autoreverses: true), value: wobble)
                .onAppear { wobble = true }
            ProgressView()
        }
    }
}

#Preview {
    OnboardingView(store: .preview(state: nil))
}
```

- [ ] **Step 4: 实现 RootView.swift**

```swift
import SwiftUI

struct RootView: View {
    let store: GameStore
    @State private var selectedTab = 0
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if store.isBlocked {
                Text("存档版本过高，无法读取")
                    .font(.headline)
                    .padding()
            } else if store.state == nil {
                OnboardingView(store: store)
            } else {
                mainTabs
            }
        }
        .task {
            while !Task.isCancelled {
                store.tick()
                try? await Task.sleep(for: .seconds(1))
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                store.handleForeground()
            } else if newPhase == .background {
                store.saveNow()
            }
        }
        .alert(
            "提示",
            isPresented: Binding(
                get: { store.notice != nil },
                set: { if !$0 { store.clearNotice() } }
            )
        ) {
            Button("好", role: .cancel) { store.clearNotice() }
        } message: {
            Text(store.notice ?? "")
        }
    }

    private var mainTabs: some View {
        TabView(selection: $selectedTab) {
            Text("宠物")
                .tabItem { Label("宠物", systemImage: "pawprint.fill") }
                .tag(0)
            Text("商店")
                .tabItem { Label("商店", systemImage: "cart.fill") }
                .tag(1)
        }
    }
}

#Preview {
    RootView(store: .preview())
}
```

> 说明：本任务先用占位文本承载两个 Tab，Task 8/9 会替换为 `PetHomeView` 与 `ShopView`；不要在此处写业务逻辑。

- [ ] **Step 5: 验证编译**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build`

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 6: 验证单元测试仍通过**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests`

Expected: 全部已有用例 PASS，`** TEST SUCCEEDED **`。

- [ ] **Step 7: Commit（需先获用户同意提交）**

```bash
git add VirtualPet/VirtualPet/VirtualPetApp.swift VirtualPet/VirtualPet/App/RootView.swift VirtualPet/VirtualPet/Features/Onboarding/OnboardingView.swift VirtualPet/VirtualPet/Support/PreviewSupport.swift
git rm VirtualPet/VirtualPet/ContentView.swift
git commit -m "feat(app): 接入 GameStore 根视图与领养取名孵化流程"
```

---

### Task 7: SpriteKit 舞台场景与包装视图

**Files:**
- Create: `VirtualPet/VirtualPet/Features/Pet/PetStageScene.swift`
- Create: `VirtualPet/VirtualPet/Features/Pet/PetStageView.swift`

- [ ] **Step 1: 实现 PetStageScene.swift**

```swift
import SpriteKit

enum StageLoop: Equatable {
    case idle, sleep
}

enum StageAction: Equatable {
    case hello, eat, bath, play

    var animationPrefix: String {
        switch self {
        case .hello: return "turtle_hello"
        case .eat: return "turtle_eat"
        case .bath: return "turtle_bath"
        case .play: return "turtle_play"
        }
    }

    var timePerFrame: TimeInterval {
        switch self {
        case .hello: return 0.35
        default: return 0.30
        }
    }
}

final class PetStageScene: SKScene {
    private let petNode = SKSpriteNode()
    private let frameCounts: [String: Int] = [
        "turtle_idle": 4,
        "turtle_hello": 4,
        "turtle_eat": 4,
        "turtle_bath": 4,
        "turtle_play": 4,
        "turtle_sleep": 4
    ]
    private var loop: StageLoop = .idle
    private var actionToken = UUID()

    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .resizeFill
        backgroundColor = .clear
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMove(to view: SKView) {
        if petNode.parent == nil {
            addChild(petNode)
        }
        layoutPet()
        playLoop(loop)
    }

    func resize(to newSize: CGSize) {
        guard newSize.width > 0, newSize.height > 0 else { return }
        size = newSize
        layoutPet()
    }

    func setLoop(_ newLoop: StageLoop) {
        guard loop != newLoop || petNode.action(forKey: "loop") == nil else { return }
        loop = newLoop
        playLoop(newLoop)
    }

    func playOnce(_ action: StageAction, completion: (() -> Void)? = nil) {
        actionToken = UUID()
        let token = actionToken
        petNode.removeAction(forKey: "loop")
        let animate = SKAction.animate(
            with: frames(prefix: action.animationPrefix),
            timePerFrame: action.timePerFrame,
            resize: false,
            restore: true
        )
        petNode.run(animate) { [weak self] in
            guard let self, self.actionToken == token else { return }
            self.playLoop(self.loop)
            completion?()
        }
    }

    private func layoutPet() {
        let side = min(size.width, size.height) * 0.55
        petNode.size = CGSize(width: side, height: side)
        petNode.position = CGPoint(x: size.width / 2, y: size.height * 0.45)
    }

    private func playLoop(_ target: StageLoop) {
        let prefix: String
        let timePerFrame: TimeInterval
        switch target {
        case .idle:
            prefix = "turtle_idle"
            timePerFrame = 0.4
        case .sleep:
            prefix = "turtle_sleep"
            timePerFrame = 0.6
        }
        let animate = SKAction.animate(
            with: frames(prefix: prefix),
            timePerFrame: timePerFrame,
            resize: false,
            restore: true
        )
        petNode.removeAction(forKey: "loop")
        petNode.run(.repeatForever(animate), withKey: "loop")
    }

    private func frames(prefix: String) -> [SKTexture] {
        let count = frameCounts[prefix] ?? 4
        return (1...count).map { index in
            SKTexture(imageNamed: String(format: "%@_%02d", prefix, index))
        }
    }
}
```

- [ ] **Step 2: 实现 PetStageView.swift**

```swift
import SwiftUI
import SpriteKit

struct PetStageView: View {
    let loop: StageLoop
    let action: StageAction?
    @State private var scene = PetStageScene(size: .zero)

    var body: some View {
        GeometryReader { proxy in
            SpriteView(scene: scene, options: [.allowsTransparency])
                .onAppear {
                    scene.resize(to: proxy.size)
                    scene.setLoop(loop)
                }
                .onChange(of: proxy.size) { _, newSize in
                    scene.resize(to: newSize)
                }
                .onChange(of: loop) { _, newLoop in
                    scene.setLoop(newLoop)
                }
                .onChange(of: action) { _, newAction in
                    if let newAction {
                        scene.playOnce(newAction)
                    }
                }
        }
    }
}

#Preview {
    PetStageView(loop: .idle, action: nil)
        .frame(height: 260)
}
```

- [ ] **Step 3: 验证编译**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build`

Expected: `** BUILD SUCCEEDED **`（`PetStageScene` 未被引用但已在 target 内编译通过）。

- [ ] **Step 4: Commit（需先获用户同意提交）**

```bash
git add VirtualPet/VirtualPet/Features/Pet/PetStageScene.swift VirtualPet/VirtualPet/Features/Pet/PetStageView.swift
git commit -m "feat(stage): 添加 SpriteKit 舞台序列帧动画与 SwiftUI 包装"
```

---

### Task 8: 宠物页、四维条、道具面板与 B7 轻交互

**Files:**
- Create: `VirtualPet/VirtualPet/Features/Pet/CareInteractionOverlay.swift`
- Create: `VirtualPet/VirtualPet/Features/Pet/ItemPickerSheet.swift`
- Create: `VirtualPet/VirtualPet/Features/Pet/PetHomeView.swift`
- Modify: `VirtualPet/VirtualPet/App/RootView.swift`（把「宠物」占位替换为 `PetHomeView`）

- [ ] **Step 1: 实现 CareInteractionOverlay.swift**

```swift
import SwiftUI

enum CareInteractionKind: Equatable {
    case feed, bath, play
}

struct CareInteractionRequest: Identifiable, Equatable {
    let id = UUID()
    let kind: CareInteractionKind
    let itemID: String
}

struct CareInteractionOverlay: View {
    let kind: CareInteractionKind
    let onSuccess: () -> Void
    let onCancel: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            switch kind {
            case .feed:
                FeedInteractionView(onSuccess: onSuccess)
            case .bath:
                BathInteractionView(onSuccess: onSuccess)
            case .play:
                PlayInteractionView(onSuccess: onSuccess)
            }
            VStack {
                HStack {
                    Spacer()
                    Button("取消") { onCancel() }
                        .buttonStyle(.bordered)
                        .frame(minWidth: 44, minHeight: 44)
                        .padding()
                }
                Spacer()
            }
        }
    }
}

private struct FeedInteractionView: View {
    let onSuccess: () -> Void
    @State private var offset: CGSize = .zero
    @State private var didComplete = false

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(Color.white.opacity(0.85), lineWidth: 2)
                .frame(width: 72, height: 72)
                .offset(y: -80)
            Circle()
                .fill(.white)
                .frame(width: 64, height: 64)
                .overlay(Image(systemName: "leaf.fill").font(.title2).foregroundStyle(.green))
                .offset(y: 110)
                .offset(offset)
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            guard !didComplete else { return }
                            offset = value.translation
                        }
                        .onEnded { value in
                            guard !didComplete else { return }
                            if value.translation.height < -140 && abs(value.translation.width) < 120 {
                                didComplete = true
                                onSuccess()
                            } else {
                                withAnimation(.spring()) { offset = .zero }
                            }
                        }
                )
        }
    }
}

private struct BathInteractionView: View {
    let onSuccess: () -> Void
    @State private var distance: CGFloat = 0
    @State private var lastTranslation: CGSize = .zero
    @State private var didComplete = false

    private var progress: Double {
        min(1, Double(distance / 220))
    }

    private let bubbleOffsets: [CGSize] = [
        CGSize(width: -70, height: -60),
        CGSize(width: 60, height: -70),
        CGSize(width: -40, height: 30),
        CGSize(width: 75, height: 40),
        CGSize(width: 0, height: 90)
    ]

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24)
                .fill(Color.white.opacity(0.15))
                .frame(width: 240, height: 240)
            ForEach(0..<bubbleOffsets.count, id: \.self) { index in
                Circle()
                    .fill(Color.white.opacity(0.9))
                    .frame(width: 40, height: 40)
                    .offset(bubbleOffsets[index])
                    .opacity(1 - progress)
            }
            Color.clear
                .contentShape(Rectangle())
                .frame(width: 280, height: 280)
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            guard !didComplete else { return }
                            let dx = value.translation.width - lastTranslation.width
                            let dy = value.translation.height - lastTranslation.height
                            distance += (dx * dx + dy * dy).squareRoot()
                            lastTranslation = value.translation
                            if distance >= 220 {
                                didComplete = true
                                onSuccess()
                            }
                        }
                        .onEnded { _ in
                            lastTranslation = .zero
                        }
                )
        }
    }
}

private struct PlayInteractionView: View {
    let onSuccess: () -> Void
    @State private var offset: CGSize = .zero
    @State private var didComplete = false

    var body: some View {
        ZStack {
            Circle()
                .fill(.white)
                .frame(width: 56, height: 56)
                .overlay(Image(systemName: "circle.fill").font(.title2).foregroundStyle(.orange))
                .offset(y: 100)
                .offset(offset)
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            guard !didComplete else { return }
                            offset = value.translation
                        }
                        .onEnded { value in
                            guard !didComplete else { return }
                            if value.translation.height < -100 {
                                didComplete = true
                                onSuccess()
                            } else {
                                withAnimation(.spring()) { offset = .zero }
                            }
                        }
                )
        }
    }
}
```

- [ ] **Step 2: 实现 ItemPickerSheet.swift**

```swift
import SwiftUI

enum ItemPickerKind: String, Identifiable {
    case food, cleaner, toy

    var id: String { rawValue }

    var interactionKind: CareInteractionKind {
        switch self {
        case .food: return .feed
        case .cleaner: return .bath
        case .toy: return .play
        }
    }

    var itemKind: ItemKind {
        switch self {
        case .food: return .food
        case .cleaner: return .cleaner
        case .toy: return .toy
        }
    }

    var title: String {
        switch self {
        case .food: return "喂食"
        case .cleaner: return "洗澡"
        case .toy: return "玩耍"
        }
    }
}

struct ItemPickerSheet: View {
    let kind: ItemPickerKind
    let store: GameStore
    let onSelect: (String) -> Void
    let onGoShop: () -> Void
    @Environment(\.dismiss) private var dismiss

    private var items: [ConsumableItem] {
        ItemCatalog.allConsumables.filter { item in
            item.kind == kind.itemKind && (store.state?.inventory[item.id] ?? 0) > 0
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if items.isEmpty {
                    VStack(spacing: 16) {
                        Button("去商店") {
                            dismiss()
                            onGoShop()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List(items) { item in
                        Button {
                            onSelect(item.id)
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(item.name)
                                    Text(item.effectText)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text("×\(store.state?.inventory[item.id] ?? 0)")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle(kind.title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

#Preview {
    ItemPickerSheet(
        kind: .food,
        store: .preview(),
        onSelect: { _ in },
        onGoShop: {}
    )
}
```

- [ ] **Step 3: 实现 PetHomeView.swift**

```swift
import SwiftUI

struct PetHomeView: View {
    let store: GameStore
    @Binding var selectedTab: Int

    @State private var pickerKind: ItemPickerKind?
    @State private var pendingSelection: CareInteractionRequest?
    @State private var interaction: CareInteractionRequest?
    @State private var stageAction: StageAction?
    @State private var isBusy = false

    private var isLocked: Bool {
        isBusy || interaction != nil
    }

    var body: some View {
        NavigationStack {
            Group {
                if let state = store.state {
                    content(state)
                } else {
                    Color.clear
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(item: $pickerKind, onDismiss: handlePickerDismiss) { kind in
            ItemPickerSheet(
                kind: kind,
                store: store,
                onSelect: { itemID in
                    pendingSelection = CareInteractionRequest(kind: kind.interactionKind, itemID: itemID)
                    pickerKind = nil
                },
                onGoShop: {
                    pendingSelection = nil
                    pickerKind = nil
                    selectedTab = 1
                }
            )
        }
        .overlay {
            if let interaction {
                CareInteractionOverlay(
                    kind: interaction.kind,
                    onSuccess: { complete(interaction) },
                    onCancel: { self.interaction = nil }
                )
            }
        }
    }

    @ViewBuilder
    private func content(_ state: GameState) -> some View {
        VStack(spacing: 12) {
            header(state)
            StatsView(stats: state.stats)
            stage(state)
            Spacer(minLength: 0)
            actionBar(state)
        }
        .padding()
    }

    private func header(_ state: GameState) -> some View {
        HStack(spacing: 12) {
            Text(state.petName)
                .font(.title2.bold())
            Spacer()
            Label("\(state.currency)", systemImage: "shell.fill")
            Text("纸箱小窝 Lv.1")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func stage(_ state: GameState) -> some View {
        ZStack {
            Image("home_lv1_cardboard")
                .resizable()
                .scaledToFill()
            PetStageView(loop: loop(for: state), action: stageAction)
                .allowsHitTesting(false)
            decorationsOverlay(state.ownedDecorations)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 260)
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    private func decorationsOverlay(_ owned: [String]) -> some View {
        let items = ItemCatalog.ownedDecorations(in: owned)
        let hanging = items.filter { $0.categoryName != "摆件" }
        let standing = items.filter { $0.categoryName == "摆件" }
        return VStack {
            HStack {
                ForEach(hanging) { item in
                    Image(systemName: item.symbolName)
                        .font(.title3)
                        .foregroundStyle(.white)
                        .padding(4)
                        .background(.black.opacity(0.25), in: Circle())
                }
                Spacer()
            }
            Spacer()
            HStack {
                ForEach(standing) { item in
                    Image(systemName: item.symbolName)
                        .font(.title3)
                        .foregroundStyle(.white)
                        .padding(4)
                        .background(.black.opacity(0.25), in: Circle())
                }
                Spacer()
            }
        }
        .padding(12)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func actionBar(_ state: GameState) -> some View {
        if state.activity == .sleeping {
            Button("唤醒") {
                _ = store.wake()
            }
            .buttonStyle(.borderedProminent)
            .frame(minWidth: 44, minHeight: 44)
        } else {
            HStack(spacing: 6) {
                actionButton("打招呼", "hand.wave.fill", enabled: store.canGreet && !isLocked) {
                    if store.greet() {
                        playStage(.hello, duration: 1.5)
                    }
                }
                actionButton("喂食", "fork.knife", enabled: store.canFeed && !isLocked) {
                    pickerKind = .food
                }
                actionButton("洗澡", "drop.fill", enabled: store.canBath && !isLocked) {
                    pickerKind = .cleaner
                }
                actionButton("玩耍", "gamecontroller.fill", enabled: store.canPlay && !isLocked) {
                    pickerKind = .toy
                }
                actionButton("睡觉", "moon.zzz.fill", enabled: store.canSleep && !isLocked) {
                    _ = store.sleep()
                }
            }
        }
    }

    private func actionButton(
        _ title: String,
        _ symbol: String,
        enabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                Text(title)
                    .font(.caption2)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .disabled(!enabled)
    }

    private func loop(for state: GameState) -> StageLoop {
        state.activity == .sleeping ? .sleep : .idle
    }

    private func handlePickerDismiss() {
        if let pending = pendingSelection {
            interaction = pending
            pendingSelection = nil
        }
    }

    private func complete(_ request: CareInteractionRequest) {
        interaction = nil
        let succeeded: Bool
        let nextAction: StageAction
        switch request.kind {
        case .feed:
            succeeded = store.feed(itemID: request.itemID)
            nextAction = .eat
        case .bath:
            succeeded = store.bath(itemID: request.itemID)
            nextAction = .bath
        case .play:
            succeeded = store.play(itemID: request.itemID)
            nextAction = .play
        }
        guard succeeded else { return }
        playStage(nextAction, duration: 1.2)
    }

    private func playStage(_ action: StageAction, duration: Double) {
        isBusy = true
        stageAction = action
        Task {
            try? await Task.sleep(for: .seconds(duration))
            stageAction = nil
            isBusy = false
        }
    }
}

private struct StatsView: View {
    let stats: PetStats

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            statRow("饱食", "fork.knife", stats.satiety)
            statRow("清洁", "drop.fill", stats.cleanliness)
            statRow("心情", "face.smiling", stats.mood)
            statRow("精力", "bolt.fill", stats.energy)
        }
    }

    private func statRow(_ title: String, _ symbol: String, _ value: Double) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .frame(width: 18)
            Text(title)
                .font(.caption)
            ProgressView(value: value, total: 100)
            Text("\(Int(value.rounded()))")
                .font(.caption.monospacedDigit())
                .frame(minWidth: 26, alignment: .trailing)
        }
    }
}

#Preview {
    PetHomeView(store: .preview(), selectedTab: .constant(0))
}
```

- [ ] **Step 4: 修改 RootView.swift 集成 PetHomeView**

把 `mainTabs` 中第一个 `Text("宠物")` 替换为 `PetHomeView(store: store, selectedTab: $selectedTab)`（保持 `.tabItem` 与 `.tag(0)` 不变）：

```swift
    private var mainTabs: some View {
        TabView(selection: $selectedTab) {
            PetHomeView(store: store, selectedTab: $selectedTab)
                .tabItem { Label("宠物", systemImage: "pawprint.fill") }
                .tag(0)
            Text("商店")
                .tabItem { Label("商店", systemImage: "cart.fill") }
                .tag(1)
        }
    }
```

- [ ] **Step 5: 验证编译与单元测试**

Run:

```bash
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests
```

Expected: `** BUILD SUCCEEDED **` 且 `** TEST SUCCEEDED **`。

- [ ] **Step 6: Commit（需先获用户同意提交）**

```bash
git add VirtualPet/VirtualPet/Features/Pet/CareInteractionOverlay.swift VirtualPet/VirtualPet/Features/Pet/ItemPickerSheet.swift VirtualPet/VirtualPet/Features/Pet/PetHomeView.swift VirtualPet/VirtualPet/App/RootView.swift
git commit -m "feat(pet): 添加宠物页、四维条、道具面板与三项轻交互"
```

---

### Task 9: 商店与背包

**Files:**
- Create: `VirtualPet/VirtualPet/Features/Shop/ShopView.swift`
- Modify: `VirtualPet/VirtualPet/App/RootView.swift`（第二个 Tab 替换为 `ShopView`）

- [ ] **Step 1: 实现 ShopView.swift**

```swift
import SwiftUI

struct ShopView: View {
    let store: GameStore
    @State private var segment = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("", selection: $segment) {
                    Text("商店").tag(0)
                    Text("背包").tag(1)
                }
                .pickerStyle(.segmented)
                .padding()

                if segment == 0 {
                    shopList
                } else {
                    backpackList
                }
            }
            .navigationTitle("商店")
        }
    }

    private var shopList: some View {
        List {
            foodSections
            Section("清洁用品") {
                ForEach(ItemCatalog.cleaners) { item in
                    consumableRow(item)
                }
            }
            toySections
            decorationSections
        }
    }

    private var foodSections: some View {
        ForEach(["零食", "食物", "大餐"], id: \.self) { category in
            Section(category) {
                ForEach(ItemCatalog.foods.filter { $0.categoryName == category }) { item in
                    consumableRow(item)
                }
            }
        }
    }

    private var toySections: some View {
        ForEach(["运动玩具", "益智玩具", "模型玩具"], id: \.self) { category in
            Section("玩具 · \(category)") {
                ForEach(ItemCatalog.toys.filter { $0.categoryName == category }) { item in
                    consumableRow(item)
                }
            }
        }
    }

    private var decorationSections: some View {
        ForEach(["挂饰", "摆件", "氛围"], id: \.self) { category in
            Section("装饰品 · \(category)") {
                ForEach(ItemCatalog.decorations.filter { $0.categoryName == category }) { item in
                    decorationRow(item)
                }
            }
        }
    }

    private var backpackItems: [ConsumableItem] {
        let inventory = store.state?.inventory ?? [:]
        return ItemCatalog.allConsumables.filter { (inventory[$0.id] ?? 0) > 0 }
    }

    private var backpackList: some View {
        List {
            if backpackItems.isEmpty {
                Text("暂无道具")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(backpackItems) { item in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(item.name)
                            Text(item.effectText)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("×\(store.state?.inventory[item.id] ?? 0)")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func consumableRow(_ item: ConsumableItem) -> some View {
        let count = store.state?.inventory[item.id] ?? 0
        let currency = store.state?.currency ?? 0
        return HStack {
            VStack(alignment: .leading) {
                Text(item.name)
                Text(item.effectText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if count > 0 {
                Text("×\(count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button("\(item.price) 贝壳") {
                _ = store.buyConsumable(itemID: item.id)
            }
            .buttonStyle(.bordered)
            .disabled(currency < item.price)
        }
    }

    private func decorationRow(_ item: DecorationItem) -> some View {
        let owned = store.state?.ownedDecorations.contains(item.id) ?? false
        let currency = store.state?.currency ?? 0
        return HStack {
            VStack(alignment: .leading) {
                Text(item.name)
                Text("纯外观展示")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if owned {
                Text("已拥有")
                    .foregroundStyle(.secondary)
            } else {
                Button("\(item.price) 贝壳") {
                    _ = store.buyDecoration(itemID: item.id)
                }
                .buttonStyle(.bordered)
                .disabled(currency < item.price)
            }
        }
    }
}

#Preview {
    ShopView(store: .preview())
}
```

- [ ] **Step 2: 修改 RootView.swift 替换商店占位**

把 `mainTabs` 改为：

```swift
    private var mainTabs: some View {
        TabView(selection: $selectedTab) {
            PetHomeView(store: store, selectedTab: $selectedTab)
                .tabItem { Label("宠物", systemImage: "pawprint.fill") }
                .tag(0)
            ShopView(store: store)
                .tabItem { Label("商店", systemImage: "cart.fill") }
                .tag(1)
        }
    }
```

- [ ] **Step 3: 验证编译与单元测试**

Run:

```bash
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests
```

Expected: `** BUILD SUCCEEDED **` 且 `** TEST SUCCEEDED **`。

- [ ] **Step 4: Commit（需先获用户同意提交）**

```bash
git add VirtualPet/VirtualPet/Features/Shop/ShopView.swift VirtualPet/VirtualPet/App/RootView.swift
git commit -m "feat(shop): 添加商店分组购买、装饰品已拥有态与背包列表"
```

---

### Task 10: 文档回填与 M1 验收检查

**Files:**
- Create: `docs/architecture.md`
- Create: `docs/data-model.md`
- Modify: `.qoder/rules/20-architecture.md`
- Modify: `AGENTS.md`
- Modify: `.qoder/rules/00-project-overview.md`

- [ ] **Step 1: 写 docs/data-model.md**

内容须包含（以本次实际代码为准，不得漂移）：

- `GameState` JSON 字段表：`schemaVersion`(1)、`createdAt`、`lastUpdatedAt`、`petName`（领养必填去空白非空）、`stats.{satiety,cleanliness,mood,energy,health}` 初值 80/80/80/80/100、`activity`(idle/sleeping/working/studying/adventuring)、`activityID`、`activityEndAt`、`currency`(初值 100)、`inventory`（`[itemID: count]`，0 值读档丢弃）、`ownedDecorations`（`[itemID]`，不重复）、`growthXp`（初值 0）
- 商品 ID 与数值表：6 食品（`seaweed_seed` 3/+10、`small_shrimp` 4/+15/+1、`seaweed` 8/+30、`turtle_food` 12/+40/+3、`fruit_platter` 25/+50/+8、`seafood_feast` 60/+80/+15）；3 清洁（`soap` 6/+30、`bubble_bath` 15/+50/+5、`spa_package` 40/+100/+10）；6 玩具（`ball` 10/+35、`frisbee` 16/+45、`blocks` 20/+50、`puzzle` 28/+60、`rc_sailboat` 40/+70、`rc_submarine` 55/+85，玩耍消耗 1、精力 −15）；6 装饰品（`shell_wind_chime` 30、`starfish_painting` 50、`seaweed_pot` 40、`coral_ornament` 80、`warm_night_light` 60、`starlight_projector` 100，永久拥有、纯外观、不占背包、不可重复购买）
- 存档规则：路径 `Application Support/VirtualPet/save.json`、原子写、缺失字段按默认补齐、越界钳制（stats 0–100、currency/growthXp ≥0、inventory 丢弃 ≤0）、损坏原文件移动为 `save.corrupt-<毫秒时间戳>.json` 并回退领养流程、`schemaVersion > 1` 只读阻塞不覆盖、`lastUpdatedAt` 为上次结算时间、时钟回退不衰减并重置时间、离线单次上限 7 天、离线衰减 floor 10（不抬高已低于 10 的值）
- 资产清单：24 个序列帧 imageset 名与 `home_lv1_cardboard` 对应 `docs/art-assets.md`
- 12 个领域字段后续里程碑扩展预留：M2 的 `daily`/`onboarding`/`sicknessAidUsed`/`achievements`/`counters` 与 M3 的 `generation`/`lineage`/`homeLevel`/`codex`/`unlockedTitles`/`equippedTitle`/`memoir`/`attributes`/`education` 尚未在 M1 解码结构中；M2/M3 实现时再扩展模型与文档（不提前为未实现功能预留字段）

- [ ] **Step 2: 写 docs/architecture.md 并回填规则**

`docs/architecture.md` 写明：

- 分层：Domain（纯 Swift 值类型 + `GameRules` 纯函数，禁 import SwiftUI/UIKit）→ Services（`GameClock` / `SaveRepository` 协议 + 实现）→ Store（`@Observable GameStore` 唯一状态源、意图入口、时间推进与落盘）→ UI（SwiftUI 视图只读 `store` / 通过 `store` 方法改状态；`PetStageScene` 只渲染和播放序列帧）
- 依赖方向单向：UI → Store → Domain / Services；Domain 不依赖外层
- 数据流：点击/手势 → `GameStore` 意图 → `GameRules` 校验与变更 `GameState` → 保存 `SaveRepository` → `@Observable` 触发视图刷新；1 秒 `.task` tick 驱动在线衰减；`scenePhase == .active` 触发离线结算；`PetHomeView` 的轻交互与演出锁定为 UI 瞬时状态（`isBusy` / `interaction`），业务状态仍只在 Store/Domain
- 文件职责表（与上方「文件结构」一致，标注 Task 7/8/9 实际路径）
- M1 范围之外的系统（成长/健康/生病/工作/学习/冒险/联赛/任务/图鉴/称号/成就/回忆录/家园升级/音效/设置/生蛋传承）留给 M2–M4，不预留空实现

`.qoder/rules/20-architecture.md` 更新「架构尚未细化到模块划分」段落为已确认的 M1 模块划分摘要，并指向 `docs/architecture.md` 与 `docs/data-model.md`；保留原有基线原则不删。

`AGENTS.md` 与 `.qoder/rules/00-project-overview.md` 当前阶段更新为「M1（照料经济）已实现并通过单测与模拟器验收；M2–M4 尚未开始」。

- [ ] **Step 3: 全量单元测试与编译**

Run:

```bash
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests
```

Expected: `** BUILD SUCCEEDED **` 且 `** TEST SUCCEEDED **`；用例数 = 模板 2 + Task1 7 + Task2 7 + Task3 6 + Task4 5 + Task5 7 = 34 个（以实际运行输出为准，不允许失败或跳过）。

- [ ] **Step 4: 模拟器手动验收（不运行 UI 自动化测试）**

启动模拟器安装运行后逐条核对并记录结果：

1. 首次启动（或重置存档后）显示蛋与取名输入框；输入为空/纯空格时「确认」不可点；输入名字确认后播放孵化动画约 1.2 秒进入宠物页；孵化完成前退出再启动仍回到取名页且未生成存档。
2. 宠物页顶部显示名字、100 贝壳、「纸箱小窝 Lv.1」，四维条显示 80/80/80/80 并每秒按衰减变化；舞台循环播放 idle 序列帧（资产就绪后），Lv1 场景图作为背景。
3. 商店分组：零食（海草种子 3 / 小虾米 4）、食物（海草 8 / 龟粮 12）、大餐（水果拼盘 25 / 海鲜大餐 60）、清洁用品（普通香皂 6 / 泡泡浴液 15 / SPA 套餐 40）、玩具（运动 皮球 10 / 飞盘 16、益智 积木 20 / 拼图 28、模型 遥控帆船 40 / 遥控潜水艇 55）、装饰品（挂饰 贝壳风铃 30 / 海星挂画 50、摆件 海草盆栽 40 / 珊瑚摆件 80、氛围 暖光小夜灯 60 / 星空投影灯 100）；价格、效果文案与规格一致；购买扣贝壳、背包数量增加；贝壳不足按钮置灰；装饰品购买后显示「已拥有」且不进背包。
4. 道具为空时点击喂食/洗澡/玩耍弹出面板显示「去商店」，点击切到商店 Tab；有道具时选择后进入对应轻交互：喂食拖动到嘴边、洗澡滑动擦泡泡、玩耍上滑抛球；取消不消耗道具不加数值；成功才扣 1 个道具、加对应数值与成长值、播放对应序列帧；演出/轻交互中动作栏禁用。
5. 打招呼在心情<95 时可用，心情 +5、成长 +2、播放 hello 序列帧约 1.5 秒；睡觉进入睡眠循环（sleep 序列帧），精力按 +20/h 恢复、饱食/清洁下降、心情不衰减，精力满自动醒且成长 +3，也可手动唤醒 +3；条件不满足的按钮置灰。
6. 购买并拥有装饰品后，宠物页舞台家园区域自动展示对应图标，不遮挡乌龟与按钮；重启后仍展示。
7. 杀掉 App 等待或改系统时间模拟 1 小时后冷启动/回前台：四维按离线规则结算（衰减不低于 10），结算后立即落盘；把系统时间往回调再启动：不结算并重置上次结算时间；损坏存档后启动：出现提示、生成 `save.corrupt-*.json` 备份并回到领养流程。
8. 横竖屏（iPhone 与 iPad）下宠物页、商店/背包、命名页布局可用，点击热区不小于 44pt（Visual 细节问题记入 M4 打磨清单，不阻塞 M1 功能验收）。

> 注：步骤 4 的「手动验收」由开发者/用户配合在模拟器或真机完成；AI 可先用 `xcodebuild` + 单测验证逻辑，但不得把「测试通过」当作 UI 验收完成。若用户要求自动化 UI 测试再另行补充 `VirtualPetUITests` 用例。

- [ ] **Step 5: Commit（需先获用户同意提交）**

```bash
git add docs/architecture.md docs/data-model.md .qoder/rules/20-architecture.md .qoder/rules/00-project-overview.md AGENTS.md
git commit -m "docs: 回填 M1 架构与数据模型文档"
```

---

## Self-Review 记录（写完计划后的自检）

**1. Spec 覆盖（M1 范围逐项对照）：**

- 4.1 领养起名与初始档案：Task 3（`validateName`/`makeInitialState`，去首尾空白必填）+ Task 5（`completeOnboarding` 不写无效存档）+ Task 6（蛋、取名页、确认禁用、孵化动画后才建存档）。
- 4.6 打招呼/喂食/洗澡/玩耍/睡觉条件与数值：Task 3（全部动作与条件、成长值 +2/+10/+10/+5/+3）+ Task 8（按钮置灰、动作栏锁定、序列帧演出）。
- 5.2 食品 6 / 清洁 3 / 玩具 6 / 装饰品 6 的三档/三类分组与数值：Task 1 `ItemCatalog` + Task 9 商店分组 + Task 10 文档。
- 5.3 装饰品不入背包、不占数量、自动展示、永久拥有：Task 3 购买规则 + Task 8 `decorationsOverlay` + Task 9 商店「已拥有」/背包只列消耗品。
- 5.4 初始 100 贝壳、背包空、无新手礼包、日常预算说明：Task 1 初值 + Task 10 `data-model.md`；M1 不做任务/奖励发放。
- 7.x 之外 M1 不含成长/健康/生病/工作/学习/冒险/联赛/任务/图鉴/称号/成就/回忆录/家园升级/音效/设置/生蛋传承（规格 12 M1 范围明确不含），计划未提前实现；`GameState` 不预留 M2/M3 字段，避免为未实现功能加字段。
- 8.1 首次启动/重置（重置设置属 M4）：Task 6 首次启动流程；重置存档不在 M1（设置页 M4），已在文档范围外说明。
- 8.2 M1 相关：宠物页（名字、贝壳、家园名、Lv1 场景图背景、四维条、舞台、动作栏、道具面板、装饰品展示）、商店（商店/背包分段与分组、已拥有状态）、领养蛋流程：Task 6/8/9；M1 仅两个 Tab，M2 再加成长/任务 Tab，M3 再加档案 Tab（规格 8.2 总览的其余 Tab 属后续里程碑）。
- 8.3 交互 1/7/13：Task 6（取名必填）、Task 8（道具面板空状态去商店、轻交互取消不消耗/成功才结算、动作栏锁定）。
- 10 其他：领养蛋孵化轻量图形（Task 6 `EggHatchAnimation`）、食品轻交互持久化（Task 8 + Task 3）、装饰品轻量图形/SF Symbols（Task 1 `symbolName` + Task 8 overlay）。
- 11.1 数据项（M1 已有字段）：Task 1 `GameState` 含 `schemaVersion`/`createdAt`/`lastUpdatedAt`/`petName`/`stats.*`/`activity`/`activityID`/`activityEndAt`/`currency`/`inventory`/`ownedDecorations`/`growthXp`，初值与默认值一致；M2/M3 字段待相应里程碑扩展。
- 11.2 存档规则：Task 4（JSON + 版本、路径、缺省补齐、越界钳制、损坏备份、高版本只读）+ Task 5（结算后落盘、时钟回退、启动/前台结算）。
- 12 M1 范围与验收：四维、睡眠、六类食品/清洁/玩具/装饰品、领养起名孵化、商店背包、stage 6 套序列、B7 轻交互、100 贝壳/空背包/无礼包；M1 验收不含健康/生病/任务/图鉴/成长等级，计划未混入。
- 13 验收标准 1/2/6/9/10/11：1（首次启动起名孵化，Task 6/10）、2（四维+动作+条件置灰+取消不消耗，Task 3/8）、6（食品/清洁/玩具/装饰品分组与价格，Task 1/9/10）、9（本地 JSON 持久化/重启保持，Task 4/5/10）、10（离线四维/时钟回退/7 天上限/损坏备份，Task 2/4/5/10）、11（舞台序列帧 + 装饰品展示，Task 0/7/8；M1 验收依赖 Task 0 素材完成或用户明确接受先以占位素材验收）。
- Task 0 素材（6 套 × 4 帧 + Lv1 场景图 + 命名扩展 + `docs/art-assets.md` 登记 + imageset）覆盖规格 10 与 12 M1 素材部分。

**2. Placeholder scan：** 已检查无 TBD / TODO / "implement later" / "similar to Task N" / 空泛错误处理占位；UI 验收部分明确为人工清单，非占位。Task 6 的临时占位 Tab 在 Task 8/9 有明确替换代码。

**3. Type consistency：**

- `GameState` 字段名与 `GameRules`、`GameStore`、测试、文档一致（`ownedDecorations`、`growthXp`、`lastUpdatedAt`、`activity`）。
- `GameRuleError` 在 Task 3 定义，Task 5 `mutate` 使用同一类型。
- `GameClock`/`SaveRepository`/`SaveLoadResult` 在 Task 4 定义，Task 5 `GameStore` 初始值参数使用 `SystemClock()` / `JSONFileSaveRepository()`，测试 `TestClock` / `InMemorySaveRepository` 实现同一协议。
- `StageLoop` / `StageAction` 在 Task 7 定义，Task 8 `PetHomeView` 使用同名枚举与 `PetStageView(loop:action:)` 签名一致。
- `ItemPickerKind` 在 Task 8 `ItemPickerSheet.swift` 定义 `interactionKind` 为 `CareInteractionKind`，与 `PetHomeView` 中 `CareInteractionRequest(kind:itemID:)` 一致。
- `CareInteractionRequest` Identifiable + Equatable（`UUID` id）用于 `.overlay` / `pendingSelection`；`ItemPickerKind` 为 `String` rawValue 的 `Identifiable`，可用于 `.sheet(item:)`。
- `ConsumableItem` 成员初始化参数顺序（id, name, price, kind, categoryName, satiety, cleanliness, mood 带默认值）与 Task 1 所有静态条目调用一致；`DecorationItem` 参数顺序一致。
- `ItemCatalog.ownedDecorations(in:)` 在 Task 1 测试与 Task 8 `PetHomeView` 中同样使用。
- 测试用例数与命令中预期一致（Task 1 7 个：GameStateTests 3 + ItemCatalogTests 4；Task 2 7；Task 3 6；Task 4 5；Task 5 7；模板 2 → 34）。

**已知风险与说明（执行时注意）：**

1. `.qoder/rules/40-art-assets.md` 命名扩展与素材导入需先获用户确认（Task 0），未确认前可先执行 Task 1–10 代码，最后补素材再验收；但不得未经确认直接把新图导入 App。
2. `.task` 每秒 `tick()` 并写档：M1 存档 < 2KB，可接受；若后续体检发现写入频繁，再在 M2 调整节流策略（需先改文档/与用户确认）。
3. 视图 `#Preview` 使用 `GameStore.preview()`（仅 DEBUG），不会影响 App 正常运行；Preview 内存仓库 `save` 为空实现，避免 Preview 写磁盘。
4. `PetHomeView` 中 `.sheet(item:)` 选择道具后经 `pendingSelection` 在 `onDismiss` 启动轻交互，避免 sheet 关闭动画与 overlay 同时触发的展示冲突；取消时只清 `interaction`，不调用任何 Store 方法，因此不消耗道具。
5. `PetStageScene` 首次 `didMove` 时 size 可能为 `.zero`，靠 `PetStageView` 的 `GeometryReader` `onAppear`/`onChange` 调用 `resize(to:)` 后重新布局；若模拟器出现尺寸异常优先检查此处。
