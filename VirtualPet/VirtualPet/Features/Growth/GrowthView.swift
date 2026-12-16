import SwiftUI

struct GrowthView: View {
    let store: GameStore
    @State private var segment = 0

    var body: some View {
        NavigationStack {
            Group {
                if let state = store.state {
                    content(state)
                } else {
                    Color.clear
                }
            }
            .navigationTitle("成长")
        }
    }

    @ViewBuilder
    private func content(_ state: GameState) -> some View {
        VStack(spacing: 0) {
            attributeCard(state)
                .padding(.horizontal)
                .padding(.bottom, 8)
            Picker("", selection: $segment) {
                Text("打工").tag(0)
                Text("学习").tag(1)
                Text("赛事").tag(2)
                Text("冒险").tag(3)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.bottom, 8)
            List {
                if let occupation = state.activeOccupation {
                    Section("进行中") {
                        ActivityProgressView(occupation: occupation)
                    }
                }
                switch segment {
                case 0:
                    jobSections(state)
                case 1:
                    courseSections(state)
                case 2:
                    leagueSection(state)
                default:
                    adventureSection(state)
                }
            }
        }
    }

    // MARK: - 属性卡

    private func attributeCard(_ state: GameState) -> some View {
        HStack(spacing: 4) {
            attributeItem("智力", "brain.head.profile", "\(state.attributes.intelligence)")
            attributeItem("体魄", "figure.run", "\(state.attributes.physique)")
            attributeItem("魅力", "sparkles", "\(state.attributes.charm)")
            attributeItem("学历", "graduationcap.fill", state.education.displayName)
            attributeItem("等级", "star.fill", "\(state.level)")
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 6)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func attributeItem(_ title: String, _ symbol: String, _ value: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.headline.monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Label(title, systemImage: symbol)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title) \(value)")
    }

    // MARK: - 打工

    @ViewBuilder
    private func jobSections(_ state: GameState) -> some View {
        jobSection(title: JobCategory.basic.displayName, jobs: JobCatalog.basicJobs, state: state)
        jobSection(title: JobCategory.specialty.displayName, jobs: JobCatalog.specialtyJobs, state: state)
    }

    private func jobSection(title: String, jobs: [JobDefinition], state: GameState) -> some View {
        Section(title) {
            ForEach(jobs) { job in
                jobRow(job, state: state)
            }
        }
    }

    private func jobRow(_ job: JobDefinition, state: GameState) -> some View {
        let status = jobStatus(job, state: state)
        return HStack(spacing: 10) {
            rowIcon(job.symbolName)
            VStack(alignment: .leading, spacing: 2) {
                Text(job.name)
                    .font(.subheadline.weight(.semibold))
                detailText("门槛：\(job.requirementText)")
                detailText("时长：\(job.durationText)　消耗：\(job.costText)")
                detailText("收益：\(job.rewardText)")
            }
            Spacer(minLength: 4)
            statusButton(status) { _ = store.startJob(id: job.id) }
        }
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
    private func courseSections(_ state: GameState) -> some View {
        courseSection(title: CourseCategory.basic.displayName, courses: CourseCatalog.basicCourses, state: state)
        courseSection(title: CourseCategory.advanced.displayName, courses: CourseCatalog.advancedCourses, state: state)
    }

    private func courseSection(title: String, courses: [CourseDefinition], state: GameState) -> some View {
        Section(title) {
            ForEach(courses) { course in
                courseRow(course, state: state)
            }
        }
    }

    private func courseRow(_ course: CourseDefinition, state: GameState) -> some View {
        let status = courseStatus(course, state: state)
        return HStack(spacing: 10) {
            rowIcon(course.symbolName)
            VStack(alignment: .leading, spacing: 2) {
                Text(course.name)
                    .font(.subheadline.weight(.semibold))
                detailText("门槛：\(course.requirementText)")
                detailText("时长：\(course.durationText)　\(course.tuitionText)")
                detailText("收益：\(course.rewardText)")
            }
            Spacer(minLength: 4)
            statusButton(status) { _ = store.startCourse(id: course.id) }
        }
    }

    private func courseStatus(_ course: CourseDefinition, state: GameState) -> ActionStatus {
        if state.activity == .studying, state.activityID == course.id {
            return ActionStatus(title: "进行中", enabled: false)
        }
        if GameRules.courseAlreadyCompleted(course, state: state) {
            return ActionStatus(title: "已完成", enabled: false)
        }
        if GameRules.courseAttributeMaxed(course, state: state) {
            return ActionStatus(title: "已满级", enabled: false)
        }
        if let busy = busyTitle(state) { return ActionStatus(title: busy, enabled: false) }
        if state.isSick { return ActionStatus(title: "生病中", enabled: false) }
        if !course.requirementMet(by: state) { return ActionStatus(title: "未达门槛", enabled: false) }
        if state.currency < course.tuition { return ActionStatus(title: "贝壳不足", enabled: false) }
        return ActionStatus(title: "报名", enabled: true)
    }

    // MARK: - 赛事

    private func leagueSection(_ state: GameState) -> some View {
        Section("赛事") {
            ForEach(LeagueEvent.allCases) { event in
                leagueRow(event, state: state)
            }
        }
    }

    private func leagueRow(_ event: LeagueEvent, state: GameState) -> some View {
        let highest = LeagueCatalog.highestTier(for: event, medals: state.codex.medals)
        let next = LeagueCatalog.nextTier(for: event, medals: state.codex.medals)
        let status = leagueStatus(event, state: state, next: next)
        return HStack(spacing: 10) {
            rowIcon(event.symbolName)
            VStack(alignment: .leading, spacing: 2) {
                Text(event.name)
                    .font(.subheadline.weight(.semibold))
                detailText("当前段位：\(highest?.displayName ?? "无")")
                if let next {
                    detailText("下一段位：\(next.displayName)　\(event.attribute.displayName) ≥ \(next.threshold)")
                    detailText("奖励：贝壳 \(next.rewardShells)、成长值 \(next.rewardGrowth)")
                } else {
                    detailText("已达最高段位")
                }
            }
            Spacer(minLength: 4)
            statusButton(status) { _ = store.challengeLeague(event: event) }
        }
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

    private func adventureSection(_ state: GameState) -> some View {
        Section("冒险") {
            ForEach(AdventureCatalog.locations) { location in
                adventureRow(location, state: state)
            }
        }
    }

    private func adventureRow(_ location: AdventureLocation, state: GameState) -> some View {
        let status = adventureStatus(location, state: state)
        return HStack(spacing: 10) {
            rowIcon(location.symbolName)
            VStack(alignment: .leading, spacing: 2) {
                Text(location.name)
                    .font(.subheadline.weight(.semibold))
                detailText("门槛：\(location.requirementText)")
                detailText("时长：\(location.durationText)　消耗：\(location.costText)")
                detailText("带回：\(location.rewardText)")
                detailText("掉落：\(location.dropNames.joined(separator: "、"))")
            }
            Spacer(minLength: 4)
            statusButton(status) { _ = store.startAdventure(id: location.id) }
        }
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

    private func rowIcon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.title3)
            .frame(width: 28)
            .foregroundStyle(.tint)
    }

    private func detailText(_ text: String) -> some View {
        Text(text)
            .font(.caption2)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func statusButton(_ status: ActionStatus, action: @escaping () -> Void) -> some View {
        Button(status.title, action: action)
            .buttonStyle(.borderedProminent)
            .disabled(!status.enabled)
    }
}

private struct ActionStatus {
    let title: String
    let enabled: Bool
}

#Preview {
    GrowthView(store: .preview())
}
