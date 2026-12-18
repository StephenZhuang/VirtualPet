import XCTest
import UIKit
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
        XCTAssertTrue(ItemCatalog.decorations.allSatisfy { !$0.name.isEmpty && !$0.detail.isEmpty })
        XCTAssertEqual(ItemCatalog.ownedDecorations(in: ["coral_ornament", "shell_wind_chime"]).map(\.id),
                       ["shell_wind_chime", "coral_ornament"])
    }

    func testStableCategoriesMatchDisplayNames() {
        XCTAssertEqual(ItemCatalog.foods.map(\.category), [.snack, .snack, .food, .food, .feast, .feast])
        XCTAssertEqual(ItemCatalog.cleaners.map(\.category), [.cleaner, .cleaner, .cleaner])
        XCTAssertEqual(ItemCatalog.toys.map(\.category), [
            .sportToy, .sportToy, .puzzleToy, .puzzleToy, .modelToy, .modelToy
        ])
        XCTAssertEqual(ItemCatalog.medicines.map(\.category), [.medicine])
        XCTAssertEqual(ItemCatalog.decorations.map(\.category), [
            .hanging, .hanging, .standing, .standing, .ambient, .ambient
        ])
        XCTAssertEqual(ConsumableCategory.allCases.map(\.displayName), [
            "零食", "食物", "大餐", "清洁用品", "运动玩具", "益智玩具", "模型玩具", "药品"
        ])
        XCTAssertEqual(DecorationCategory.allCases.map(\.displayName), ["挂饰", "摆件", "氛围"])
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
        XCTAssertEqual(ItemCatalog.hospitalDescription,
                       "专业又贴心的小龟诊所，医生会仔细检查身体，把健康照顾到最好。")
        XCTAssertEqual(ItemCatalog.hospitalAssetName, "item_hospital")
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
}
