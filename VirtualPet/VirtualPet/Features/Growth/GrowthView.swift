import SwiftUI

struct GrowthView: View {
    let store: GameStore
    @State private var segment = 0

    private let segments = [
        GameSegment(id: 0, title: "打工"),
        GameSegment(id: 1, title: "学习"),
        GameSegment(id: 2, title: "赛事"),
        GameSegment(id: 3, title: "冒险")
    ]

    var body: some View {
        ZStack {
            GameBackground()
            if let state = store.state {
                content(state)
            }
        }
    }

    private func content(_ state: GameState) -> some View {
        VStack(spacing: 0) {
            GamePageHeader(title: "成长")
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    attributeCard(state)
                    GameSegmentedBar(segments: segments, selected: $segment)
                    if let occupation = state.activeOccupation {
                        GameSectionTitle(title: "进行中")
                        GameCard(padding: 12) {
                            ActivityProgressView(occupation: occupation)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    switch segment {
                    case 0:
                        jobCards(state)
                    case 1:
                        courseCards(state)
                    case 2:
                        leagueCards(state)
                    default:
                        adventureCards(state)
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

    // MARK: - 属性卡

    private func attributeCard(_ state: GameState) -> some View {
        GameCard(padding: 10) {
            HStack(spacing: 4) {
                attributeItem("智力", "brain.head.profile", "\(state.attributes.intelligence)", tint: GameTheme.sky)
                attributeItem("体魄", "figure.run", "\(state.attributes.physique)", tint: GameTheme.leaf)
                attributeItem("魅力", "sparkles", "\(state.attributes.charm)", tint: GameTheme.primary)
                attributeItem("学历", "graduationcap.fill", state.education.displayName, tint: GameTheme.lilac)
                attributeItem("等级", "star.fill", "\(state.level)", tint: GameTheme.goldDeep)
            }
        }
    }

    private func attributeItem(_ title: String, _ symbol: String, _ value: String, tint: Color) -> some View {
        VStack(spacing: 3) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(tint)
            Text(value)
                .font(.game(15, weight: .heavy))
                .foregroundStyle(GameTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(title)
                .font(.game(11, weight: .bold))
                .foregroundStyle(GameTheme.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title) \(value)")
    }

    // MARK: - 打工

    @ViewBuilder
    private func jobCards(_ state: GameState) -> some View {
        GameSectionTitle(title: JobCategory.basic.displayName)
        ForEach(JobCatalog.basicJobs) { job in
            jobCard(job, state: state)
        }
        GameSectionTitle(title: JobCategory.specialty.displayName)
            .padding(.top, 4)
        ForEach(JobCatalog.specialtyJobs) { job in
            jobCard(job, state: state)
        }
    }

    private func jobCard(_ job: JobDefinition, state: GameState) -> some View {
        itemCard(
            symbol: job.symbolName,
            tint: GameTheme.warning,
            title: job.name,
            details: [
                "门槛：\(job.requirementText)",
                "时长：\(job.durationText)　消耗：\(job.costText)",
                "收益：\(job.rewardText)",
                "熟练度：\(GameRules.jobStarText(count: state.jobCounts[job.id] ?? 0))"
            ],
            status: jobStatus(job, state: state)
        ) { _ = store.startJob(id: job.id) }
    }

    private func jobStatus(_ job: JobDefinition, state: GameState) -> ActionStatus {
        if state.activity == .working, state.activityID == job.id {
            return ActionStatus(title: "进行中", enabled: false)
        }
        if let busy = busyTitle(state) { return ActionStatus(title: busy, enabled: false) }
        if state.isSick { return ActionStatus(title: "生病中", enabled: false) }
        if !job.requirementMet(by: state) { return ActionStatus(title: "未达门槛", enabled: false) }
        if state.stats.energy < job.costEnergy { return ActionStatus(title: "精力不足", enabled: false) }
        return ActionStatus(title: "开始", enabled: true)
    }

    // MARK: - 学习

    @ViewBuilder
    private func courseCards(_ state: GameState) -> some View {
        GameSectionTitle(title: CourseCategory.basic.displayName)
        ForEach(CourseCatalog.basicCourses) { course in
            courseCard(course, state: state)
        }
        GameSectionTitle(title: CourseCategory.advanced.displayName)
            .padding(.top, 4)
        ForEach(CourseCatalog.advancedCourses) { course in
            courseCard(course, state: state)
        }
    }

    private func courseCard(_ course: CourseDefinition, state: GameState) -> some View {
        let done = GameRules.completedLessons(for: course, state: state)
        var details: [String]
        if done > 0 {
            details = [
                "门槛：\(course.requirementText)",
                "时长：\(course.durationText) × \(course.lessonCount) 节　进度：第 \(done + 1)/\(course.lessonCount) 节　学费：已缴",
                "收益：\(course.rewardText)"
            ]
        } else if course.lessonCount > 1 {
            details = [
                "门槛：\(course.requirementText)",
                "时长：\(course.durationText) × \(course.lessonCount) 节　进度：第 1/\(course.lessonCount) 节　学费 \(store.payableTuition(for: course)) 贝壳",
                "收益：\(course.rewardText)"
            ]
        } else {
            details = [
                "门槛：\(course.requirementText)",
                "时长：\(course.durationText)　学费 \(store.payableTuition(for: course)) 贝壳",
                "收益：\(course.rewardText)"
            ]
        }
        if course.repeatable {
            details.append("每日 1 次上限")
        }
        return itemCard(
            symbol: course.symbolName,
            tint: GameTheme.sky,
            title: course.name,
            details: details,
            status: courseStatus(course, state: state)
        ) { _ = store.startCourse(id: course.id) }
    }

    private func courseStatus(_ course: CourseDefinition, state: GameState) -> ActionStatus {
        if state.activity == .studying, state.activityID == course.id {
            return ActionStatus(title: "进行中", enabled: false)
        }
        if GameRules.courseAlreadyCompleted(course, state: state) {
            return ActionStatus(title: "已完成", enabled: false)
        }
        if GameRules.completedLessons(for: course, state: state) > 0 {
            if let busy = busyTitle(state) { return ActionStatus(title: busy, enabled: false) }
            if state.isSick { return ActionStatus(title: "生病中", enabled: false) }
            return ActionStatus(title: "继续", enabled: true)
        }
        if GameRules.courseAttributeMaxed(course, state: state) {
            return ActionStatus(title: "已满级", enabled: false)
        }
        if course.repeatable, store.hasStudiedToday(courseID: course.id) {
            return ActionStatus(title: "今日已上", enabled: false)
        }
        if let busy = busyTitle(state) { return ActionStatus(title: busy, enabled: false) }
        if state.isSick { return ActionStatus(title: "生病中", enabled: false) }
        if !course.requirementMet(by: state) { return ActionStatus(title: "未达门槛", enabled: false) }
        if state.currency < store.payableTuition(for: course) { return ActionStatus(title: "贝壳不足", enabled: false) }
        return ActionStatus(title: "报名", enabled: true)
    }

    // MARK: - 赛事

    @ViewBuilder
    private func leagueCards(_ state: GameState) -> some View {
        GameSectionTitle(title: "赛事")
        ForEach(LeagueEvent.allCases) { event in
            leagueCard(event, state: state)
        }
    }

    private func leagueCard(_ event: LeagueEvent, state: GameState) -> some View {
        let highest = LeagueCatalog.highestTier(for: event, medals: state.codex.medals)
        let next = LeagueCatalog.nextTier(for: event, medals: state.codex.medals)
        var details = ["当前段位：\(highest?.displayName ?? "无")"]
        if let next {
            details.append("下一段位：\(next.displayName)　\(event.attribute.displayName) ≥ \(next.threshold)")
            details.append("奖励：贝壳 \(next.rewardShells)、成长值 \(next.rewardGrowth)")
        } else {
            details.append("已达最高段位")
        }
        return itemCard(
            symbol: event.symbolName,
            tint: GameTheme.goldDeep,
            title: event.name,
            details: details,
            status: leagueStatus(event, state: state, next: next)
        ) { _ = store.challengeLeague(event: event) }
    }

    private func leagueStatus(_ event: LeagueEvent, state: GameState, next: LeagueTier?) -> ActionStatus {
        if let busy = busyTitle(state) { return ActionStatus(title: busy, enabled: false) }
        if state.isSick { return ActionStatus(title: "生病中", enabled: false) }
        guard let next else { return ActionStatus(title: "已完成", enabled: false) }
        if event.attribute.value(in: state.attributes) < next.threshold {
            return ActionStatus(title: "属性不足", enabled: false)
        }
        return ActionStatus(title: "挑战", enabled: true)
    }

    // MARK: - 冒险

    @ViewBuilder
    private func adventureCards(_ state: GameState) -> some View {
        GameSectionTitle(title: "冒险")
        ForEach(AdventureCatalog.locations) { location in
            adventureCard(location, state: state)
        }
    }

    private func adventureCard(_ location: AdventureLocation, state: GameState) -> some View {
        itemCard(
            symbol: location.symbolName,
            tint: GameTheme.leaf,
            title: location.name,
            details: [
                "门槛：\(location.requirementText)",
                "时长：\(location.durationText)　消耗：\(location.costText)",
                "带回：\(location.rewardText)",
                "掉落：\(location.dropNames.joined(separator: "、"))（每 \(location.dropInterval) 次必掉 1 件，进度 \(state.adventureDropProgress[location.id] ?? 0)/\(location.dropInterval)）"
            ],
            status: adventureStatus(location, state: state)
        ) { _ = store.startAdventure(id: location.id) }
    }

    private func adventureStatus(_ location: AdventureLocation, state: GameState) -> ActionStatus {
        if state.activity == .adventuring, state.activityID == location.id {
            return ActionStatus(title: "进行中", enabled: false)
        }
        if let busy = busyTitle(state) { return ActionStatus(title: busy, enabled: false) }
        if state.isSick { return ActionStatus(title: "生病中", enabled: false) }
        if !location.requirementMet(by: state) { return ActionStatus(title: "未达门槛", enabled: false) }
        if state.stats.energy < location.costEnergy { return ActionStatus(title: "精力不足", enabled: false) }
        return ActionStatus(title: "出发", enabled: true)
    }

    // MARK: - 共享组件

    private func busyTitle(_ state: GameState) -> String? {
        switch state.activity {
        case .idle:
            return nil
        case .sleeping:
            return "睡觉中"
        case .working, .studying, .adventuring:
            return "忙碌中"
        }
    }

    private func itemCard(
        symbol: String,
        tint: Color,
        title: String,
        details: [String],
        status: ActionStatus,
        action: @escaping () -> Void
    ) -> some View {
        GameCard(padding: 12) {
            HStack(alignment: .top, spacing: 10) {
                GameIconBadge(symbol: symbol, tint: tint)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.game(15, weight: .bold))
                        .foregroundStyle(GameTheme.textPrimary)
                    ForEach(Array(details.enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.gameCaption)
                            .foregroundStyle(GameTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 4)
                statusButton(status, action: action)
            }
        }
    }

    @ViewBuilder
    private func statusButton(_ status: ActionStatus, action: @escaping () -> Void) -> some View {
        if status.enabled {
            Button(status.title, action: action)
                .buttonStyle(GamePrimaryButtonStyle(fontSize: 13))
        } else {
            Button(status.title) {}
                .buttonStyle(GameSecondaryButtonStyle(fontSize: 13))
                .disabled(true)
        }
    }
}

private struct ActionStatus {
    let title: String
    let enabled: Bool
}

#Preview {
    GrowthView(store: .preview())
}
