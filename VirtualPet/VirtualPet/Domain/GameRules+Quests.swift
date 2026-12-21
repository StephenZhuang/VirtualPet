import Foundation

// MARK: - 每日委托 / 周常目标

nonisolated extension GameRules {
    // MARK: 进度累计

    static func incrementCommissionProgress(
        _ state: inout GameState,
        action: QuestAction,
        by amount: Int = 1,
        at now: Date,
        calendar: Calendar = .current
    ) {
        refreshDailyIfNeeded(&state, at: now, calendar: calendar)
        for id in state.daily.commissionIDs {
            guard let commission = DailyCommissionCatalog.commission(id: id),
                  commission.action == action else { continue }
            let current = state.daily.commissionProgress[id] ?? 0
            state.daily.commissionProgress[id] = min(commission.target, current + amount)
        }
    }

    static func incrementWeeklyProgress(
        _ state: inout GameState,
        action: QuestAction,
        by amount: Int = 1,
        at now: Date,
        calendar: Calendar = .current
    ) {
        refreshWeeklyIfNeeded(&state, at: now, calendar: calendar)
        for goal in WeeklyGoalCatalog.goals where goal.action == action {
            let current = state.weekly.progress[goal.id] ?? 0
            state.weekly.progress[goal.id] = min(goal.target, current + amount)
        }
    }

    // MARK: 可领取判定

    static func canClaimCommission(_ state: GameState, id: String) -> Bool {
        guard let commission = DailyCommissionCatalog.commission(id: id),
              state.daily.commissionIDs.contains(id) else { return false }
        return (state.daily.commissionProgress[id] ?? 0) >= commission.target
            && !state.daily.commissionClaimed.contains(id)
    }

    static func hasClaimableCommission(_ state: GameState) -> Bool {
        state.daily.commissionIDs.contains { canClaimCommission(state, id: $0) }
    }

    static func canClaimWeeklyGoal(_ state: GameState, id: String) -> Bool {
        guard let goal = WeeklyGoalCatalog.goal(id: id) else { return false }
        return (state.weekly.progress[id] ?? 0) >= goal.target
            && !state.weekly.claimed.contains(id)
    }

    static func hasClaimableWeeklyGoal(_ state: GameState) -> Bool {
        WeeklyGoalCatalog.goals.contains { canClaimWeeklyGoal(state, id: $0.id) }
    }

    static func hasClaimableTask(_ state: GameState) -> Bool {
        hasClaimableDailyTask(state) || hasClaimableCommission(state) || hasClaimableWeeklyGoal(state)
    }

    // MARK: 领取

    static func claimCommission(
        _ state: inout GameState,
        id: String,
        at now: Date,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        refreshDailyIfNeeded(&state, at: now, calendar: calendar)
        guard let commission = DailyCommissionCatalog.commission(id: id),
              state.daily.commissionIDs.contains(id) else { return .unknownItem }
        guard !state.daily.commissionClaimed.contains(id) else { return .alreadyClaimed }
        guard (state.daily.commissionProgress[id] ?? 0) >= commission.target else { return .taskNotComplete }
        state.daily.commissionClaimed.append(id)
        state.currency += commission.rewardShells
        state.growthXp += commission.rewardGrowth
        // .commissionClaimed 事件由 recordProgressEvents 对比前后状态生成
        evaluateProgress(&state, at: now, calendar: calendar, log: log)
        return nil
    }

    static func claimWeeklyGoal(
        _ state: inout GameState,
        id: String,
        at now: Date,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        refreshWeeklyIfNeeded(&state, at: now, calendar: calendar)
        guard let goal = WeeklyGoalCatalog.goal(id: id) else { return .unknownItem }
        guard !state.weekly.claimed.contains(id) else { return .alreadyClaimed }
        guard (state.weekly.progress[id] ?? 0) >= goal.target else { return .taskNotComplete }
        state.weekly.claimed.append(id)
        state.currency += goal.rewardShells
        state.growthXp += goal.rewardGrowth
        // .weeklyGoalClaimed 事件由 recordProgressEvents 对比前后状态生成
        evaluateProgress(&state, at: now, calendar: calendar, log: log)
        return nil
    }
}
