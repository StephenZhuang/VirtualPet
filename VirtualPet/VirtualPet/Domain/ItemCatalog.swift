import Foundation

nonisolated enum ItemKind: String, Codable, Equatable {
    case food, cleaner, toy, medicine
}

nonisolated enum ConsumableCategory: String, CaseIterable {
    case snack, food, feast, cleaner, sportToy, puzzleToy, modelToy, medicine

    var displayName: String {
        switch self {
        case .snack: return "零食"
        case .food: return "食物"
        case .feast: return "大餐"
        case .cleaner: return "清洁用品"
        case .sportToy: return "运动玩具"
        case .puzzleToy: return "益智玩具"
        case .modelToy: return "模型玩具"
        case .medicine: return "药品"
        }
    }
}

nonisolated enum DecorationCategory: String, CaseIterable {
    case hanging, standing, ambient

    var displayName: String {
        switch self {
        case .hanging: return "挂饰"
        case .standing: return "摆件"
        case .ambient: return "氛围"
        }
    }
}

nonisolated struct ConsumableItem: Identifiable, Equatable {
    let id: String
    let name: String
    let price: Int
    let kind: ItemKind
    let category: ConsumableCategory
    let detail: String
    var satiety: Double = 0
    var cleanliness: Double = 0
    var mood: Double = 0
    /// 非数值类道具的固定效果文案（如药品）；为空时按数值效果拼接
    var effectNote: String = ""

    var categoryName: String { category.displayName }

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
    let category: DecorationCategory
    let detail: String

    var categoryName: String { category.displayName }

    var assetName: String { "item_\(id)" }
}

nonisolated enum ItemCatalog {
    static let foods: [ConsumableItem] = [
        .init(id: "seaweed_seed", name: "海草种子", price: 3, kind: .food, category: .snack,
              detail: "嫩绿的海草嫩芽，带着淡淡海风清香，最适合作为开胃小点心。", satiety: 10),
        .init(id: "small_shrimp", name: "小虾米", price: 4, kind: .food, category: .snack,
              detail: "晒得酥脆的小虾米，咸香可口，小龟闻到香味就会凑过来。", satiety: 15, mood: 1),
        .init(id: "seaweed", name: "海草", price: 8, kind: .food, category: .food,
              detail: "新鲜采摘的宽叶海草，清爽又管饱，是日常餐桌上的可靠选择。", satiety: 30),
        .init(id: "turtle_food", name: "龟粮", price: 12, kind: .food, category: .food,
              detail: "营养均衡的配方龟粮，颗粒酥脆，还带着一点果蔬的甜香。", satiety: 40, mood: 3),
        .init(id: "fruit_platter", name: "水果拼盘", price: 25, kind: .food, category: .feast,
              detail: "当季水果切成小块摆满一盘，清甜多汁，看着就让人心情变好。", satiety: 50, mood: 8),
        .init(id: "seafood_feast", name: "海鲜大餐", price: 60, kind: .food, category: .feast,
              detail: "小鱼、虾仁和贝肉堆成丰盛的一餐，值得庆祝的日子就该这样犒赏。", satiety: 80, mood: 15)
    ]

    static let cleaners: [ConsumableItem] = [
        .init(id: "soap", name: "普通香皂", price: 6, kind: .cleaner, category: .cleaner,
              detail: "温和不刺激的海洋香皂，轻轻揉搓出细腻泡沫，把龟壳洗得干干净净。", cleanliness: 30),
        .init(id: "bubble_bath", name: "泡泡浴液", price: 15, kind: .cleaner, category: .cleaner,
              detail: "倒上一点就涌出满满泡泡，像在软绵绵的云朵里泡澡一样放松。", cleanliness: 50, mood: 5),
        .init(id: "spa_package", name: "SPA 套餐", price: 40, kind: .cleaner, category: .cleaner,
              detail: "从清洁到舒缓一步到位，让龟壳焕然一新、光洁如镜。", cleanliness: 100, mood: 10)
    ]

    static let toys: [ConsumableItem] = [
        .init(id: "ball", name: "皮球", price: 10, kind: .toy, category: .sportToy,
              detail: "圆滚滚的彩色小皮球，轻轻一推就滚远，小龟追着它玩不肯撒手。", mood: 35),
        .init(id: "frisbee", name: "飞盘", price: 16, kind: .toy, category: .sportToy,
              detail: "轻巧的飞盘在空中划出弧线，最适合和主人你来我往地抛接。", mood: 45),
        .init(id: "blocks", name: "积木", price: 20, kind: .toy, category: .puzzleToy,
              detail: "五颜六色的积木可以搭出小城堡，越玩越专注，怎么都玩不腻。", mood: 50),
        .init(id: "puzzle", name: "拼图", price: 28, kind: .toy, category: .puzzleToy,
              detail: "把散落的拼图块拼成一幅完整的海洋画，既考验耐心又解压。", mood: 60),
        .init(id: "rc_sailboat", name: "遥控帆船", price: 40, kind: .toy, category: .modelToy,
              detail: "握着手柄就能遥控小帆船破浪前行，在水面绕出一圈圈涟漪。", mood: 70),
        .init(id: "rc_submarine", name: "遥控潜水艇", price: 55, kind: .toy, category: .modelToy,
              detail: "迷你潜水艇会下潜再上浮，带小龟一起探索水面下的小秘密。", mood: 85)
    ]

    static let decorations: [DecorationItem] = [
        .init(id: "shell_wind_chime", name: "贝壳风铃", price: 30, category: .hanging,
              detail: "一串小贝壳随风轻碰、叮咚作响，窗边立刻有了海边的气息。"),
        .init(id: "starfish_painting", name: "海星挂画", price: 50, category: .hanging,
              detail: "画里是一只懒洋洋的海星，挂在墙上，像把一片阳光也带了进来。"),
        .init(id: "seaweed_pot", name: "海草盆栽", price: 40, category: .standing,
              detail: "一小丛翠绿海草种在圆润的花盆里，给角落添上一抹生机。"),
        .init(id: "coral_ornament", name: "珊瑚摆件", price: 80, category: .standing,
              detail: "粉橘色的珊瑚小摆件，造型精致讨喜，是家里最亮眼的一抹红。"),
        .init(id: "warm_night_light", name: "暖光小夜灯", price: 60, category: .ambient,
              detail: "散发柔和橘光的小夜灯，让夜晚的小窝更温暖、更安心。"),
        .init(id: "starlight_projector", name: "星空投影灯", price: 100, category: .ambient,
              detail: "关灯后，点点星光铺满小屋，像睡在深海与银河之间。")
    ]

    static let medicines: [ConsumableItem] = [
        .init(
            id: "cold_medicine",
            name: "感冒药",
            price: 20,
            kind: .medicine,
            category: .medicine,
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
