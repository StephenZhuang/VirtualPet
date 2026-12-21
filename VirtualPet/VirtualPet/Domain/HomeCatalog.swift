import Foundation

nonisolated struct HomeDefinition: Identifiable, Equatable {
    let level: Int
    let name: String
    let upgradeCost: Int
    let imageName: String
    let effectText: String
    let symbolName: String

    var id: Int { level }
}

nonisolated enum HomeCatalog {
    static let maxLevel = 5

    static let homes: [HomeDefinition] = [
        .init(
            level: 1, name: "纸箱小窝", upgradeCost: 0, imageName: "home_lv1_cardboard",
            effectText: "基础家园", symbolName: "house.fill"
        ),
        .init(
            level: 2, name: "落叶小屋", upgradeCost: 300, imageName: "home_lv2_leaves",
            effectText: "睡眠精力恢复 +10%（22 / 小时；生病 11 / 小时）", symbolName: "leaf.fill"
        ),
        .init(
            level: 3, name: "贝壳小筑", upgradeCost: 1000, imageName: "home_lv3_shells",
            effectText: "四维时间衰减 −10%（含睡眠衰减与心情附加衰减）", symbolName: "house.fill"
        ),
        .init(
            level: 4, name: "珊瑚别墅", upgradeCost: 3000, imageName: "home_lv4_coral",
            effectText: "打工、学习、冒险所得成长值 +20%（向下取整）", symbolName: "house.fill"
        ),
        .init(
            level: 5, name: "海洋宫殿", upgradeCost: 15000, imageName: "home_lv5_palace",
            effectText: "打工与冒险贝壳收益 +15%（向下取整）", symbolName: "crown.fill"
        )
    ]

    static func home(level: Int) -> HomeDefinition {
        let clamped = min(maxLevel, max(1, level))
        return homes[clamped - 1]
    }

    static func next(after level: Int) -> HomeDefinition? {
        level < maxLevel ? home(level: level + 1) : nil
    }
}
