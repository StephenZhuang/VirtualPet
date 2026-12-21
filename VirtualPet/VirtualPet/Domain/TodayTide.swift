import Foundation

/// 今日潮汐：按本地日期从 8 条加成池轮换，声明顺序即轮换顺序（与 dayNumber 取模对应，不可调整）
nonisolated enum TodayTide: String, CaseIterable, Hashable {
    case music, reading, swimming, workShells, adventureShells, tuition, careGrowth, workGrowth

    var displayText: String {
        switch self {
        case .workShells: return "今日潮汐 · 打工贝壳 +30%"
        case .adventureShells: return "今日潮汐 · 冒险贝壳 +50%"
        case .tuition: return "今日潮汐 · 学费 −25%"
        case .reading: return "今日潮汐 · 阅读课属性翻倍"
        case .swimming: return "今日潮汐 · 游泳课属性翻倍"
        case .music: return "今日潮汐 · 音乐课属性翻倍"
        case .careGrowth: return "今日潮汐 · 照料成长值翻倍"
        case .workGrowth: return "今日潮汐 · 打工成长值 +50%"
        }
    }

    var repeatableAttribute: AttributeKind? {
        switch self {
        case .reading: return .intelligence
        case .swimming: return .physique
        case .music: return .charm
        default: return nil
        }
    }

    static func tide(for date: Date, calendar: Calendar = .current) -> TodayTide {
        let pool = TodayTide.allCases
        let number = GameRules.dayNumber(for: date, calendar: calendar)
        let index = ((number % pool.count) + pool.count) % pool.count
        return pool[index]
    }
}
