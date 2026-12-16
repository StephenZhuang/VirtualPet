import Foundation

nonisolated struct AchievementDefinition: Identifiable, Equatable {
    let id: String
    let name: String
    let categoryName: String
    let detail: String
    let symbolName: String
}

nonisolated struct TitleDefinition: Identifiable, Equatable {
    let id: String
    let name: String
    let conditionText: String
    let symbolName: String
}

/// 图鉴分区：条目集合、显示名与完成奖励
nonisolated enum CodexSection: String, CaseIterable, Equatable {
    case foods, jobs, adventure, medals

    var displayName: String {
        switch self {
        case .foods: return "美食图鉴"
        case .jobs: return "职业图鉴"
        case .adventure: return "冒险图鉴"
        case .medals: return "赛事徽章"
        }
    }

    var titleID: String {
        switch self {
        case .foods: return "gourmet"
        case .jobs: return "work_emperor"
        case .adventure: return "explorer"
        case .medals: return "all_round_champion"
        }
    }

    var rewardShells: Int {
        switch self {
        case .foods: return 100
        case .jobs: return 200
        case .adventure: return 200
        case .medals: return 300
        }
    }

    var rewardText: String {
        let titleName = TitleCatalog.title(id: titleID)?.name ?? titleID
        return "称号「\(titleName)」+ 贝壳 \(rewardShells)"
    }
}

nonisolated enum AchievementCatalog {
    static let achievements: [AchievementDefinition] = [
        .init(id: "first_meet", name: "初次见面", categoryName: "成长", detail: "完成新手任务链", symbolName: "hand.wave.fill"),
        .init(id: "adult_stage", name: "成年礼", categoryName: "成长", detail: "达到成年龟阶段", symbolName: "tortoise.fill"),
        .init(id: "elder_stage", name: "长老礼", categoryName: "成长", detail: "达到长老龟阶段", symbolName: "tortoise.fill"),
        .init(id: "spirit_turtle", name: "灵龟传说", categoryName: "成长", detail: "达到灵龟阶段", symbolName: "sparkles"),
        .init(id: "primary_grad", name: "小学毕业", categoryName: "学识", detail: "获得小学学历", symbolName: "graduationcap.fill"),
        .init(id: "middle_grad", name: "中学毕业", categoryName: "学识", detail: "获得中学学历", symbolName: "graduationcap.fill"),
        .init(id: "university_grad", name: "大学毕业", categoryName: "学识", detail: "获得大学学历", symbolName: "graduationcap.fill"),
        .init(id: "graduate_grad", name: "研究生毕业", categoryName: "学识", detail: "获得研究生学历", symbolName: "graduationcap.fill"),
        .init(id: "work_master", name: "打工达人", categoryName: "职业", detail: "累计完成 20 次打工", symbolName: "briefcase.fill"),
        .init(id: "specialty_debut", name: "专精首秀", categoryName: "职业", detail: "完成任意 1 次专精岗位", symbolName: "star.fill"),
        .init(id: "rich_500", name: "小富翁", categoryName: "经济", detail: "持有贝壳达到 500", symbolName: "dollarsign.circle.fill"),
        .init(id: "rich_3000", name: "富甲一方", categoryName: "经济", detail: "持有贝壳达到 3000", symbolName: "dollarsign.circle.fill"),
        .init(id: "first_adventure", name: "首次冒险", categoryName: "冒险", detail: "完成 1 次冒险", symbolName: "map.fill"),
        .init(id: "deep_sea_explorer", name: "深海探险家", categoryName: "冒险", detail: "冒险图鉴全部条目点亮", symbolName: "binoculars.fill"),
        .init(id: "first_medal", name: "首枚奖牌", categoryName: "赛事", detail: "任一赛事首次晋级铜牌及以上", symbolName: "medal.fill"),
        .init(id: "all_diamond", name: "全钻", categoryName: "赛事", detail: "三项赛事全部达到钻石", symbolName: "crown.fill"),
        .init(id: "housewarming", name: "乔迁之喜", categoryName: "家园", detail: "家园升至 Lv2", symbolName: "house.fill"),
        .init(id: "palace", name: "海洋宫殿", categoryName: "家园", detail: "家园达到 Lv5", symbolName: "crown.fill"),
        .init(id: "generation_2", name: "第 2 代", categoryName: "传承", detail: "世代数 ≥ 2", symbolName: "arrow.triangle.2.circlepath"),
        .init(id: "generation_3", name: "第 3 代", categoryName: "传承", detail: "世代数 ≥ 3", symbolName: "arrow.triangle.2.circlepath")
    ]

    static func achievement(id: String) -> AchievementDefinition? {
        achievements.first { $0.id == id }
    }
}

nonisolated enum TitleCatalog {
    static let titles: [TitleDefinition] = [
        .init(id: "gourmet", name: "美食家", conditionText: "点亮美食图鉴全部 6 种食品（奖励 100 贝壳）", symbolName: "fork.knife"),
        .init(id: "work_emperor", name: "打工皇帝", conditionText: "点亮职业图鉴全部 8 个岗位（奖励 200 贝壳）", symbolName: "briefcase.fill"),
        .init(id: "explorer", name: "探险家", conditionText: "点亮冒险图鉴全部地点与纪念品（奖励 200 贝壳）", symbolName: "map.fill"),
        .init(id: "all_round_champion", name: "全能冠军", conditionText: "三大赛事全部达到钻石（奖励 300 贝壳）", symbolName: "trophy.fill"),
        .init(id: "knowledge_king", name: "知识王者", conditionText: "知识竞赛达到钻石", symbolName: "brain.head.profile"),
        .init(id: "fitness_king", name: "体能王者", conditionText: "体能大赛达到钻石", symbolName: "figure.run"),
        .init(id: "talent_star", name: "才艺之星", conditionText: "才艺大赛达到钻石", symbolName: "theatermasks.fill"),
        .init(id: "path_of_learning", name: "学识之路", conditionText: "达成成就「大学毕业」", symbolName: "graduationcap.fill"),
        .init(id: "coming_of_age", name: "成年礼", conditionText: "达成成就「成年礼」", symbolName: "tortoise.fill")
    ]

    static func title(id: String) -> TitleDefinition? {
        titles.first { $0.id == id }
    }
}
