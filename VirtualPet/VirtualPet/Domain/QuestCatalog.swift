import Foundation

nonisolated enum QuestAction: String, Equatable {
    case work, study, adventure, feed, bath, play
}

nonisolated struct DailyCommissionDefinition: Identifiable, Equatable {
    let id: String
    let name: String
    let detail: String
    let action: QuestAction
    let target: Int
    let rewardShells: Int
    let rewardGrowth: Int
    let symbolName: String

    var rewardText: String { "贝壳 \(rewardShells) + 成长值 \(rewardGrowth)" }
}

nonisolated enum DailyCommissionCatalog {
    static let commissions: [DailyCommissionDefinition] = [
        .init(
            id: "part_time", name: "兼职日", detail: "完成 2 次打工", action: .work, target: 2,
            rewardShells: 30, rewardGrowth: 8, symbolName: "briefcase.fill"
        ),
        .init(
            id: "study_day", name: "进修日", detail: "完成 2 次学习", action: .study, target: 2,
            rewardShells: 25, rewardGrowth: 8, symbolName: "book.fill"
        ),
        .init(
            id: "travel_day", name: "远行日", detail: "完成 1 次冒险", action: .adventure, target: 1,
            rewardShells: 40, rewardGrowth: 10, symbolName: "map.fill"
        ),
        .init(
            id: "feast_day", name: "饱餐日", detail: "喂食 3 次", action: .feed, target: 3,
            rewardShells: 15, rewardGrowth: 5, symbolName: "fork.knife"
        ),
        .init(
            id: "clean_day", name: "清爽日", detail: "洗澡 2 次", action: .bath, target: 2,
            rewardShells: 15, rewardGrowth: 5, symbolName: "bubbles.and.sparkles.fill"
        ),
        .init(
            id: "play_day", name: "玩耍日", detail: "玩耍 2 次", action: .play, target: 2,
            rewardShells: 15, rewardGrowth: 5, symbolName: "baseball.fill"
        )
    ]

    static func commission(id: String) -> DailyCommissionDefinition? {
        commissions.first { $0.id == id }
    }

    /// 按本地日期确定性选出当日 2 条不同委托：同日固定、重开不变、次日轮换
    static func commissionIDs(for date: Date, calendar: Calendar = .current) -> [String] {
        let count = commissions.count
        let day = GameRules.dayNumber(for: date, calendar: calendar)
        let first = ((day % count) + count) % count
        // 首个委托每 6 天循环一次，第二个的偏移按 6 天周期轮换，覆盖全部 5 种偏移且不与首个重复
        let step = 1 + (((day / count) % (count - 1)) + (count - 1)) % (count - 1)
        let second = (first + step) % count
        return [commissions[first].id, commissions[second].id]
    }
}

nonisolated struct WeeklyGoalDefinition: Identifiable, Equatable {
    let id: String
    let name: String
    let action: QuestAction
    let target: Int
    let rewardShells: Int
    let rewardGrowth: Int
    let symbolName: String

    var rewardText: String { "贝壳 \(rewardShells) + 成长值 \(rewardGrowth)" }
}

nonisolated enum WeeklyGoalCatalog {
    static let goals: [WeeklyGoalDefinition] = [
        .init(
            id: "weekly_work", name: "完成 15 次打工", action: .work, target: 15,
            rewardShells: 60, rewardGrowth: 15, symbolName: "briefcase.fill"
        ),
        .init(
            id: "weekly_study", name: "完成 10 次学习", action: .study, target: 10,
            rewardShells: 40, rewardGrowth: 15, symbolName: "book.fill"
        ),
        .init(
            id: "weekly_adventure", name: "完成 3 次冒险", action: .adventure, target: 3,
            rewardShells: 40, rewardGrowth: 10, symbolName: "map.fill"
        )
    ]

    static func goal(id: String) -> WeeklyGoalDefinition? {
        goals.first { $0.id == id }
    }
}
