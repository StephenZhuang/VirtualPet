import SwiftUI

struct TasksView: View {
    let store: GameStore

    var body: some View {
        NavigationStack {
            Group {
                if let state = store.state {
                    content(state)
                } else {
                    Color.clear
                }
            }
            .navigationTitle("任务")
        }
    }

    private func content(_ state: GameState) -> some View {
        List {
            Section("日常任务") {
                ForEach(TaskCatalog.dailyTasks) { task in
                    dailyRow(task, state: state)
                }
            }
            Section {
                ForEach(TaskCatalog.onboardingSteps) { step in
                    onboardingRow(step, state: state)
                }
            } header: {
                HStack {
                    Text("新手任务链")
                    Spacer()
                    Text("\(state.onboarding.step)/\(TaskCatalog.onboardingStepCount)")
                        .monospacedDigit()
                }
            }
        }
    }

    private func dailyRow(_ task: DailyTaskDefinition, state: GameState) -> some View {
        let progress = min(task.target, state.daily.taskProgress[task.id] ?? 0)
        let claimed = state.daily.taskClaimed.contains(task.id)
        return HStack(spacing: 10) {
            Image(systemName: task.symbolName)
                .font(.title3)
                .frame(width: 28)
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(task.name)
                        .font(.subheadline.weight(.semibold))
                    Text("\(progress)/\(task.target)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Text("\(task.detail) · \(task.rewardText)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            if claimed {
                Label("已领取", systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Button("领取") { _ = store.claimDailyTask(id: task.id) }
                    .buttonStyle(.borderedProminent)
                    .disabled(!store.canClaimDailyTask(task.id))
            }
        }
    }

    private func onboardingRow(_ step: OnboardingStepDefinition, state: GameState) -> some View {
        let completed = step.step <= state.onboarding.step
        let current = step.step == state.onboarding.step + 1
        return HStack(alignment: .top, spacing: 10) {
            Image(systemName: iconName(completed: completed, current: current))
                .frame(width: 24)
                .foregroundStyle(iconColor(completed: completed, current: current))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(step.title)
                        .font(.subheadline.weight(.semibold))
                    if current {
                        Text("进行中")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color.accentColor))
                    }
                }
                Text(step.detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text("奖励 贝壳 \(step.rewardShells)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .opacity(completed || current ? 1 : 0.6)
    }

    private func iconName(completed: Bool, current: Bool) -> String {
        if completed { return "checkmark.circle.fill" }
        if current { return "circle.inset.filled" }
        return "lock.fill"
    }

    private func iconColor(completed: Bool, current: Bool) -> Color {
        if completed { return .green }
        if current { return .accentColor }
        return .secondary
    }
}

#Preview {
    TasksView(store: .preview())
}
