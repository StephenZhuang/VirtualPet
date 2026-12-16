import XCTest
@testable import VirtualPet

final class ItemCatalogTests: XCTestCase {
    func testFoodCatalogMatchesSpec() {
        XCTAssertEqual(ItemCatalog.foods.map(\.id), [
            "seaweed_seed", "small_shrimp", "seaweed", "turtle_food", "fruit_platter", "seafood_feast"
        ])
        XCTAssertEqual(ItemCatalog.foods.map(\.name), [
            "海草种子", "小虾米", "海草", "龟粮", "水果拼盘", "海鲜大餐"
        ])
        XCTAssertEqual(ItemCatalog.foods.map(\.price), [3, 4, 8, 12, 25, 60])
        XCTAssertEqual(ItemCatalog.foods.map(\.categoryName), ["零食", "零食", "食物", "食物", "大餐", "大餐"])
        XCTAssertTrue(ItemCatalog.foods.allSatisfy { $0.kind == .food })
        XCTAssertEqual(ItemCatalog.foods.map(\.satiety), [10, 15, 30, 40, 50, 80])
        XCTAssertEqual(ItemCatalog.foods.map(\.mood), [0, 1, 0, 3, 8, 15])
    }

    func testCleanerAndToyCatalogsMatchSpec() {
        XCTAssertEqual(ItemCatalog.cleaners.map(\.id), ["soap", "bubble_bath", "spa_package"])
        XCTAssertEqual(ItemCatalog.cleaners.map(\.name), ["普通香皂", "泡泡浴液", "SPA 套餐"])
        XCTAssertEqual(ItemCatalog.cleaners.map(\.price), [6, 15, 40])
        XCTAssertEqual(ItemCatalog.cleaners.map(\.categoryName), ["清洁用品", "清洁用品", "清洁用品"])
        XCTAssertTrue(ItemCatalog.cleaners.allSatisfy { $0.kind == .cleaner })
        XCTAssertEqual(ItemCatalog.cleaners.map(\.cleanliness), [30, 50, 100])
        XCTAssertEqual(ItemCatalog.cleaners.map(\.mood), [0, 5, 10])

        XCTAssertEqual(ItemCatalog.toys.map(\.id), [
            "ball", "frisbee", "blocks", "puzzle", "rc_sailboat", "rc_submarine"
        ])
        XCTAssertEqual(ItemCatalog.toys.map(\.name), [
            "皮球", "飞盘", "积木", "拼图", "遥控帆船", "遥控潜水艇"
        ])
        XCTAssertEqual(ItemCatalog.toys.map(\.price), [10, 16, 20, 28, 40, 55])
        XCTAssertEqual(ItemCatalog.toys.map(\.categoryName), [
            "运动玩具", "运动玩具", "益智玩具", "益智玩具", "模型玩具", "模型玩具"
        ])
        XCTAssertTrue(ItemCatalog.toys.allSatisfy { $0.kind == .toy })
        XCTAssertEqual(ItemCatalog.toys.map(\.mood), [35, 45, 50, 60, 70, 85])
    }

    func testDecorationCatalogMatchesSpec() {
        XCTAssertEqual(ItemCatalog.decorations.map(\.id), [
            "shell_wind_chime", "starfish_painting", "seaweed_pot", "coral_ornament",
            "warm_night_light", "starlight_projector"
        ])
        XCTAssertEqual(ItemCatalog.decorations.map(\.name), [
            "贝壳风铃", "海星挂画", "海草盆栽", "珊瑚摆件", "暖光小夜灯", "星空投影灯"
        ])
        XCTAssertEqual(ItemCatalog.decorations.map(\.price), [30, 50, 40, 80, 60, 100])
        XCTAssertEqual(ItemCatalog.decorations.map(\.categoryName), ["挂饰", "挂饰", "摆件", "摆件", "氛围", "氛围"])
        XCTAssertEqual(ItemCatalog.decorations.map(\.symbolName), [
            "bell.fill", "star.fill", "leaf.fill", "crown.fill", "lightbulb.fill", "sparkles"
        ])
        XCTAssertTrue(ItemCatalog.decorations.allSatisfy { !$0.name.isEmpty && !$0.symbolName.isEmpty })
        XCTAssertEqual(ItemCatalog.ownedDecorations(in: ["coral_ornament", "shell_wind_chime"]).map(\.id),
                       ["shell_wind_chime", "coral_ornament"])
    }

    func testConsumablesLookup() {
        XCTAssertEqual(ItemCatalog.allConsumables.count, 16)
        XCTAssertEqual(ItemCatalog.consumable(id: "soap")?.kind, .cleaner)
        XCTAssertEqual(ItemCatalog.consumable(id: "frisbee")?.mood, 45)
        XCTAssertNil(ItemCatalog.consumable(id: "shell_wind_chime"))
        XCTAssertNil(ItemCatalog.decoration(id: "seaweed"))
    }

    func testMedicineCatalogMatchesSpec() {
        XCTAssertEqual(ItemCatalog.medicines.map(\.id), ["cold_medicine"])
        XCTAssertEqual(ItemCatalog.medicines.map(\.name), ["感冒药"])
        XCTAssertEqual(ItemCatalog.medicines.map(\.price), [20])
        XCTAssertEqual(ItemCatalog.medicines.map(\.kind), [.medicine])
        XCTAssertEqual(ItemCatalog.medicines.map(\.categoryName), ["药品"])
        XCTAssertEqual(ItemCatalog.consumable(id: "cold_medicine")?.effectText,
                       "治愈生病，健康恢复到 60（仅生病时可用）")
        XCTAssertEqual(ItemCatalog.hospitalFee, 30)
        XCTAssertEqual(ItemCatalog.aidCurrencyThreshold, 20)
    }

    func testAllItemIDsAreUnique() {
        let ids = ItemCatalog.allConsumables.map(\.id) + ItemCatalog.decorations.map(\.id)
        XCTAssertEqual(ids.count, 22)
        XCTAssertEqual(Set(ids).count, 22)
    }

    func testEffectTextDescribesActiveEffects() {
        XCTAssertEqual(ItemCatalog.consumable(id: "seaweed_seed")!.effectText, "饱食 +10")
        XCTAssertEqual(ItemCatalog.consumable(id: "small_shrimp")!.effectText, "饱食 +15、心情 +1")
        XCTAssertEqual(ItemCatalog.consumable(id: "turtle_food")!.effectText, "饱食 +40、心情 +3")
        XCTAssertEqual(ItemCatalog.consumable(id: "soap")!.effectText, "清洁 +30")
        XCTAssertEqual(ItemCatalog.consumable(id: "bubble_bath")!.effectText, "清洁 +50、心情 +5")
        XCTAssertEqual(ItemCatalog.consumable(id: "spa_package")!.effectText, "清洁 +100、心情 +10")
        XCTAssertEqual(ItemCatalog.consumable(id: "ball")!.effectText, "心情 +35")
    }
}
