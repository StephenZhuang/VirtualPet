import SwiftUI

struct TasksView: View {
    let store: GameStore

    var body: some View {
        ZStack {
            GameBackground()
            if let state = store.state {
                content(state)
            }
        }
    }

    private func content(_ state: GameState) -> some View {
        let commissions = state.daily.commissionIDs.compactMap { DailyCommissionCatalog.commission(id: $0) }
        return VStack(spacing: 0) {
            GamePageHeader(title: "任务")
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    GameSectionTitle(title: "日常任务")
                    ForEach(TaskCatalog.dailyTasks) { task in
                        dailyCard(task, state: state)
                    }
                    if !commissions.isEmpty {
                        GameSectionTitle(title: "今日委托")
                            .padding(.top, 6)
                        ForEach(commissions) { commission in
                            commissionCard(commission, state: state)
                        }
                    }
                    GameSectionTitle(title: "本周目标")
                        .padding(.top, 6)
                    ForEach(WeeklyGoalCatalog.goals) { goal in
                        weeklyGoalCard(goal, state: state)
                    }
                    GameSectionTitle(
                        title: "新手任务链",
                        trailing: "\(state.onboarding.step)/\(TaskCatalog.onboardingStepCount)"
                    )
                    .padding(.top, 6)
                    ForEach(TaskCatalog.onboardingSteps) { step in
                        onboardingCard(step, state: state)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: - 日常任务 / 每日委托 / 周常目标

    private func dailyCard(_ task: DailyTaskDefinition, state: GameState) -> some View {
        let progress = min(task.target, state.daily.taskProgress[task.id] ?? 0)
        let claimed = state.daily.taskClaimed.contains(task.id)
        let claimable = store.canClaimDailyTask(task.id)
        return questCard(
            symbol: task.symbolName,
            tint: claimed ? GameTheme.leaf : GameTheme.goldDeep,
            title: task.name,
            subtitle: "\(task.detail) · \(task.rewardText)",
            progress: progress,
            target: task.target,
            claimed: claimed,
            claimable: claimable
        ) {
            _ = store.claimDailyTask(id: task.id)
        }
    }

    private func commissionCard(_ commission: DailyCommissionDefinition, state: GameState) -> some View {
        let progress = min(commission.target, state.daily.commissionProgress[commission.id] ?? 0)
        let claimed = state.daily.commissionClaimed.contains(commission.id)
        let claimable = store.canClaimCommission(commission.id)
        return questCard(
            symbol: commission.symbolName,
            tint: claimed ? GameTheme.leaf : GameTheme.primary,
            title: commission.name,
            subtitle: "\(commission.detail) · \(commission.rewardText)",
            progress: progress,
            target: commission.target,
            claimed: claimed,
            claimable: claimable
        ) {
            _ = store.claimCommission(id: commission.id)
        }
    }

    private func weeklyGoalCard(_ goal: WeeklyGoalDefinition, state: GameState) -> some View {
        let progress = min(goal.target, state.weekly.progress[goal.id] ?? 0)
        let claimed = state.weekly.claimed.contains(goal.id)
        let claimable = store.canClaimWeeklyGoal(goal.id)
        return questCard(
            symbol: goal.symbolName,
            tint: claimed ? GameTheme.leaf : GameTheme.lilac,
            title: goal.name,
            subtitle: goal.rewardText,
            progress: progress,
            target: goal.target,
            claimed: claimed,
            claimable: claimable
        ) {
            _ = store.claimWeeklyGoal(id: goal.id)
        }
    }

    private func questCard(
        symbol: String,
        tint: Color,
        title: String,
        subtitle: String,
        progress: Int,
        target: Int,
        claimed: Bool,
        claimable: Bool,
        onClaim: @escaping () -> Void
    ) -> some View {
        GameCard(padding: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    GameIconBadge(symbol: symbol, tint: tint)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.game(15, weight: .bold))
                            .foregroundStyle(GameTheme.textPrimary)
                        Text(subtitle)
                            .font(.gameCaption)
                            .foregroundStyle(GameTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 4)
                    Text("\(progress)/\(target)")
                        .font(.game(13, weight: .bold))
                        .foregroundStyle(GameTheme.textSecondary)
                        .monospacedDigit()
                }
                HStack(spacing: 10) {
                    GameProgressBar(
                        progress: Double(progress) / Double(max(1, target)),
                        tint: progress >= target ? GameTheme.leaf : GameTheme.primary,
                        height: 8
                    )
                    if claimed {
                        Text("已领取")
                            .font(.game(12, weight: .bold))
                            .foregroundStyle(GameTheme.leafDeep)
                    } else {
                        Button("领取", action: onClaim)
                            .buttonStyle(GamePrimaryButtonStyle(fontSize: 13))
                            .disabled(!claimable)
                    }
                }
            }
        }
    }

    // MARK: - 新手任务链

    private func onboardingCard(_ step: OnboardingStepDefinition, state: GameState) -> some View {
        let completed = step.step <= state.onboarding.step
        let current = step.step == state.onboarding.step + 1
        return GameCard(padding: 12) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: stepIcon(completed: completed, current: current))
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(stepTint(completed: completed, current: current))
                    .frame(width: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(step.title)
                            .font(.game(15, weight: .bold))
                            .foregroundStyle(GameTheme.textPrimary)
                        if current {
                            Text("进行中")
                                .font(.game(10, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(GameTheme.primary, in: Capsule())
                        }
                    }
                    Text(step.detail)
                        .font(.gameCaption)
                        .foregroundStyle(GameTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("奖励 贝壳 \(step.rewardShells)")
                        .font(.gameCaptionBold)
                        .foregroundStyle(GameTheme.goldDeep)
                }
                Spacer(minLength: 0)
            }
        }
        .opacity(completed || current ? 1 : 0.62)
    }

    private func stepIcon(completed: Bool, current: Bool) -> String {
        if completed { return "checkmark.circle.fill" }
        if current { return "circle.inset.filled" }
        return "lock.fill"
    }

    private func stepTint(completed: Bool, current: Bool) -> Color {
        if completed { return GameTheme.leaf }
        if current { return GameTheme.primary }
        return GameTheme.textSecondary.opacity(0.6)
    }
}

#Preview {
    TasksView(store: .preview())
}
