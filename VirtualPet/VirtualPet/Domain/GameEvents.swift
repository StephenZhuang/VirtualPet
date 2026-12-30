import Foundation

/// 短音效标识（与打包音频资源一一对应）
nonisolated enum SoundEffect: String, CaseIterable, Equatable {
    case tap, purchase, feed, bath, play, hello, sleep, wake, levelUp, claim, sick, heal, crack, hatch

    var resourceName: String {
        switch self {
        case .tap: return "sfx_tap"
        case .purchase: return "sfx_purchase"
        case .feed: return "sfx_feed"
        case .bath: return "sfx_bath"
        case .play: return "sfx_play"
        case .hello: return "sfx_hello"
        case .sleep: return "sfx_sleep"
        case .wake: return "sfx_wake"
        case .levelUp: return "sfx_levelup"
        case .claim: return "sfx_claim"
        case .sick: return "sfx_sick"
        case .heal: return "sfx_heal"
        case .crack: return "sfx_crack"
        case .hatch: return "sfx_hatch"
        }
    }
}

/// 规则层产生的事件，用于 toast 文案与音效映射
nonisolated enum GameEvent: Equatable {
    case jobCompleted(jobID: String, shells: Int, growth: Int)
    case courseCompleted(courseID: String, growth: Int)
    case adventureCompleted(locationID: String, shells: Int, growth: Int, dropID: String)
    case activityRemainingCancelled(title: String, remaining: Int)
    case activityReserved(title: String, count: Int)
    case activityReservationCancelled(title: String)
    case activityQueueStarted(title: String)
    case activityQueueFailed(title: String, reason: String)
    case stageUp(GrowthStage)
    case levelUp(Int)
    case achievementUnlocked(String)
    case titleUnlocked(String)
    case codexEntryLit(section: CodexSection, entryID: String)
    case codexCompleted(CodexSection, shells: Int)
    case dailyTaskClaimed(taskID: String)
    case jobStarUp(jobID: String, stars: Int)
    case commissionClaimed(commissionID: String)
    case weeklyGoalClaimed(goalID: String)
    case onboardingStepCompleted(step: Int, shells: Int)
    case homeUpgraded(Int)
    case leaguePromoted(event: LeagueEvent, tier: LeagueTier)
    case generationBorn(Int)
    case sickBegan
    case cured

    var toastText: String? {
        switch self {
        case .jobCompleted(let jobID, let shells, let growth):
            let name = JobCatalog.job(id: jobID)?.name ?? jobID
            return "完成「\(name)」：贝壳 +\(shells)，成长值 +\(growth)"
        case .courseCompleted(let courseID, let growth):
            let name = CourseCatalog.course(id: courseID)?.name ?? courseID
            return "完成「\(name)」：成长值 +\(growth)"
        case .adventureCompleted(let locationID, let shells, let growth, let dropID):
            let name = AdventureCatalog.location(id: locationID)?.name ?? locationID
            let baseText = "「\(name)」归来：贝壳 +\(shells)，成长值 +\(growth)"
            guard !dropID.isEmpty else { return baseText }
            let dropName = ItemCatalog.consumable(id: dropID)?.name
                ?? AdventureCatalog.souvenir(id: dropID)?.name
                ?? dropID
            return "\(baseText)，带回 \(dropName)"
        case .activityRemainingCancelled(let title, let remaining):
            return "已取消剩余 \(remaining) 次「\(title)」"
        case .activityReserved(let title, let count):
            return count > 1 ? "已预约「\(title)」×\(count)" : "已预约「\(title)」"
        case .activityReservationCancelled(let title):
            return "已取消预约「\(title)」"
        case .activityQueueStarted(let title):
            return "已开始预约的「\(title)」"
        case .activityQueueFailed(let title, let reason):
            return "预约的「\(title)」未能开始（\(reason)），预约已取消"
        case .stageUp(let stage):
            return "成长为\(stage.displayName)！"
        case .levelUp(let level):
            return "升级到 Lv.\(level)！"
        case .achievementUnlocked(let id):
            let name = AchievementCatalog.achievement(id: id)?.name ?? id
            return "达成成就「\(name)」"
        case .titleUnlocked(let id):
            let name = TitleCatalog.title(id: id)?.name ?? id
            return "解锁称号「\(name)」"
        case .codexEntryLit(let section, let entryID):
            return "点亮\(section.displayName)：\(codexEntryName(section: section, entryID: entryID))"
        case .codexCompleted(let section, let shells):
            let titleName = TitleCatalog.title(id: section.titleID)?.name ?? ""
            return "\(section.displayName)完成：贝壳 +\(shells)，解锁称号「\(titleName)」"
        case .dailyTaskClaimed(let taskID):
            let name = TaskCatalog.dailyTask(id: taskID)?.name ?? taskID
            return "领取「\(name)」奖励"
        case .jobStarUp(let jobID, let stars):
            return "「\(JobCatalog.job(id: jobID)?.name ?? jobID)」升到 \(stars) 星"
        case .commissionClaimed(let commissionID):
            let name = DailyCommissionCatalog.commission(id: commissionID)?.name ?? commissionID
            return "领取「\(name)」奖励"
        case .weeklyGoalClaimed(let goalID):
            let name = WeeklyGoalCatalog.goal(id: goalID)?.name ?? goalID
            return "领取「\(name)」奖励"
        case .onboardingStepCompleted(let step, let shells):
            let name = TaskCatalog.onboardingStep(step: step)?.title ?? ""
            return "新手任务「\(name)」完成：贝壳 +\(shells)"
        case .homeUpgraded(let level):
            return "家园升级为\(HomeCatalog.home(level: level).name)！"
        case .leaguePromoted(let event, let tier):
            return "\(event.name)晋升\(tier.displayName)！"
        case .generationBorn(let generation):
            return "第 \(generation) 代诞生"
        case .sickBegan:
            return "宠物生病了，需要照顾"
        case .cured:
            return "宠物康复了"
        }
    }

    var soundEffect: SoundEffect? {
        switch self {
        case .stageUp, .levelUp:
            return .levelUp
        case .sickBegan:
            return .sick
        case .cured:
            return .heal
        case .achievementUnlocked, .titleUnlocked, .codexCompleted, .dailyTaskClaimed,
             .commissionClaimed, .weeklyGoalClaimed,
             .onboardingStepCompleted, .homeUpgraded, .leaguePromoted, .generationBorn,
             .jobCompleted, .courseCompleted, .adventureCompleted:
            return .claim
        case .codexEntryLit, .jobStarUp, .activityRemainingCancelled,
             .activityReserved, .activityReservationCancelled,
             .activityQueueStarted, .activityQueueFailed:
            return nil
        }
    }

    private func codexEntryName(section: CodexSection, entryID: String) -> String {
        switch section {
        case .foods:
            return ItemCatalog.consumable(id: entryID)?.name ?? entryID
        case .jobs:
            return JobCatalog.job(id: entryID)?.name ?? entryID
        case .adventure:
            return AdventureCatalog.location(id: entryID)?.name
                ?? AdventureCatalog.souvenir(id: entryID)?.name
                ?? entryID
        case .medals:
            return LeagueCatalog.medalName(entryID)
        }
    }
}

nonisolated final class GameEventLog {
    private(set) var events: [GameEvent] = []

    func record(_ event: GameEvent) {
        events.append(event)
    }
}
