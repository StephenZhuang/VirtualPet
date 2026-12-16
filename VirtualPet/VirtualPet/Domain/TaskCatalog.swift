import Foundation

nonisolated struct DailyTaskDefinition: Identifiable, Equatable {
    let id: String
    let name: String
    let detail: String
    let target: Int
    let rewardShells: Int
    let rewardGrowth: Int
    let symbolName: String

    var rewardText: String { "贝壳 \(rewardShells) + 成长值 \(rewardGrowth)" }
}

nonisolated struct OnboardingStepDefinition: Identifiable, Equatable {
    /// 完成该步骤后的 step 值（1…6）
    let step: Int
    let title: String
    let detail: String
    let rewardShells: Int

    var id: Int { step }
}

nonisolated enum TaskCatalog {
    static let dailyTasks: [DailyTaskDefinition] = [
        .init(
            id: "feed_twice", name: "投喂小能手", detail: "喂食 2 次",
            target: 2, rewardShells: 10, rewardGrowth: 5, symbolName: "fork.knife"
        ),
        .init(
            id: "work_once", name: "勤奋打工龟", detail: "完成 1 次打工",
            target: 1, rewardShells: 15, rewardGrowth: 5, symbolName: "briefcase.fill"
        ),
        .init(
            id: "study_once", name: "好学小龟", detail: "完成 1 次学习",
            target: 1, rewardShells: 10, rewardGrowth: 5, symbolName: "book.fill"
        )
    ]

    static let onboardingSteps: [OnboardingStepDefinition] = [
        .init(step: 1, title: "购买食品并喂食", detail: "在商店购买任意 1 份食品，并给宠物喂食", rewardShells: 15),
        .init(step: 2, title: "购买清洁用品并洗澡", detail: "购买 1 个清洁用品，并给宠物洗澡", rewardShells: 15),
        .init(step: 3, title: "购买玩具并玩耍", detail: "购买 1 个玩具，并陪宠物玩耍", rewardShells: 15),
        .init(step: 4, title: "完成 1 次「发传单」", detail: "在成长 Tab 的打工分段开始并完成", rewardShells: 20),
        .init(step: 5, title: "完成「小学课程」", detail: "在成长 Tab 的学习分段报名并完成", rewardShells: 50),
        .init(step: 6, title: "完成 1 次「餐厅服务员」", detail: "获得小学学历后打工完成", rewardShells: 50)
    ]

    static let onboardingStepCount = 6

    static func dailyTask(id: String) -> DailyTaskDefinition? {
        dailyTasks.first { $0.id == id }
    }

    static func onboardingStep(step: Int) -> OnboardingStepDefinition? {
        onboardingSteps.first { $0.step == step }
    }
}
