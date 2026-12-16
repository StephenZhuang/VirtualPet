import Foundation

nonisolated enum ItemKind: String, Codable, Equatable {
    case food, cleaner, toy
}

nonisolated struct ConsumableItem: Identifiable, Equatable {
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

nonisolated struct DecorationItem: Identifiable, Equatable {
    let id: String
    let name: String
    let price: Int
    let categoryName: String
    let symbolName: String
}

nonisolated enum ItemCatalog {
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
