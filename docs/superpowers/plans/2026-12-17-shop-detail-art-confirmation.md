# 商店商品详情、购买二次确认与商品美术 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 为商店 / 背包 23 项商品与服务接入专属美术图与详情文案，点击卡片打开详情弹层，所有商店花费操作改为二次确认后才扣款，并把商品美术复用到道具选择面板与宠物页装饰品展示。

**Architecture:** 数据层在 `ItemCatalog` 为 `ConsumableItem` / `DecorationItem` 增加 `detail` 与 `assetName`（`item_<id>`），医院条目增加 `hospitalDescription` / `hospitalAssetName`；UI 层新增 `GameItemArt` 复用缩略图组件与 `ShopDetailSheet.swift`（`ShopDetailTarget` / `ShopDetailSelection` / `ShopPurchaseConfirm` / `ShopDetailSheet`），商店卡片信息区与价格按钮点击热区分离，所有扣款统一走 `ShopPurchaseConfirm` 生成的 `GameDialogConfig`；23 张商品美术经 6 张 2×2 套图生成、去水印、抠透明底、切片、用户确认后归档 `art/items/` 并导入 `Assets.xcassets`。

**Tech Stack:** 原生 iOS Swift 5 + SwiftUI（iOS 27.0+，Domain 为 `nonisolated`，`SWIFT_DEFAULT_ACTOR_ISOLATION=MainActor`）、XCTest、PIL 素材脚本（`tools/cutout_background.py` + 新建 `tools/slice_item_sheet.py`）、ImageGen 出图。

---

**设计事实源（必读）**
- `docs/superpowers/specs/2026-12-17-shop-detail-art-confirmation-design.md`（唯一功能规格，含 23 条详细文案与 23 张素材画面清单）
- 主规格 `docs/superpowers/specs/2026-12-16-virtualpet-game-design.md` 5.2 / 8.2 / 8.3 / 8.5 / 8.6 / 10 / 12 / 13 节（已回写）
- 规则：`.qoder/rules/10-change-management.md`（提交规范、不 push）、`40-art-assets.md`（素材命名、用户看图确认后方可归档入库、`vibe_images/` 只读、不得覆盖/改名/删除已归档文件）、`50-testing.md`

**开工前必读**
- 工作目录：`/Users/stephenzhuang/workspace/qoderWorkspace/VirtualPet`，分支 `develop`
- 编译验证命令：`xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build`
- 单测命令（禁止跑 UI 测试）：`xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests`
- 工程为文件夹自动纳入 target（Xcode 27 新格式），新增 `.swift` 文件无需改 `project.xcproj`
- 当前单测基线：119 个；本计划完成后为 124 个（`ItemCatalogTests` +2，新增 `ShopDetailTests` +3）
- 现有组件与主题：`GameCard`、`GamePageHeader`、`GameSectionTitle`、`GameIconBadge`、`GamePrimaryButtonStyle(tint:tintDeep:fontSize:)`、`GameSecondaryButtonStyle(fontSize:)`、`GamePressStyle`、`GameDialogConfig` / `.gameDialog(_:)`；`GameTheme` 配色 `card/cardStroke/cardShadow/track/textPrimary/textSecondary/primary/leaf/leafDeep/goldDeep/sky/lilac/danger/dangerDeep/warning`；`Font.game(_:weight:)` 与 `.gameBody/.gameBold/.gameCaption/.gameCaptionBold`
- `GameDialogConfig(title:message:primaryTitle:primaryIsDestructive:secondaryTitle:onPrimary:onSecondary:)`（`primaryIsDestructive` 可省略，`secondaryTitle` 可省略，`onSecondary` 可省略）
- `GameDialogBinding` 惯例（参考 `SettingsView.resetDialog`）：`@State private var showXxx = false` + 计算属性 `Binding<GameDialogConfig?>`（`get` guard 状态为真再返回 config；`set` 收到 nil 时把状态置 false）
- 素材工具：`cutout_background.py` 用法 `python3 tools/cutout_background.py <输入.png> <输出.png> [容差=48]`（顶部两角平均色为背景，从四边 flood fill 剔除 RGB 通道差之和 ≤ 容差的连通域，边缘半透明；当背景偏绿时自动去溢色——**商品套图不要用绿色背景**，否则海草等绿色主体会被误抠）；无 numpy / ImageMagick，有 PIL 与 `sips`
- `docs/art-assets.md` 当前登记 133 个 imageset；新增 23 个商品美术后为 156 个

---

## 文件结构总览

| 文件 | 操作 | 职责 |
|------|------|------|
| `VirtualPet/VirtualPet/Domain/ItemCatalog.swift` | 修改 | `ConsumableItem` 加 `detail` / `assetName`；`DecorationItem` 加 `detail` / `assetName`（Task 3 删除 `symbolName`）；医院加 `hospitalDescription` / `hospitalAssetName` |
| `VirtualPet/VirtualPet/Support/ItemPresentation.swift` | 修改 | 删除 `ConsumableItem.symbolName`（Task 3）；新增 `DecorationItem.tint` |
| `VirtualPet/VirtualPet/Support/GameComponents.swift` | 修改 | 新增 `GameItemArt`（商品美术缩略图：透明底 PNG + 浅色圆角底） |
| `VirtualPet/VirtualPet/Features/Shop/ShopDetailSheet.swift` | 新建 | `ShopDetailTarget`、`ShopDetailSelection`、`ShopPurchaseConfirm`、`ShopDetailSheet` |
| `VirtualPet/VirtualPet/Features/Shop/ShopView.swift` | 修改 | 卡片用 `GameItemArt`；信息区打开详情；价格按钮弹二次确认；背包卡片可看详情 |
| `VirtualPet/VirtualPet/Features/Pet/ItemPickerSheet.swift` | 修改 | 道具图标改 `GameItemArt` |
| `VirtualPet/VirtualPet/Features/Pet/PetHomeView.swift` | 修改 | 装饰品叠加层改 `Image(item.assetName)` |
| `tools/slice_item_sheet.py` | 新建 | 2×2 商品套图切 4 格并 LANCZOS 放大为 1024×1024 RGBA，按 `item_<id>_v1.png` 命名 |
| `art/items/item_<id>_v1.png`（23 张） | 新建 | 商品美术归档素材（1024×1024 RGBA 透明底） |
| `VirtualPet/VirtualPet/Assets.xcassets/item_<id>.imageset`（23 个） | 新建 | App 商品美术资源（含 `item_hospital`） |
| `vibe_images/item_sheet*.png`（源图留档） | 新建 | AI 生成源图与去水印编辑版（只读存档） |
| `VirtualPet/VirtualPetTests/ItemCatalogTests.swift` | 修改 | 详细文案 / `assetName` / 医院常量断言 + 23 个 imageset 入库校验 |
| `VirtualPet/VirtualPetTests/ShopDetailTests.swift` | 新建 | `ShopDetailTarget` 文案映射、`ShopPurchaseConfirm` 弹窗文案与确认前不扣款 / 确认后扣款 |
| `docs/art-assets.md` | 修改 | 新增商品美术表；接入 App 133 → 156 imageset |
| `docs/architecture.md` | 修改 | 组件职责表、瞬时状态、测试计数与资源状态（119 → 124，133 → 156） |
| `docs/data-model.md` | 修改 | 5.1 / 5.2 目录字段说明、6.1 图片资源名 |
| `docs/acceptance-checklist.md` | 修改 | 单测数 119 → 124；D 商店节新增验收项 |
| `agents.md`、`.qoder/rules/00-project-overview.md` | 修改 | 当前阶段与单测数 119 → 124 |
| `docs/superpowers/specs/2026-12-17-shop-detail-art-confirmation-design.md` | 修改 | 状态改为已实现 |

## 明确不改（超出范围）

- 不改商品价格、效果数值、养成规则、`GameRules` 与存档结构
- 不改道具选择面板「点击即选」流程
- 不改宠物页生病提示条的「吃药 / 去医院 / 求助」快捷操作
- 不改图鉴 / 称号 / 成就 / 任务 / 成长等非商店页面的 SF Symbols 图标
- 不改宠物页轻交互操作元素图形；不新增音频
- 不改商店分区顺序；不覆盖 / 改名 / 删除 `art/`、`vibe_images/` 已有文件
- 不 push、不建 PR、不改共享配置（提交到本地 `develop`）

---

### Task 1: 商品目录补充详情文案与美术资源名

为 `ConsumableItem` / `DecorationItem` 增加 `detail` 与 `assetName`，为医院增加详情文案与资源名常量；本任务保留 `DecorationItem.symbolName`（Task 3 切换 UI 时再删除），保证每个任务结束时工程可编译、单测全绿。

**Files:**
- Modify: `VirtualPet/VirtualPet/Domain/ItemCatalog.swift`
- Test: `VirtualPet/VirtualPetTests/ItemCatalogTests.swift`

- [ ] **Step 1: 先改测试（写失败断言）**

在 `VirtualPet/VirtualPetTests/ItemCatalogTests.swift` 中：

1) 新增测试方法（追加到 `testEffectTextDescribesActiveEffects` 之后、类结束 `}` 之前）：

```swift
    func testConsumableDetailsMatchSpec() {
        XCTAssertEqual(ItemCatalog.foods.map(\.detail), [
            "嫩绿的海草嫩芽，带着淡淡海风清香，最适合作为开胃小点心。",
            "晒得酥脆的小虾米，咸香可口，小龟闻到香味就会凑过来。",
            "新鲜采摘的宽叶海草，清爽又管饱，是日常餐桌上的可靠选择。",
            "营养均衡的配方龟粮，颗粒酥脆，还带着一点果蔬的甜香。",
            "当季水果切成小块摆满一盘，清甜多汁，看着就让人心情变好。",
            "小鱼、虾仁和贝肉堆成丰盛的一餐，值得庆祝的日子就该这样犒赏。"
        ])
        XCTAssertEqual(ItemCatalog.cleaners.map(\.detail), [
            "温和不刺激的海洋香皂，轻轻揉搓出细腻泡沫，把龟壳洗得干干净净。",
            "倒上一点就涌出满满泡泡，像在软绵绵的云朵里泡澡一样放松。",
            "从清洁到舒缓一步到位，让龟壳焕然一新、光洁如镜。"
        ])
        XCTAssertEqual(ItemCatalog.toys.map(\.detail), [
            "圆滚滚的彩色小皮球，轻轻一推就滚远，小龟追着它玩不肯撒手。",
            "轻巧的飞盘在空中划出弧线，最适合和主人你来我往地抛接。",
            "五颜六色的积木可以搭出小城堡，越玩越专注，怎么都玩不腻。",
            "把散落的拼图块拼成一幅完整的海洋画，既考验耐心又解压。",
            "握着手柄就能遥控小帆船破浪前行，在水面绕出一圈圈涟漪。",
            "迷你潜水艇会下潜再上浮，带小龟一起探索水面下的小秘密。"
        ])
        XCTAssertEqual(ItemCatalog.medicines.map(\.detail), [
            "专门为小龟配制的温和药剂，生病时服下能缓解不适、恢复元气。"
        ])
        XCTAssertTrue(ItemCatalog.allConsumables.allSatisfy { !$0.detail.isEmpty && $0.assetName == "item_\($0.id)" })
    }
```

2) 在 `testDecorationCatalogMatchesSpec` 中，把原有的 `symbolName` 断言保留，另在 `XCTAssertEqual(ItemCatalog.decorations.map(\.symbolName), ...)` 之前插入：

```swift
        XCTAssertEqual(ItemCatalog.decorations.map(\.detail), [
            "一串小贝壳随风轻碰、叮咚作响，窗边立刻有了海边的气息。",
            "画里是一只懒洋洋的海星，挂在墙上，像把一片阳光也带了进来。",
            "一小丛翠绿海草种在圆润的花盆里，给角落添上一抹生机。",
            "粉橘色的珊瑚小摆件，造型精致讨喜，是家里最亮眼的一抹红。",
            "散发柔和橘光的小夜灯，让夜晚的小窝更温暖、更安心。",
            "关灯后，点点星光铺满小屋，像睡在深海与银河之间。"
        ])
        XCTAssertEqual(ItemCatalog.decorations.map(\.assetName), [
            "item_shell_wind_chime", "item_starfish_painting", "item_seaweed_pot",
            "item_coral_ornament", "item_warm_night_light", "item_starlight_projector"
        ])
```

3) 在 `testMedicineCatalogMatchesSpec` 中，`XCTAssertEqual(ItemCatalog.aidCurrencyThreshold, 20)` 之后追加：

```swift
        XCTAssertEqual(ItemCatalog.hospitalDescription,
                       "专业又贴心的小龟诊所，医生会仔细检查身体，把健康照顾到最好。")
        XCTAssertEqual(ItemCatalog.hospitalAssetName, "item_hospital")
```

- [ ] **Step 2: 运行测试确认编译失败（`detail` / `assetName` 不存在）**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/ItemCatalogTests`
Expected: 编译失败，报 `value of type 'ConsumableItem' has no member 'detail'` 等。

- [ ] **Step 3: 修改 `ItemCatalog.swift` 加入字段与文案**

完整替换 `VirtualPet/VirtualPet/Domain/ItemCatalog.swift` 为：

```swift
import Foundation

nonisolated enum ItemKind: String, Codable, Equatable {
    case food, cleaner, toy, medicine
}

nonisolated struct ConsumableItem: Identifiable, Equatable {
    let id: String
    let name: String
    let price: Int
    let kind: ItemKind
    let categoryName: String
    let detail: String
    var satiety: Double = 0
    var cleanliness: Double = 0
    var mood: Double = 0
    /// 非数值类道具的固定效果文案（如药品）；为空时按数值效果拼接
    var effectNote: String = ""

    var effectText: String {
        if !effectNote.isEmpty { return effectNote }
        var parts: [String] = []
        if satiety > 0 { parts.append("饱食 +\(Int(satiety))") }
        if cleanliness > 0 { parts.append("清洁 +\(Int(cleanliness))") }
        if mood > 0 { parts.append("心情 +\(Int(mood))") }
        return parts.joined(separator: "、")
    }

    var assetName: String { "item_\(id)" }
}

nonisolated struct DecorationItem: Identifiable, Equatable {
    let id: String
    let name: String
    let price: Int
    let categoryName: String
    let detail: String
    let symbolName: String

    var assetName: String { "item_\(id)" }
}

nonisolated enum ItemCatalog {
    static let foods: [ConsumableItem] = [
        .init(id: "seaweed_seed", name: "海草种子", price: 3, kind: .food, categoryName: "零食",
              detail: "嫩绿的海草嫩芽，带着淡淡海风清香，最适合作为开胃小点心。", satiety: 10),
        .init(id: "small_shrimp", name: "小虾米", price: 4, kind: .food, categoryName: "零食",
              detail: "晒得酥脆的小虾米，咸香可口，小龟闻到香味就会凑过来。", satiety: 15, mood: 1),
        .init(id: "seaweed", name: "海草", price: 8, kind: .food, categoryName: "食物",
              detail: "新鲜采摘的宽叶海草，清爽又管饱，是日常餐桌上的可靠选择。", satiety: 30),
        .init(id: "turtle_food", name: "龟粮", price: 12, kind: .food, categoryName: "食物",
              detail: "营养均衡的配方龟粮，颗粒酥脆，还带着一点果蔬的甜香。", satiety: 40, mood: 3),
        .init(id: "fruit_platter", name: "水果拼盘", price: 25, kind: .food, categoryName: "大餐",
              detail: "当季水果切成小块摆满一盘，清甜多汁，看着就让人心情变好。", satiety: 50, mood: 8),
        .init(id: "seafood_feast", name: "海鲜大餐", price: 60, kind: .food, categoryName: "大餐",
              detail: "小鱼、虾仁和贝肉堆成丰盛的一餐，值得庆祝的日子就该这样犒赏。", satiety: 80, mood: 15)
    ]

    static let cleaners: [ConsumableItem] = [
        .init(id: "soap", name: "普通香皂", price: 6, kind: .cleaner, categoryName: "清洁用品",
              detail: "温和不刺激的海洋香皂，轻轻揉搓出细腻泡沫，把龟壳洗得干干净净。", cleanliness: 30),
        .init(id: "bubble_bath", name: "泡泡浴液", price: 15, kind: .cleaner, categoryName: "清洁用品",
              detail: "倒上一点就涌出满满泡泡，像在软绵绵的云朵里泡澡一样放松。", cleanliness: 50, mood: 5),
        .init(id: "spa_package", name: "SPA 套餐", price: 40, kind: .cleaner, categoryName: "清洁用品",
              detail: "从清洁到舒缓一步到位，让龟壳焕然一新、光洁如镜。", cleanliness: 100, mood: 10)
    ]

    static let toys: [ConsumableItem] = [
        .init(id: "ball", name: "皮球", price: 10, kind: .toy, categoryName: "运动玩具",
              detail: "圆滚滚的彩色小皮球，轻轻一推就滚远，小龟追着它玩不肯撒手。", mood: 35),
        .init(id: "frisbee", name: "飞盘", price: 16, kind: .toy, categoryName: "运动玩具",
              detail: "轻巧的飞盘在空中划出弧线，最适合和主人你来我往地抛接。", mood: 45),
        .init(id: "blocks", name: "积木", price: 20, kind: .toy, categoryName: "益智玩具",
              detail: "五颜六色的积木可以搭出小城堡，越玩越专注，怎么都玩不腻。", mood: 50),
        .init(id: "puzzle", name: "拼图", price: 28, kind: .toy, categoryName: "益智玩具",
              detail: "把散落的拼图块拼成一幅完整的海洋画，既考验耐心又解压。", mood: 60),
        .init(id: "rc_sailboat", name: "遥控帆船", price: 40, kind: .toy, categoryName: "模型玩具",
              detail: "握着手柄就能遥控小帆船破浪前行，在水面绕出一圈圈涟漪。", mood: 70),
        .init(id: "rc_submarine", name: "遥控潜水艇", price: 55, kind: .toy, categoryName: "模型玩具",
              detail: "迷你潜水艇会下潜再上浮，带小龟一起探索水面下的小秘密。", mood: 85)
    ]

    static let decorations: [DecorationItem] = [
        .init(id: "shell_wind_chime", name: "贝壳风铃", price: 30, categoryName: "挂饰",
              detail: "一串小贝壳随风轻碰、叮咚作响，窗边立刻有了海边的气息。", symbolName: "bell.fill"),
        .init(id: "starfish_painting", name: "海星挂画", price: 50, categoryName: "挂饰",
              detail: "画里是一只懒洋洋的海星，挂在墙上，像把一片阳光也带了进来。", symbolName: "star.fill"),
        .init(id: "seaweed_pot", name: "海草盆栽", price: 40, categoryName: "摆件",
              detail: "一小丛翠绿海草种在圆润的花盆里，给角落添上一抹生机。", symbolName: "leaf.fill"),
        .init(id: "coral_ornament", name: "珊瑚摆件", price: 80, categoryName: "摆件",
              detail: "粉橘色的珊瑚小摆件，造型精致讨喜，是家里最亮眼的一抹红。", symbolName: "crown.fill"),
        .init(id: "warm_night_light", name: "暖光小夜灯", price: 60, categoryName: "氛围",
              detail: "散发柔和橘光的小夜灯，让夜晚的小窝更温暖、更安心。", symbolName: "lightbulb.fill"),
        .init(id: "starlight_projector", name: "星空投影灯", price: 100, categoryName: "氛围",
              detail: "关灯后，点点星光铺满小屋，像睡在深海与银河之间。", symbolName: "sparkles")
    ]

    static let medicines: [ConsumableItem] = [
        .init(
            id: "cold_medicine",
            name: "感冒药",
            price: 20,
            kind: .medicine,
            categoryName: "药品",
            detail: "专门为小龟配制的温和药剂，生病时服下能缓解不适、恢复元气。",
            effectNote: "治愈生病，健康恢复到 60（仅生病时可用）"
        )
    ]

    /// 医疗常量：药品与宠物医院的治疗后健康值
    static let coldMedicineID = "cold_medicine"
    static let medicineHealth = 60.0
    static let hospitalName = "宠物医院"
    static let hospitalFee = 30
    static let hospitalHealth = 80.0
    static let hospitalDetail = "立即治愈生病，健康恢复到 80（仅生病时可用）"
    static let hospitalDescription = "专业又贴心的小龟诊所，医生会仔细检查身体，把健康照顾到最好。"
    static let hospitalAssetName = "item_hospital"
    /// 求助兜底：贝壳低于该值时可免费求助一次
    static let aidCurrencyThreshold = 20
    static let aidHealth = 60.0

    static let allConsumables: [ConsumableItem] = foods + cleaners + toys + medicines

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

- [ ] **Step 4: 运行单测确认通过（全部 119 个；本任务只改数据层，UI 仍可编译）**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests`
Expected: `** TEST SUCCEEDED **`，119 个用例 0 失败。

- [ ] **Step 5: 提交**

```bash
git add VirtualPet/VirtualPet/Domain/ItemCatalog.swift VirtualPet/VirtualPetTests/ItemCatalogTests.swift
git commit -m "feat(shop): 商品目录补充详情文案与商品美术资源名"
```

---

### Task 2: 生成 23 张商品美术素材、用户确认后归档入库并登记

按规格 §5 用 6 张 2×2 套图生产 23 张 1024×1024 RGBA 透明底 PNG。**背景统一用纯蓝 `#3D7EA6`**（暖色商品对比强、且不触发 `cutout_background.py` 的绿幕去溢色逻辑，避免海草等绿色主体被误抠）。**用户看图确认前不得写入 `art/items/`、不得导入 `Assets.xcassets`、不得更新 `docs/art-assets.md` 完成态**。

**Files:**
- Create: `tools/slice_item_sheet.py`
- Create: `art/items/item_<id>_v1.png`（23 张，用户确认后）
- Create: `VirtualPet/VirtualPet/Assets.xcassets/item_<id>.imageset/`（23 个，用户确认后）
- Create: `vibe_images/item_sheet*_<时间戳>_<哈希>.png`（源图与去水印编辑版留档，只读）
- Modify: `docs/art-assets.md`
- Test: `VirtualPet/VirtualPetTests/ItemCatalogTests.swift`

- [ ] **Step 1: 新建切片脚本 `tools/slice_item_sheet.py`**

写入 `tools/slice_item_sheet.py`（内容完整如下）：

```python
#!/usr/bin/env python3
"""把 2×2 商品套图切 4 格并放大为 1024×1024 RGBA 商品图（PIL）。

用法：python3 tools/slice_item_sheet.py <已抠透明底的套图.png> <输出目录> <左上id> <右上id> <左下id> <右下id>
输出：<输出目录>/item_<id>_v1.png；顺序：左上 → 右上 → 左下 → 右下；每格 512×512 用 LANCZOS 放大到 1024×1024。
id 传 `-` 表示该格留空跳过。
"""
import os
import sys

from PIL import Image

FRAME_SIZE = 1024


def main():
    args = sys.argv[1:]
    if len(args) < 6:
        print(__doc__)
        sys.exit(1)
    src_path, out_dir = args[0], args[1]
    names = args[2:6]
    sheet = Image.open(src_path).convert("RGBA")
    half_w, half_h = sheet.width // 2, sheet.height // 2
    boxes = [
        (0, 0, half_w, half_h),
        (half_w, 0, sheet.width, half_h),
        (0, half_h, half_w, sheet.height),
        (half_w, half_h, sheet.width, sheet.height),
    ]
    os.makedirs(out_dir, exist_ok=True)
    for name, box in zip(names, boxes):
        if name == "-":
            continue
        frame = sheet.crop(box).resize((FRAME_SIZE, FRAME_SIZE), Image.LANCZOS)
        path = os.path.join(out_dir, f"item_{name}_v1.png")
        frame.save(path)
        print(f"item_{name}_v1.png", frame.size, frame.mode, frame.getchannel("A").getbbox())


if __name__ == "__main__":
    main()
```

运行 `chmod +x tools/slice_item_sheet.py`。

- [ ] **Step 2: 用 ImageGen 生成 6 张 2×2 套图（原始源图留档 `vibe_images/`）**

统一风格参考图（每次调用都传）：`art/scenes/home_lv1_v1.png`、`art/concepts/turtle_chibi_base_v2.png`（`images` 参数最多 3 张）。尺寸一律 `1024x1024`。每次生成后立即把 ImageGen 返回的图片复制到 `vibe_images/`（只读存档，不改原图）：

```bash
cp "<ImageGen返回的源图绝对路径>" "vibe_images/item_sheet<N>_<name>_$(date +%s%3N)_$(shasum -a 256 "<ImageGen返回的源图绝对路径>" | cut -c1-8).png"
```

统一后缀（拼接在每个 prompt 末尾）：

```text
Style: cozy warm 3D clay toy render, soft matte clay texture, gentle studio lighting, pastel warm colors, storybook mobile game asset, same style as the reference images. Layout: one 2x2 grid of four separate objects, equal quadrants with wide even spacing, each object centered inside its own quadrant and fully visible, no object touching or crossing the center lines. Background: perfectly flat uniform solid blue (#3D7EA6) across the entire image, chroma-key style, no gradient, no texture, no cast shadows, no floor, no dividing lines, no frames, no text, no labels, no watermark, no turtle character.
```

各套图 prompt（`name` 参数固定如下；`<...>` 四格内容描述替换进对应象限句子）：

1) `name: "item_sheet1_food_v1"`

```text
Top-left: a small pile of rounded grass-green seaweed seeds with two tiny sprouts on top. Top-right: a small pile of pinkish-orange dried baby shrimp, crispy texture. Bottom-left: a bundle of fresh bright green wide-leaf seaweed with leaves spread out. Bottom-right: a small bowl of light-brown round turtle food pellets with colorful fruit and veggie bits. <统一后缀>
```

2) `name: "item_sheet2_care_v1"`

```text
Top-left: a round plate full of colorful cut fruits like watermelon, apple and kiwi. Top-right: a generous plate of seafood feast with small fish, shrimp and scallops piled up. Bottom-left: a rounded cream-white bar of soap with soft foam on top. Bottom-right: a pale blue bubble bath bottle with colorful bubbles floating out of the cap. <统一后缀>
```

3) `name: "item_sheet3_play_v1"`

```text
Top-left: a spa care set with small lotion bottles, a neatly folded towel and a tiny flower. Top-right: a round colorful striped small rubber ball with glossy highlight. Bottom-left: a bright colored round frisbee disc, slightly tilted. Bottom-right: a small tower stacked from colorful wooden toy blocks. <统一后缀>
```

4) `name: "item_sheet4_models_v1"`

```text
Top-left: ocean-themed jigsaw puzzle pieces, a few pieces fitted together and some scattered. Top-right: a mini remote-control sailboat with white sail, wooden hull and a small remote controller. Bottom-left: a chubby yellow mini submarine toy with portholes and a propeller. Bottom-right: a small medicine bottle with two capsules and a light blue label. <统一后缀>
```

5) `name: "item_sheet5_decor_v1"`

```text
Top-left: a wind chime made of a string of cream-white and pink small shells, hanging loop on top and strings below. Top-right: a wooden framed painting of a lazy orange starfish on a light blue sea background. Bottom-left: a round ceramic pot with a bunch of bright green seaweed. Bottom-right: a pink-orange antler coral ornament on a small base. <统一后缀>
```

6) `name: "item_sheet6_ambience_v1"`

```text
Top-left: a chubby warm night light lamp glowing soft orange light. Top-right: a round starry sky projector lamp with moon and star patterns and tiny stars around it. Bottom-left: a chubby warm little pet clinic building with a heart and cross sign on the signboard. Bottom-right: leave this quadrant completely empty, only the flat solid blue background. <统一后缀>
```

生成后逐张 `Read` 检查：四格等分不串画、无分隔线/边框、背景为纯蓝平涂、主体完整无文字。不合格的单张重生成或用 ImageGen 编辑修复后再进入下一步。

- [ ] **Step 3: ImageGen 编辑去「AI 生成」水印，并把去水印版留档 `vibe_images/`**

对每张套图调用 ImageGen 编辑（`images` 只传该套图，`size: "1024x1024"`），prompt 固定：

```text
Remove only the "AI 生成" watermark text and logo from the image, restoring the flat solid blue background behind it. Keep every object, its shape, position, lighting, colors and the rest of the image completely unchanged. Do not add anything. Do not add any new text or watermark.
```

（套图 6 右下为空背景，水印通常在右下角，天然不压主体；套图 1–5 水印若压在右下格主体上，编辑后检查主体细节是否完整。）把编辑版复制到 `vibe_images/`：

```bash
cp "<编辑后返回的源图绝对路径>" "vibe_images/item_sheet<N>_<name>_clean_$(date +%s%3N)_$(shasum -a 256 "<编辑后返回的源图绝对路径>" | cut -c1-8).png"
```

逐张 `Read` 确认水印已消失、主体未变形。

- [ ] **Step 4: 抠透明底并切片到暂存目录 `/tmp/virtualpet_items_v1/`**

对 6 张去水印套图（`clean` 版）依次执行（以套图 1 为例；套图 6 右下格传 `-`）：

```bash
mkdir -p /tmp/virtualpet_items_v1
python3 tools/cutout_background.py "vibe_images/item_sheet1_food_clean_<实际文件名>.png" "/tmp/virtualpet_items_v1/sheet1_alpha.png" 48
python3 tools/slice_item_sheet.py "/tmp/virtualpet_items_v1/sheet1_alpha.png" /tmp/virtualpet_items_v1 seaweed_seed small_shrimp seaweed turtle_food
```

六条切片命令的 id 顺序（左上 右上 左下 右下）：

| 套图 | id 顺序 |
|------|---------|
| 1 | `seaweed_seed small_shrimp seaweed turtle_food` |
| 2 | `fruit_platter seafood_feast soap bubble_bath` |
| 3 | `spa_package ball frisbee blocks` |
| 4 | `puzzle rc_sailboat rc_submarine cold_medicine` |
| 5 | `shell_wind_chime starfish_painting seaweed_pot coral_ornament` |
| 6 | `warm_night_light starlight_projector hospital -` |

抠图自检与兜底：
- 用下面的脚本检查每张切片透明像素比例与主体 bbox（主体应完整、不贴边）；并 `Read` 抽查抠图后的整张套图 `/tmp/virtualpet_items_v1/sheetN_alpha.png` 是否有蓝色残底、透明洞（抠穿主体）
- 若残留蓝色背景斑块（背景非均匀平涂）：先对 `clean` 源图做一次 ImageGen 编辑，把 prompt 改为「Replace the entire background with perfectly flat uniform solid blue #3D7EA6, remove all shadows and gradients, keep all objects unchanged」，存为新的 `clean2` 源图到 `vibe_images/` 后重跑
- 若主体被抠穿或边缘缺失（容差过大）：把容差从 48 降到 30 重跑该张；仍不合格则单独重新生成该商品
- 单格构图不合格：可单独用 ImageGen 生成该商品（同统一后缀，四格改为单主体居中），存源图到 `vibe_images/` 后去水印 → 抠图 → 用 PIL 居中补成 1024×1024 透明底 `item_<id>_v1.png` 放入暂存目录

核验脚本：

```bash
python3 - <<'PY'
import glob
from PIL import Image
expected = [
 "seaweed_seed","small_shrimp","seaweed","turtle_food","fruit_platter","seafood_feast",
 "soap","bubble_bath","spa_package","ball","frisbee","blocks","puzzle","rc_sailboat",
 "rc_submarine","cold_medicine","shell_wind_chime","starfish_painting","seaweed_pot",
 "coral_ornament","warm_night_light","starlight_projector","hospital"
]
missing = [n for n in expected if not glob.glob(f"/tmp/virtualpet_items_v1/item_{n}_v1.png")]
print("missing:", missing)
for n in expected:
    p = f"/tmp/virtualpet_items_v1/item_{n}_v1.png"
    im = Image.open(p)
    a = im.getchannel("A")
    hist = a.histogram()
    total = im.width * im.height
    print(n, im.size, im.mode, f"transparent={hist[0]/total:.2%}", "bbox=", a.getbbox())
PY
```

Expected: `missing: []`；每张都是 `(1024, 1024) RGBA`，`transparent` 不低于约 35%，bbox 完整在画布内且不贴满四边。

生成一张预览拼图（5 列，浅奶油底）供用户确认：

```bash
python3 - <<'PY'
from PIL import Image
names = [
 "seaweed_seed","small_shrimp","seaweed","turtle_food","fruit_platter","seafood_feast",
 "soap","bubble_bath","spa_package","ball","frisbee","blocks","puzzle","rc_sailboat",
 "rc_submarine","cold_medicine","shell_wind_chime","starfish_painting","seaweed_pot",
 "coral_ornament","warm_night_light","starlight_projector","hospital"
]
cell, cols = 256, 5
rows = (len(names) + cols - 1) // cols
canvas = Image.new("RGB", (cols * cell, rows * cell), (250, 244, 230))
for i, name in enumerate(names):
    im = Image.open(f"/tmp/virtualpet_items_v1/item_{name}_v1.png").convert("RGBA").resize((cell, cell), Image.LANCZOS)
    bg = Image.new("RGBA", (cell, cell), (250, 244, 230, 255))
    bg.alpha_composite(im)
    canvas.paste(bg.convert("RGB"), ((i % cols) * cell, (i // cols) * cell))
canvas.save("/tmp/virtualpet_items_v1/_preview_contact.png")
print("saved /tmp/virtualpet_items_v1/_preview_contact.png", canvas.size)
PY
```

- [ ] **Step 5: 用户看图确认（硬门禁，禁止跳过）**

把 `/tmp/virtualpet_items_v1/_preview_contact.png`（以及按需的原图 / 个别单品图）展示给用户，说明画风、抠图与 23 项对应关系，等待用户明确确认（「没问题 / 确认」）。**用户确认前禁止执行 Step 6 及之后步骤；若用户提出修改，按反馈重生成 / 编辑对应素材并重新确认。**

- [ ] **Step 6: 归档 `art/items/` 并导入 23 个 imageset（用户确认后）**

```bash
mkdir -p art/items
for id in seaweed_seed small_shrimp seaweed turtle_food fruit_platter seafood_feast soap bubble_bath spa_package ball frisbee blocks puzzle rc_sailboat rc_submarine cold_medicine shell_wind_chime starfish_painting seaweed_pot coral_ornament warm_night_light starlight_projector hospital; do
  cp "/tmp/virtualpet_items_v1/item_${id}_v1.png" "art/items/item_${id}_v1.png"
  set="VirtualPet/VirtualPet/Assets.xcassets/item_${id}.imageset"
  mkdir -p "$set"
  cp "art/items/item_${id}_v1.png" "$set/item_${id}.png"
  cat > "$set/Contents.json" <<EOF
{
  "images" : [
    {
      "filename" : "item_${id}.png",
      "idiom" : "universal"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
EOF
done
```

校验（归档素材与入库文件一致、无旧文件被改）：

```bash
ls art/items | wc -l
ls -d VirtualPet/VirtualPet/Assets.xcassets/*.imageset | wc -l
for id in seaweed_seed small_shrimp seaweed turtle_food fruit_platter seafood_feast soap bubble_bath spa_package ball frisbee blocks puzzle rc_sailboat rc_submarine cold_medicine shell_wind_chime starfish_painting seaweed_pot coral_ornament warm_night_light starlight_projector hospital; do
  a=$(shasum -a 256 "art/items/item_${id}_v1.png" | cut -d' ' -f1)
  b=$(shasum -a 256 "VirtualPet/VirtualPet/Assets.xcassets/item_${id}.imageset/item_${id}.png" | cut -d' ' -f1)
  [ "$a" = "$b" ] || echo "MISMATCH $id"
done
sips -g pixelWidth -g pixelHeight -g hasAlpha art/items/item_hospital_v1.png
```

Expected: `art/items` 23 个文件；imageset 总数 **156**；无 `MISMATCH`；`pixelWidth 1024 / pixelHeight 1024 / hasAlpha yes`。

- [ ] **Step 7: 新增素材入库单测（写失败测试 → 通过）**

在 `VirtualPet/VirtualPetTests/ItemCatalogTests.swift` 顶部 `import XCTest` 后加一行 `import UIKit`，并在类末尾追加：

```swift
    func testItemArtAssetsExistInCatalog() {
        let names = ItemCatalog.allConsumables.map(\.assetName)
            + ItemCatalog.decorations.map(\.assetName)
            + [ItemCatalog.hospitalAssetName]
        XCTAssertEqual(names.count, 23)
        XCTAssertEqual(Set(names).count, 23)
        for name in names {
            XCTAssertNotNil(UIImage(named: name), "缺少商品美术 imageset：\(name)")
        }
    }
```

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/ItemCatalogTests`
Expected: `** TEST SUCCEEDED **`（9 个用例通过）。

- [ ] **Step 8: 更新 `docs/art-assets.md`**

1) 在 `## 应用图标（art/icons/）` 之前插入新章节（源图列填入 Step 3 实际留档的 `vibe_images/` 去水印文件名，全部 23 行都填实际文件名）：

```markdown
## 商品美术（23 张，2026-12-17）

每张为 1024×1024 RGBA 透明底 PNG，由 6 张 2×2 生成套图经去「AI 生成」水印 + `tools/cutout_background.py` 抠透明底 + `tools/slice_item_sheet.py` 切片放大生成；归档命名 `item_<商品id>_v1.png`，App imageset 名为 `item_<商品id>`（含 `item_hospital`）；画风为暖色 3D 黏土 / 玩具质感。

| imageset | 归档文件（art/items/） | 内容 | 源图（vibe_images/） | 状态 |
|----------|------------------------|------|----------------------|------|
| `item_seaweed_seed` | `item_seaweed_seed_v1.png` | 海草种子：一撮草绿色圆润种子，顶部冒出两片嫩芽 | `item_sheet1_food_clean_<实际>.png` | 待人工验收（v1） |
| `item_small_shrimp` | `item_small_shrimp_v1.png` | 小虾米：一小堆粉橘色小虾米，干燥酥脆 | `item_sheet1_food_clean_<实际>.png` | 待人工验收（v1） |
| `item_seaweed` | `item_seaweed_v1.png` | 海草：一束新鲜翠绿的宽叶海草，叶片舒展 | `item_sheet1_food_clean_<实际>.png` | 待人工验收（v1） |
| `item_turtle_food` | `item_turtle_food_v1.png` | 龟粮：一小碗浅棕色圆粒龟粮，点缀果蔬色颗粒 | `item_sheet1_food_clean_<实际>.png` | 待人工验收（v1） |
| `item_fruit_platter` | `item_fruit_platter_v1.png` | 水果拼盘：圆盘上摆满切块水果，色彩缤纷 | `item_sheet2_care_clean_<实际>.png` | 待人工验收（v1） |
| `item_seafood_feast` | `item_seafood_feast_v1.png` | 海鲜大餐：大盘海鲜（小鱼、虾仁、贝肉）堆叠，丰盛诱人 | `item_sheet2_care_clean_<实际>.png` | 待人工验收（v1） |
| `item_soap` | `item_soap_v1.png` | 普通香皂：奶白色圆角香皂，表面带细腻泡沫 | `item_sheet2_care_clean_<实际>.png` | 待人工验收（v1） |
| `item_bubble_bath` | `item_bubble_bath_v1.png` | 泡泡浴液：淡蓝色泡泡浴液瓶，瓶口飘出几颗彩色泡泡 | `item_sheet2_care_clean_<实际>.png` | 待人工验收（v1） |
| `item_spa_package` | `item_spa_package_v1.png` | SPA 套餐：洗护瓶、叠好的毛巾与一朵小花 | `item_sheet3_play_clean_<实际>.png` | 待人工验收（v1） |
| `item_ball` | `item_ball_v1.png` | 皮球：彩色条纹小皮球，圆滚滚带高光 | `item_sheet3_play_clean_<实际>.png` | 待人工验收（v1） |
| `item_frisbee` | `item_frisbee_v1.png` | 飞盘：亮色圆形飞盘，微微倾斜带动感 | `item_sheet3_play_clean_<实际>.png` | 待人工验收（v1） |
| `item_blocks` | `item_blocks_v1.png` | 积木：几块彩色木质积木堆叠成小塔 | `item_sheet3_play_clean_<实际>.png` | 待人工验收（v1） |
| `item_puzzle` | `item_puzzle_v1.png` | 拼图：散落并已拼合几块的海洋图案拼图 | `item_sheet4_models_clean_<实际>.png` | 待人工验收（v1） |
| `item_rc_sailboat` | `item_rc_sailboat_v1.png` | 遥控帆船：迷你遥控帆船，白色船帆配木色船身与小遥控器 | `item_sheet4_models_clean_<实际>.png` | 待人工验收（v1） |
| `item_rc_submarine` | `item_rc_submarine_v1.png` | 遥控潜水艇：圆润的黄色迷你潜水艇模型，带舷窗与螺旋桨 | `item_sheet4_models_clean_<实际>.png` | 待人工验收（v1） |
| `item_cold_medicine` | `item_cold_medicine_v1.png` | 感冒药：小药瓶配两粒胶囊，浅蓝标签 | `item_sheet4_models_clean_<实际>.png` | 待人工验收（v1） |
| `item_shell_wind_chime` | `item_shell_wind_chime_v1.png` | 贝壳风铃：奶白与粉色小贝壳串成的风铃，顶部挂环、下垂铃绳 | `item_sheet5_decor_clean_<实际>.png` | 待人工验收（v1） |
| `item_starfish_painting` | `item_starfish_painting_v1.png` | 海星挂画：木质画框里画着一只橘色海星，背景浅蓝海水 | `item_sheet5_decor_clean_<实际>.png` | 待人工验收（v1） |
| `item_seaweed_pot` | `item_seaweed_pot_v1.png` | 海草盆栽：圆润陶盆里种着一丛翠绿海草 | `item_sheet5_decor_clean_<实际>.png` | 待人工验收（v1） |
| `item_coral_ornament` | `item_coral_ornament_v1.png` | 珊瑚摆件：粉橘色鹿角珊瑚造型小摆件，带底座 | `item_sheet5_decor_clean_<实际>.png` | 待人工验收（v1） |
| `item_warm_night_light` | `item_warm_night_light_v1.png` | 暖光小夜灯：圆润小夜灯，灯罩透出柔和橘色暖光 | `item_sheet6_ambience_clean_<实际>.png` | 待人工验收（v1） |
| `item_starlight_projector` | `item_starlight_projector_v1.png` | 星空投影灯：圆球形星空投影灯，灯身带星月图案，周围点缀小星星 | `item_sheet6_ambience_clean_<实际>.png` | 待人工验收（v1） |
| `item_hospital` | `item_hospital_v1.png` | 宠物医院：圆润暖色小诊所建筑，门牌带爱心与十字标识 | `item_sheet6_ambience_clean_<实际>.png` | 待人工验收（v1） |
```

2) 在 `## 接入 App` 段落：
   - 把「共 133 个 imageset」改为「共 156 个 imageset」，并在「`launch_mascot`」前插入「23 个商品美术 imageset（`item_<商品id>`，16 消耗品 + 6 装饰品 + `item_hospital`）」；
   - 在「App 采用版本：…启动屏素材 v1（待人工验收）。」末尾追加「；商品美术 23 张 v1（待人工验收）」。

- [ ] **Step 9: 提交**

```bash
git add tools/slice_item_sheet.py art/items VirtualPet/VirtualPet/Assets.xcassets vibe_images docs/art-assets.md VirtualPet/VirtualPetTests/ItemCatalogTests.swift
git commit -m "feat(assets): 新增 23 张商品美术素材并入库登记"
```

（提交前 `git status` 核对未包含 `DerivedData`、`xcuserdata`、`.DS_Store`。）

---

### Task 3: 商店卡片美术化、详情弹层、二次确认与复用页面改造

新增 `GameItemArt` 与 `ShopDetailSheet.swift`；改造商店 / 背包卡片、道具选择面板、宠物页装饰品展示；删除 `symbolName` 与 `ConsumableItem.symbolName`；补充 `ShopDetailTests`。

**Files:**
- Modify: `VirtualPet/VirtualPet/Support/GameComponents.swift`
- Modify: `VirtualPet/VirtualPet/Support/ItemPresentation.swift`
- Modify: `VirtualPet/VirtualPet/Domain/ItemCatalog.swift`（删除 `DecorationItem.symbolName` 字段与 6 处 `symbolName:` 参数）
- Create: `VirtualPet/VirtualPet/Features/Shop/ShopDetailSheet.swift`
- Modify: `VirtualPet/VirtualPet/Features/Shop/ShopView.swift`
- Modify: `VirtualPet/VirtualPet/Features/Pet/ItemPickerSheet.swift`
- Modify: `VirtualPet/VirtualPet/Features/Pet/PetHomeView.swift`
- Test: `VirtualPet/VirtualPetTests/ItemCatalogTests.swift`
- Test: `VirtualPet/VirtualPetTests/ShopDetailTests.swift`

- [ ] **Step 1: 编写 `ShopDetailTests.swift`（先失败）**

新建 `VirtualPet/VirtualPetTests/ShopDetailTests.swift`：

```swift
import XCTest
@testable import VirtualPet

final class ShopDetailTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeStore() -> GameStore {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.lastUpdatedAt = base
        return GameStore(clock: TestClock(base), repository: InMemorySaveRepository(.loaded(saved)))
    }

    func testDetailTargetExposesCopyAndAssets() {
        let seed = ShopDetailTarget.consumable(ItemCatalog.foods[0])
        XCTAssertEqual(seed.id, "consumable-seaweed_seed")
        XCTAssertEqual(seed.name, "海草种子")
        XCTAssertEqual(seed.categoryName, "零食")
        XCTAssertEqual(seed.effectText, "饱食 +10")
        XCTAssertEqual(seed.detailText, "嫩绿的海草嫩芽，带着淡淡海风清香，最适合作为开胃小点心。")
        XCTAssertEqual(seed.price, 3)
        XCTAssertEqual(seed.assetName, "item_seaweed_seed")

        let chime = ShopDetailTarget.decoration(ItemCatalog.decorations[0])
        XCTAssertEqual(chime.id, "decoration-shell_wind_chime")
        XCTAssertEqual(chime.name, "贝壳风铃")
        XCTAssertEqual(chime.categoryName, "装饰品·挂饰")
        XCTAssertEqual(chime.effectText, "纯外观展示")
        XCTAssertEqual(chime.detailText, "一串小贝壳随风轻碰、叮咚作响，窗边立刻有了海边的气息。")
        XCTAssertEqual(chime.price, 30)
        XCTAssertEqual(chime.assetName, "item_shell_wind_chime")

        let hospital = ShopDetailTarget.hospital
        XCTAssertEqual(hospital.id, "hospital")
        XCTAssertEqual(hospital.name, "宠物医院")
        XCTAssertEqual(hospital.categoryName, "医院服务")
        XCTAssertEqual(hospital.effectText, ItemCatalog.hospitalDetail)
        XCTAssertEqual(hospital.detailText, ItemCatalog.hospitalDescription)
        XCTAssertEqual(hospital.price, 30)
        XCTAssertEqual(hospital.assetName, "item_hospital")
    }

    func testPurchaseConfirmDescribesCostAndOnlyChargesOnPrimary() {
        let store = makeStore()
        let config = ShopPurchaseConfirm.config(for: .consumable(ItemCatalog.foods[0]), store: store)
        XCTAssertEqual(config.title, "确认购买「海草种子」？")
        XCTAssertEqual(config.message, "花费 3 贝壳（当前 100 贝壳）\n饱食 +10")
        XCTAssertEqual(config.primaryTitle, "购买")
        XCTAssertEqual(config.secondaryTitle, "取消")
        XCTAssertEqual(store.state?.currency, 100)
        XCTAssertEqual(store.state?.inventory["seaweed_seed"] ?? 0, 0)

        config.onPrimary()
        XCTAssertEqual(store.state?.currency, 97)
        XCTAssertEqual(store.state?.inventory["seaweed_seed"], 1)
    }

    func testDecorationAndHospitalConfirmCopy() {
        let store = makeStore()
        let decorationConfig = ShopPurchaseConfirm.config(for: .decoration(ItemCatalog.decorations[0]), store: store)
        XCTAssertEqual(decorationConfig.title, "确认购买「贝壳风铃」？")
        XCTAssertEqual(decorationConfig.message, "花费 30 贝壳（当前 100 贝壳）\n纯外观展示")
        XCTAssertEqual(decorationConfig.primaryTitle, "购买")

        let hospitalConfig = ShopPurchaseConfirm.config(for: .hospital, store: store)
        XCTAssertEqual(hospitalConfig.title, "确认前往宠物医院？")
        XCTAssertEqual(hospitalConfig.message, "花费 30 贝壳（当前 100 贝壳）\n\(ItemCatalog.hospitalDetail)")
        XCTAssertEqual(hospitalConfig.primaryTitle, "确认")

        ShopPurchaseConfirm.performPurchase(.hospital, store: store)
        XCTAssertEqual(store.state?.currency, 100)
        ShopPurchaseConfirm.performPurchase(.decoration(ItemCatalog.decorations[0]), store: store)
        XCTAssertEqual(store.state?.currency, 70)
        XCTAssertEqual(store.state?.ownedDecorations, ["shell_wind_chime"])
    }
}
```

- [ ] **Step 2: 运行确认编译失败（`ShopDetailTarget` 未定义）**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/ShopDetailTests`
Expected: 编译失败，报 `cannot find 'ShopDetailTarget' in scope`。

- [ ] **Step 3: 在 `GameComponents.swift` 新增 `GameItemArt`**

在 `VirtualPet/VirtualPet/Support/GameComponents.swift` 的 `// MARK: - 按压缩放` 之前插入：

```swift
// MARK: - 商品美术缩略图

/// 商品美术图（透明底 PNG + 浅色圆角底）
struct GameItemArt: View {
    let assetName: String
    var tint: Color = GameTheme.primary
    var size: CGFloat = 44

    var body: some View {
        Image(assetName)
            .resizable()
            .scaledToFit()
            .padding(size * 0.08)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                    .fill(tint.opacity(0.18))
            )
            .accessibilityHidden(true)
    }
}
```

- [ ] **Step 4: 新建 `ShopDetailSheet.swift`**

写入 `VirtualPet/VirtualPet/Features/Shop/ShopDetailSheet.swift`（完整内容）：

```swift
import SwiftUI

enum ShopDetailTarget: Identifiable, Equatable {
    case consumable(ConsumableItem)
    case decoration(DecorationItem)
    case hospital

    var id: String {
        switch self {
        case .consumable(let item): return "consumable-\(item.id)"
        case .decoration(let item): return "decoration-\(item.id)"
        case .hospital: return "hospital"
        }
    }

    var name: String {
        switch self {
        case .consumable(let item): return item.name
        case .decoration(let item): return item.name
        case .hospital: return ItemCatalog.hospitalName
        }
    }

    var categoryName: String {
        switch self {
        case .consumable(let item): return item.categoryName
        case .decoration(let item): return "装饰品·\(item.categoryName)"
        case .hospital: return "医院服务"
        }
    }

    var effectText: String {
        switch self {
        case .consumable(let item): return item.effectText
        case .decoration: return "纯外观展示"
        case .hospital: return ItemCatalog.hospitalDetail
        }
    }

    var detailText: String {
        switch self {
        case .consumable(let item): return item.detail
        case .decoration(let item): return item.detail
        case .hospital: return ItemCatalog.hospitalDescription
        }
    }

    var price: Int {
        switch self {
        case .consumable(let item): return item.price
        case .decoration(let item): return item.price
        case .hospital: return ItemCatalog.hospitalFee
        }
    }

    var assetName: String {
        switch self {
        case .consumable(let item): return item.assetName
        case .decoration(let item): return item.assetName
        case .hospital: return ItemCatalog.hospitalAssetName
        }
    }

    var tint: Color {
        switch self {
        case .consumable(let item): return item.tint
        case .decoration: return GameTheme.lilac
        case .hospital: return GameTheme.danger
        }
    }
}

struct ShopDetailSelection: Identifiable {
    let target: ShopDetailTarget
    let allowsPurchase: Bool

    var id: String { "\(target.id)-\(allowsPurchase)" }
}

enum ShopPurchaseConfirm {
    static func config(for target: ShopDetailTarget, store: GameStore) -> GameDialogConfig {
        let currency = store.state?.currency ?? 0
        let title: String
        let primaryTitle: String
        switch target {
        case .hospital:
            title = "确认前往宠物医院？"
            primaryTitle = "确认"
        case .consumable, .decoration:
            title = "确认购买「\(target.name)」？"
            primaryTitle = "购买"
        }
        return GameDialogConfig(
            title: title,
            message: "花费 \(target.price) 贝壳（当前 \(currency) 贝壳）\n\(target.effectText)",
            primaryTitle: primaryTitle,
            secondaryTitle: "取消",
            onPrimary: { performPurchase(target, store: store) }
        )
    }

    static func performPurchase(_ target: ShopDetailTarget, store: GameStore) {
        switch target {
        case .consumable(let item):
            _ = store.buyConsumable(itemID: item.id)
        case .decoration(let item):
            _ = store.buyDecoration(itemID: item.id)
        case .hospital:
            _ = store.goHospital()
        }
    }
}

struct ShopDetailSheet: View {
    let target: ShopDetailTarget
    let store: GameStore
    let allowsPurchase: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var showConfirm = false

    private var currency: Int { store.state?.currency ?? 0 }
    private var inventoryCount: Int {
        guard case .consumable(let item) = target else { return 0 }
        return store.state?.inventory[item.id] ?? 0
    }
    private var ownedDecoration: Bool {
        guard case .decoration(let item) = target else { return false }
        return store.state?.ownedDecorations.contains(item.id) ?? false
    }
    private var canPurchase: Bool {
        switch target {
        case .consumable, .decoration:
            return currency >= target.price && !ownedDecoration
        case .hospital:
            return store.canHospital
        }
    }
    private var primaryButtonTitle: String {
        switch target {
        case .hospital: return "前往就医"
        case .consumable, .decoration: return "购买"
        }
    }

    var body: some View {
        ZStack {
            GameBackground()
            VStack(spacing: 0) {
                header
                ScrollView {
                    VStack(spacing: 12) {
                        artCard
                        infoCard
                        actionArea
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 24)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
            }
        }
        .presentationDetents([.medium, .large])
        .gameDialog(confirmDialog)
    }

    private var header: some View {
        HStack {
            Text("商品详情")
                .font(.game(20, weight: .heavy))
                .foregroundStyle(GameTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button("关闭") { dismiss() }
                .buttonStyle(GameSecondaryButtonStyle(fontSize: 13))
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 8)
    }

    private var artCard: some View {
        GameCard(padding: 16) {
            VStack(spacing: 10) {
                GameItemArt(assetName: target.assetName, tint: target.tint, size: 150)
                Text(target.name)
                    .font(.game(20, weight: .heavy))
                    .foregroundStyle(GameTheme.textPrimary)
                Text(target.categoryName)
                    .font(.gameCaptionBold)
                    .foregroundStyle(GameTheme.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(GameTheme.track.opacity(0.7), in: Capsule())
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var infoCard: some View {
        GameCard(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("效果")
                    .font(.gameCaptionBold)
                    .foregroundStyle(GameTheme.textSecondary)
                Text(target.effectText)
                    .font(.gameBold)
                    .foregroundStyle(GameTheme.textPrimary)
                Divider()
                    .overlay(GameTheme.cardStroke.opacity(0.5))
                Text(target.detailText)
                    .font(.gameBody)
                    .foregroundStyle(GameTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private var actionArea: some View {
        if !allowsPurchase {
            infoCapsule("库存 ×\(inventoryCount)")
        } else if ownedDecoration {
            infoCapsule("已拥有", tint: GameTheme.leafDeep, background: GameTheme.leaf.opacity(0.18))
        } else {
            HStack(spacing: 10) {
                priceBadge
                Spacer(minLength: 8)
                Button(primaryButtonTitle) {
                    showConfirm = true
                }
                .buttonStyle(GamePrimaryButtonStyle())
                .disabled(!canPurchase)
            }
        }
    }

    private var priceBadge: some View {
        HStack(spacing: 4) {
            Image(systemName: "shell.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(GameTheme.goldDeep)
            Text("\(target.price)")
                .font(.game(17, weight: .heavy))
                .foregroundStyle(GameTheme.textPrimary)
                .monospacedDigit()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(GameTheme.card, in: Capsule())
        .overlay(Capsule().strokeBorder(GameTheme.cardStroke.opacity(0.6), lineWidth: 1.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("价格 \(target.price) 贝壳")
    }

    private func infoCapsule(
        _ text: String,
        tint: Color = GameTheme.textSecondary,
        background: Color = GameTheme.track.opacity(0.7)
    ) -> some View {
        Text(text)
            .font(.game(14, weight: .bold))
            .foregroundStyle(tint)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(background, in: Capsule())
    }

    private var confirmDialog: Binding<GameDialogConfig?> {
        Binding(
            get: {
                guard showConfirm, allowsPurchase, canPurchase else { return nil }
                return ShopPurchaseConfirm.config(for: target, store: store)
            },
            set: { newValue in
                if newValue == nil { showConfirm = false }
            }
        )
    }
}

#Preview {
    ShopDetailSheet(
        target: .consumable(ItemCatalog.foods[0]),
        store: .preview(),
        allowsPurchase: true
    )
}
```

- [ ] **Step 5: 删除 `symbolName`（模型、展示映射与旧测试断言）**

1) `ItemCatalog.swift`：`DecorationItem` 删除 `let symbolName: String`；`decorations` 数组 6 条 `.init` 删除 `, symbolName: "..."` 参数。
2) `ItemPresentation.swift` 完整替换为：

```swift
import SwiftUI

extension ConsumableItem {
    var tint: Color {
        switch kind {
        case .food: return GameTheme.warning
        case .cleaner: return GameTheme.sky
        case .toy: return GameTheme.leaf
        case .medicine: return GameTheme.danger
        }
    }
}

extension DecorationItem {
    var tint: Color { GameTheme.lilac }
}
```

3) `VirtualPet/VirtualPetTests/ItemCatalogTests.swift` 的 `testDecorationCatalogMatchesSpec`：删除 `XCTAssertEqual(ItemCatalog.decorations.map(\.symbolName), [...])` 断言块；把 `XCTAssertTrue(ItemCatalog.decorations.allSatisfy { !$0.name.isEmpty && !$0.symbolName.isEmpty })` 改为 `XCTAssertTrue(ItemCatalog.decorations.allSatisfy { !$0.name.isEmpty && !$0.detail.isEmpty })`。

- [ ] **Step 6: 改写 `ShopView.swift`**

完整替换 `VirtualPet/VirtualPet/Features/Shop/ShopView.swift` 为：

```swift
import SwiftUI

struct ShopView: View {
    let store: GameStore
    @State private var segment = 0
    @State private var detailSelection: ShopDetailSelection?
    @State private var pendingPurchase: ShopDetailTarget?

    private let segments = [
        GameSegment(id: 0, title: "商店"),
        GameSegment(id: 1, title: "背包")
    ]

    var body: some View {
        ZStack {
            GameBackground()
            if let state = store.state {
                content(state)
            }
        }
        .sheet(item: $detailSelection) { selection in
            ShopDetailSheet(target: selection.target, store: store, allowsPurchase: selection.allowsPurchase)
        }
        .gameDialog(purchaseDialog)
    }

    private var purchaseDialog: Binding<GameDialogConfig?> {
        Binding(
            get: {
                guard let target = pendingPurchase else { return nil }
                return ShopPurchaseConfirm.config(for: target, store: store)
            },
            set: { newValue in
                if newValue == nil { pendingPurchase = nil }
            }
        )
    }

    private func content(_ state: GameState) -> some View {
        VStack(spacing: 0) {
            GamePageHeader(title: "商店") {
                currencyBadge(state)
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    GameSegmentedBar(segments: segments, selected: $segment)
                    if segment == 0 {
                        shopCards(state)
                    } else {
                        backpackCards(state)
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

    private func currencyBadge(_ state: GameState) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "shell.fill")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(GameTheme.goldDeep)
            Text("\(state.currency)")
                .font(.game(15, weight: .heavy))
                .foregroundStyle(GameTheme.textPrimary)
                .monospacedDigit()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(GameTheme.card, in: Capsule())
        .overlay(Capsule().strokeBorder(GameTheme.cardStroke.opacity(0.6), lineWidth: 1.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("贝壳 \(state.currency)")
    }

    // MARK: - 商店

    @ViewBuilder
    private func shopCards(_ state: GameState) -> some View {
        ForEach(["零食", "食物", "大餐"], id: \.self) { category in
            section(title: category, spacingTop: category == "零食" ? 0 : 6) {
                ForEach(ItemCatalog.foods.filter { $0.categoryName == category }) { item in
                    consumableCard(item, state: state)
                }
            }
        }
        section(title: "清洁用品", spacingTop: 6) {
            ForEach(ItemCatalog.cleaners) { item in
                consumableCard(item, state: state)
            }
        }
        section(title: "药品", spacingTop: 6) {
            ForEach(ItemCatalog.medicines) { item in
                consumableCard(item, state: state)
            }
        }
        section(title: "医院服务", spacingTop: 6) {
            hospitalCard()
        }
        ForEach(["运动玩具", "益智玩具", "模型玩具"], id: \.self) { category in
            section(title: "玩具 · \(category)", spacingTop: 6) {
                ForEach(ItemCatalog.toys.filter { $0.categoryName == category }) { item in
                    consumableCard(item, state: state)
                }
            }
        }
        ForEach(["挂饰", "摆件", "氛围"], id: \.self) { category in
            section(title: "装饰品 · \(category)", spacingTop: 6) {
                ForEach(ItemCatalog.decorations.filter { $0.categoryName == category }) { item in
                    decorationCard(item, state: state)
                }
            }
        }
    }

    @ViewBuilder
    private func section<Content: View>(
        title: String,
        spacingTop: CGFloat,
        @ViewBuilder content: () -> Content
    ) -> some View {
        GameSectionTitle(title: title)
            .padding(.top, spacingTop)
        content()
    }

    private func consumableCard(_ item: ConsumableItem, state: GameState) -> some View {
        let count = state.inventory[item.id] ?? 0
        return shopCard(
            target: .consumable(item),
            allowsPurchase: true,
            infoTrailing: {
                if count > 0 {
                    countText(count)
                }
            },
            accessory: {
                priceButton(item.price, enabled: state.currency >= item.price) {
                    pendingPurchase = .consumable(item)
                }
            }
        )
    }

    private func decorationCard(_ item: DecorationItem, state: GameState) -> some View {
        let owned = state.ownedDecorations.contains(item.id)
        return shopCard(
            target: .decoration(item),
            allowsPurchase: true,
            infoTrailing: {
                if owned { ownedBadge }
            },
            accessory: {
                if !owned {
                    priceButton(item.price, enabled: state.currency >= item.price) {
                        pendingPurchase = .decoration(item)
                    }
                }
            }
        )
    }

    private func hospitalCard() -> some View {
        shopCard(
            target: .hospital,
            allowsPurchase: true,
            infoTrailing: {},
            accessory: {
                priceButton(ItemCatalog.hospitalFee, enabled: store.canHospital) {
                    pendingPurchase = .hospital
                }
            }
        )
    }

    // MARK: - 背包

    private func backpackItems(_ state: GameState) -> [ConsumableItem] {
        ItemCatalog.allConsumables.filter { (state.inventory[$0.id] ?? 0) > 0 }
    }

    @ViewBuilder
    private func backpackCards(_ state: GameState) -> some View {
        let items = backpackItems(state)
        if items.isEmpty {
            GameCard(padding: 20) {
                Text("暂无道具")
                    .font(.gameBody)
                    .foregroundStyle(GameTheme.textSecondary)
                    .frame(maxWidth: .infinity)
            }
        } else {
            ForEach(items) { item in
                backpackCard(item, state: state)
            }
        }
    }

    private func backpackCard(_ item: ConsumableItem, state: GameState) -> some View {
        let count = state.inventory[item.id] ?? 0
        return shopCard(
            target: .consumable(item),
            allowsPurchase: false,
            infoTrailing: {
                countText(count)
            },
            accessory: {
                if item.kind == .medicine {
                    Button("使用") {
                        _ = store.takeMedicine()
                    }
                    .buttonStyle(GamePrimaryButtonStyle(tint: GameTheme.leaf, tintDeep: GameTheme.leafDeep, fontSize: 13))
                    .disabled(!store.canTakeMedicine)
                }
            }
        )
    }

    // MARK: - 共享组件

    private func shopCard<InfoTrailing: View, Accessory: View>(
        target: ShopDetailTarget,
        allowsPurchase: Bool,
        @ViewBuilder infoTrailing: @escaping () -> InfoTrailing,
        @ViewBuilder accessory: @escaping () -> Accessory
    ) -> some View {
        GameCard(padding: 12) {
            HStack(spacing: 10) {
                Button {
                    detailSelection = ShopDetailSelection(target: target, allowsPurchase: allowsPurchase)
                } label: {
                    HStack(spacing: 10) {
                        GameItemArt(assetName: target.assetName, tint: target.tint, size: 46)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(target.name)
                                .font(.game(15, weight: .bold))
                                .foregroundStyle(GameTheme.textPrimary)
                            Text(target.effectText)
                                .font(.gameCaption)
                                .foregroundStyle(GameTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        infoTrailing()
                        Spacer(minLength: 4)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("查看商品详情")
                accessory()
            }
        }
    }

    private var ownedBadge: some View {
        Text("已拥有")
            .font(.game(12, weight: .bold))
            .foregroundStyle(GameTheme.leafDeep)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(GameTheme.leaf.opacity(0.18), in: Capsule())
    }

    private func countText(_ count: Int) -> some View {
        Text("×\(count)")
            .font(.game(12, weight: .bold))
            .foregroundStyle(GameTheme.textSecondary)
            .monospacedDigit()
    }

    private func priceButton(_ price: Int, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Image(systemName: "shell.fill")
                    .font(.system(size: 11, weight: .bold))
                Text("\(price)")
                    .monospacedDigit()
            }
        }
        .buttonStyle(GamePrimaryButtonStyle(fontSize: 13))
        .disabled(!enabled)
        .accessibilityLabel("\(price) 贝壳")
    }
}

#Preview {
    ShopView(store: .preview())
}
```

- [ ] **Step 7: 改 `ItemPickerSheet.swift` 缩略图**

把 `itemCard(_:)` 中这一行：

```swift
                    GameIconBadge(symbol: item.symbolName, tint: item.tint, size: 38)
```

改为：

```swift
                    GameItemArt(assetName: item.assetName, tint: item.tint, size: 44)
```

其余不变（整卡 Button、点击即选、`.accessibilityLabel` 保留）。

- [ ] **Step 8: 改 `PetHomeView.swift` 装饰品叠加层**

把 `decorationsOverlay(_:)`（约 390–419 行）完整替换为：

```swift
    private func decorationsOverlay(_ owned: [String]) -> some View {
        let items = ItemCatalog.ownedDecorations(in: owned)
        let hanging = items.filter { $0.categoryName != "摆件" }
        let standing = items.filter { $0.categoryName == "摆件" }
        return VStack {
            HStack(spacing: 4) {
                ForEach(hanging) { decorationArt($0) }
                Spacer()
            }
            Spacer()
            HStack(spacing: 4) {
                ForEach(standing) { decorationArt($0) }
                Spacer()
            }
        }
        .padding(12)
        .allowsHitTesting(false)
    }

    private func decorationArt(_ item: DecorationItem) -> some View {
        Image(item.assetName)
            .resizable()
            .scaledToFit()
            .frame(width: 44, height: 44)
            .shadow(color: GameTheme.cardShadow, radius: 2, x: 0, y: 2)
            .accessibilityHidden(true)
    }
```

- [ ] **Step 9: 全量编译与单测**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build`
Expected: `** BUILD SUCCEEDED **`。

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests`
Expected: `** TEST SUCCEEDED **`，124 个用例 0 失败（ItemCatalogTests 9、ShopDetailTests 3、其余 112）。

- [ ] **Step 10: 自查无残留引用**

Run: `rg -n "symbolName" VirtualPet/VirtualPet VirtualPet/VirtualPetTests`
Expected: 只应剩 `AppTab` / 活动展示（`ActiveOccupation` 等）自身的 `symbolName`，不再有 `ConsumableItem.symbolName`、`DecorationItem.symbolName` 或商店 / 选择面板 / 宠物页装饰品引用。

- [ ] **Step 11: 提交**

```bash
git add VirtualPet/VirtualPet/Domain/ItemCatalog.swift \
  VirtualPet/VirtualPet/Support/ItemPresentation.swift \
  VirtualPet/VirtualPet/Support/GameComponents.swift \
  VirtualPet/VirtualPet/Features/Shop/ShopDetailSheet.swift \
  VirtualPet/VirtualPet/Features/Shop/ShopView.swift \
  VirtualPet/VirtualPet/Features/Pet/ItemPickerSheet.swift \
  VirtualPet/VirtualPet/Features/Pet/PetHomeView.swift \
  VirtualPet/VirtualPetTests/ItemCatalogTests.swift \
  VirtualPet/VirtualPetTests/ShopDetailTests.swift
git commit -m "feat(shop): 商店商品美术化、详情弹层与购买二次确认"
```

---

### Task 4: 文档回写、收敛对照与最终验证

**Files:**
- Modify: `docs/architecture.md`
- Modify: `docs/data-model.md`
- Modify: `docs/acceptance-checklist.md`
- Modify: `agents.md`
- Modify: `.qoder/rules/00-project-overview.md`
- Modify: `docs/superpowers/specs/2026-12-17-shop-detail-art-confirmation-design.md`

- [ ] **Step 1: 回写 `docs/architecture.md`**

1) 「资源与工具」表 `Assets.xcassets/` 行：`133 个 imageset` → `156 个 imageset`，在「`launch_mascot`」前插入「`+ 23 个商品美术（item_<商品id>，16 消耗品 + 6 装饰品 + item_hospital）`」；在该表末尾新增一行：

```markdown
| `tools/slice_item_sheet.py` | 商品美术 2×2 套图切片脚本（切 4 格 512→1024 LANCZOS，按 `item_<id>_v1.png` 命名） |
```

2) 「组件 / 文件职责表」：
   - `Features/Pet/PetHomeView.swift` 行：把「装饰品覆盖层（忙碌时隐藏）」改为「装饰品覆盖层（商品美术图 `Image(item.assetName)` 透明叠加，忙碌时隐藏）」。
   - `Features/Pet/ItemPickerSheet.swift` 行：把「`GameIconBadge` + 名称 / 效果 + 数量」改为「`GameItemArt` 商品美术缩略图 + 名称 / 效果 + 数量」。
   - `Features/Shop/ShopView.swift` 行替换为：「商店 / 背包分段（`GameSegmentedBar`，游戏风卡片）：零食 / 食物 / 大餐 / 清洁用品 / 药品 / 医院服务 / 玩具三类 / 装饰品三类分区；卡片显示 `GameItemArt` 缩略图 + 名称 / 效果 + 库存 / 已拥有；卡片信息区打开商品详情弹层（`ShopDetailSelection` → `.sheet` + `ShopDetailSheet`），价格按钮与详情购买按钮共用 `ShopPurchaseConfirm` 二次确认（`.gameDialog(purchaseDialog)`，确认前不扣款）；装饰品已拥有显示「已拥有」；背包列消耗品（药品可用，卡片可看详情不提供购买）」。
   - 在 `Features/Shop/ShopView.swift` 行之后新增行：

```markdown
| `Features/Shop/ShopDetailSheet.swift` | 商品详情与二次确认：`ShopDetailTarget`（消耗品 / 装饰品 / 医院，统一暴露名称、分类、效果、详细文案、价格、`assetName`、`tint`）、`ShopDetailSelection`（详情弹层入口，含 `allowsPurchase`）、`ShopPurchaseConfirm`（`config(for:store:)` 生成「确认购买「商品名」？」/「确认前往宠物医院？」弹窗文案与 `performPurchase`）、`ShopDetailSheet`（美术大图 150pt + 名称 / 分类 / 效果 / 详细文案 / 价格 + 购买按钮或「已拥有」/ 库存胶囊，`presentationDetents([.medium, .large])`，`.gameDialog(confirmDialog)`） |
```

   - `Support/GameComponents.swift` 行：在共享组件列表末尾追加「、`GameItemArt`（商品美术缩略图：透明底 PNG + 浅色圆角底）」。
   - `Support/ItemPresentation.swift` 行替换为：「`ConsumableItem` / `DecorationItem` 的配色映射（`tint`），商店 / 背包 / 道具面板 / 宠物页装饰品共用」。
3) 「2.6 UI 瞬时状态」：
   - 游戏风弹窗列表追加「`ShopView.purchaseDialog`（`pendingPurchase`，卡片价格按钮二次确认）、`ShopDetailSheet.confirmDialog`（`showConfirm`，详情购买 / 就医二次确认）」。
   - `GrowthView / ShopView / ArchiveView` 的 `segment` 那条后追加：「`ShopView` 另有 `detailSelection: ShopDetailSelection?`（详情弹层 `.sheet`）、`pendingPurchase: ShopDetailTarget?`；`ShopDetailSheet` 另有 `showConfirm`」。
4) 「测试与验证」表：
   - `ItemCatalogTests.swift` 行内容改为「食品 / 清洁 / 玩具 / 装饰品 / 药品目录与规格一致、详细文案与 `assetName`、查询、ID 唯一、`effectText`、23 个商品美术 imageset 已入库」，用例数 `7` → `9`。
   - 在 `ActivityPresentationTests.swift` 行之后新增行：

```markdown
| `VirtualPet/VirtualPetTests/ShopDetailTests.swift` | 商品详情目标文案与资源映射、二次确认弹窗文案、确认前不扣款与确认后扣款 / 入拥有 | 3 |
```

   - 「单元测试合计 **119** 个」→「单元测试合计 **124** 个（2026-12-17 实测：0 失败，0 跳过）」。
   - 底部验证命令说明中的「119 个单元测试」→「124 个单元测试」。
   - 「当前资源状态」段：`共 133 个` → `共 156 个`，并列出「+ 23 个商品美术（`item_<商品id>`，16 消耗品 + 6 装饰品 + `item_hospital`，待用户人工验收）」。
   - 文档末尾决策 / 统计表中「测试数量」行：`119` → `124`，说明改为「现共 124 个单元测试（M1 49 个 + M2 / M3 / M4 新增 63 个 + 忙碌动画映射 7 个 + 商店详情与二次确认 5 个），全部通过」。

- [ ] **Step 2: 回写 `docs/data-model.md`**

1) 「5.1 食品…装饰品」段改为：

```markdown
同 M1（字段与数值不变）。`ItemKind` 新增 `medicine`。`ConsumableItem` 与 `DecorationItem` 均新增 `detail`（商品详细文案，1–2 句风味介绍，与效果说明分开展示）与只读计算属性 `assetName`（`"item_\(id)"`，对应 `Assets.xcassets` 商品美术 imageset）；`DecorationItem` 不再有 `symbolName` 字段，展示改用商品美术图。详细文案全文见 `docs/superpowers/specs/2026-12-17-shop-detail-art-confirmation-design.md` §4。
```

2) 「5.2 药品」段末尾追加：

```markdown
- 宠物医院为商店「服务」区条目（非道具，不入背包）：价格 30 贝壳，仅生病时可用，健康恢复到 80；常量 `ItemCatalog.hospitalName` / `hospitalFee` / `hospitalDetail`（效果文案）/ `hospitalDescription`（详细文案）/ `hospitalAssetName`（`item_hospital`）。
```

（若与既有列表项重复，保留一条合并即可。）

3) 「6.1 图片（`Assets.xcassets`）」末尾追加：

```markdown
- 2026-12-17 新增 23 个商品美术 imageset：`item_<商品id>`（16 消耗品 + 6 装饰品：`item_seaweed_seed` … `item_starlight_projector`，另有医院服务 `item_hospital`），1024×1024 RGBA 透明底；归档与采用版本见 `docs/art-assets.md`。`ConsumableItem.assetName` / `DecorationItem.assetName` / `ItemCatalog.hospitalAssetName` 提供资源名。
```

- [ ] **Step 3: 回写 `docs/acceptance-checklist.md`**

1) 第 3 行「119 项单元测试」→「124 项单元测试」。
2) 在 `## D. 商店与任务` 中追加以下验收项（放在「商店分区顺序观察」之后、「任务页」之前）：

```markdown
- [ ] 商店 23 项商品 / 服务卡片均显示专属商品美术缩略图（浅奶油圆角底），画风与现有素材一致、无「AI 生成」水印
- [ ] 点击商店卡片信息区（价格按钮以外）打开商品详情弹层：美术大图、名称、分类、效果说明、详细文案、价格；关闭不改变任何状态
- [ ] 已拥有装饰品卡片显示「已拥有」；详情弹层同样显示「已拥有」且无购买按钮
- [ ] 点商店卡片价格按钮弹出游戏风二次确认弹窗：标题「确认购买「商品名」？」、内容含花费与当前余额及效果摘要；取消 / 点遮罩不扣款、不变更状态；确认后才扣款并生效（道具入库 / 装饰品记为已拥有 / 医院治愈）
- [ ] 详情弹层内购买按钮与卡片价格按钮走同一二次确认弹窗；扣款后余额、库存、已拥有状态即时刷新
- [ ] 贝壳不足时价格按钮与详情购买按钮禁用且不弹确认；宠物医院服务标题「确认前往宠物医院？」、按钮「确认」，仅生病时可用
- [ ] 背包卡片使用商品美术缩略图；点击卡片打开商品详情显示库存数量、无购买按钮；药品「使用」按钮保留可用
- [ ] 道具选择面板（喂食 / 洗澡 / 玩耍）使用商品美术缩略图，点击即选流程不回归
- [ ] 宠物页已拥有装饰品以商品美术图透明叠加展示（位置分组不变、不遮挡乌龟、不拦截点击），忙碌时照旧隐藏
```

- [ ] **Step 4: 回写 `agents.md` 与 `.qoder/rules/00-project-overview.md`**

把两处「119 项单元测试」（`00-project-overview.md` 为「编译通过、119 项单元测试通过」）改为 124，并在当前阶段描述中追加：「商店商品美术（23 张）、商品详情弹层与购买二次确认（2026-12-17）已实现，待随人工验收一并确认」。

- [ ] **Step 5: 更新功能规格状态行**

`docs/superpowers/specs/2026-12-17-shop-detail-art-confirmation-design.md` 第 4 行：

```markdown
- 状态：已与用户确认设计（2026-12-17），已实现（2026-12-17）
```

- [ ] **Step 6: 收敛对照（spec §6 验收口径逐条自检）**

逐条核对 `docs/superpowers/specs/2026-12-17-shop-detail-art-confirmation-design.md` §6 的 8 条验收口径：

1. 23 项卡片美术图 → `ItemCatalogTests.testItemArtAssetsExistInCatalog` + 卡片 `GameItemArt`
2. 点击卡片（价格按钮除外）打开详情、已拥有装饰品无购买 → `ShopView.shopCard` + `ShopDetailSheet.actionArea` + `ShopDetailTests.testDetailTargetExposesCopyAndAssets`
3. 价格按钮 / 详情购买先弹二次确认、取消不扣款确认后扣款 → `ShopDetailTests.testPurchaseConfirmDescribesCostAndOnlyChargesOnPrimary` + `ShopView.purchaseDialog` + `ShopDetailSheet.confirmDialog`
4. 贝壳不足禁用不弹窗、医院二次确认 → `canPurchase` / `.disabled(!canPurchase)` / `ShopDetailTests.testDecorationAndHospitalConfirmCopy`
5. 背包卡片与道具选择面板用商品美术、背包可看详情、药品使用不回归 → `ShopView.backpackCard` + `ItemPickerSheet` + `ShopDetailSheet`（`allowsPurchase: false` 显示库存）
6. 宠物页装饰品以商品美术图展示、位置与忙碌隐藏不变 → `PetHomeView.decorationsOverlay`
7. 23 个 imageset 入库且有单测、详情文案非空、构建与单测全绿 → `ItemCatalogTests` 9 项 + `ShopDetailTests` 3 项 + 全量 124 项
8. 真机观感 → 留给用户人工验收（在最终汇报中提醒）

如有缺口：补代码 / 补测试后再继续，不得跳过。

- [ ] **Step 7: 最终全量验证**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build`
Expected: `** BUILD SUCCEEDED **`。

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests`
Expected: `** TEST SUCCEEDED **`，124 个用例 0 失败。

Run: `git status --short`
Expected: 只包含本任务修改的 6 个文档文件，无构建产物 / 用户数据。

- [ ] **Step 8: 提交**

```bash
git add docs/architecture.md docs/data-model.md docs/acceptance-checklist.md agents.md .qoder/rules/00-project-overview.md docs/superpowers/specs/2026-12-17-shop-detail-art-confirmation-design.md
git commit -m "docs(shop): 回写商品详情、二次确认与商品美术文档"
```

---

## 完成定义

- 本地 `develop` 依次有 4 个提交（Task 1–4），未 push
- 23 张商品美术已归档 `art/items/`、入库 23 个 imageset（总 156）、登记 `docs/art-assets.md`，源图留档 `vibe_images/`，且均经用户看图确认
- `ItemCatalogTests` 9 项、`ShopDetailTests` 3 项，单元测试共 124 项全绿；编译通过
- 功能规格 §6 验收口径逐条对齐；模拟器 / 真机观感（商店卡片、详情弹层、二次确认弹窗、背包、道具面板、宠物页装饰品）提醒用户人工验收
