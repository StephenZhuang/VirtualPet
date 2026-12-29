import Foundation

// MARK: - 打工 / 学习 / 冒险（活动状态机入口）

nonisolated extension GameRules {
    // MARK: 打工

    static func canStartJob(_ state: GameState, id: String) -> Bool {
        guard state.activity == .idle, !isSick(state), let job = JobCatalog.job(id: id) else { return false }
        return job.requirementMet(by: state) && state.stats.energy >= job.costEnergy
    }

    static func startJob(
        _ state: inout GameState,
        id: String,
        at now: Date,
        count: Int = 1,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        guard state.activity == .idle else { return .notIdle }
        guard !isSick(state) else { return .conditionNotMet }
        guard let job = JobCatalog.job(id: id) else { return .unknownItem }
        guard job.requirementMet(by: state) else { return .requirementNotMet }
        guard state.stats.energy >= job.costEnergy else { return .insufficientEnergy }
        let maxCount = maxJobCount(state, id: id)
        guard count >= 1, count <= maxCount else { return .invalidCount }
        state.activity = .working
        state.activityID = id
        state.activityEndAt = now.addingTimeInterval(job.duration)
        state.activityTotalCount = count
        state.activityRemainingCount = count - 1
        return nil
    }

    static func maxJobCount(_ state: GameState, id: String) -> Int {
        guard canStartJob(state, id: id), let job = JobCatalog.job(id: id) else { return 0 }
        return maxBatchCount(
            stats: state.stats,
            homeLevel: state.homeLevel,
            costEnergy: job.costEnergy,
            costSatiety: job.costSatiety,
            costCleanliness: job.costCleanliness,
            costMood: job.costMood
        ) { stats in
            stats.health > sickThreshold && job.requirementMet(by: state) && stats.energy >= job.costEnergy
        }
    }

    static let jobStarsPerLevel = 10
    static let jobMaxStars = 5

    static func jobStars(count: Int) -> Int {
        min(jobMaxStars, max(0, count) / jobStarsPerLevel)
    }

    static func jobStarText(count: Int) -> String {
        let stars = jobStars(count: count)
        let filled = String(repeating: "★", count: stars)
        let empty = String(repeating: "☆", count: jobMaxStars - stars)
        let nextThreshold = min(stars + 1, jobMaxStars) * jobStarsPerLevel
        return "\(filled)\(empty) \(min(max(0, count), nextThreshold))/\(nextThreshold)"
    }

    // MARK: 学习

    static func courseAlreadyCompleted(_ course: CourseDefinition, state: GameState) -> Bool {
        guard !course.repeatable else { return false }
        if state.completedCourses.contains(course.id) { return true }
        if let award = course.educationAward, state.education >= award { return true }
        return false
    }

    /// 非重复短课链已完成的节数（0 … N−1）
    static func completedLessons(for course: CourseDefinition, state: GameState) -> Int {
        guard !course.repeatable else { return 0 }
        return min(max(0, state.courseLessonProgress[course.id] ?? 0), max(0, course.lessonCount - 1))
    }

    static func courseAttributeMaxed(_ course: CourseDefinition, state: GameState) -> Bool {
        guard let attribute = course.capAttribute else { return false }
        return attribute.value(in: state.attributes) >= 100
    }

    static func canStartCourse(
        _ state: GameState,
        id: String,
        at now: Date,
        calendar: Calendar = .current
    ) -> Bool {
        guard state.activity == .idle, !isSick(state), let course = CourseCatalog.course(id: id) else { return false }
        if completedLessons(for: course, state: state) > 0 { return true }
        guard course.requirementMet(by: state) else { return false }
        guard !courseAlreadyCompleted(course, state: state) else { return false }
        guard !courseAttributeMaxed(course, state: state) else { return false }
        if course.repeatable, hasStudiedRepeatableToday(state, courseID: id, at: now, calendar: calendar) {
            return false
        }
        return state.currency >= tuition(for: course, at: now, calendar: calendar)
    }

    static func startCourse(
        _ state: inout GameState,
        id: String,
        at now: Date,
        count: Int = 1,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        guard state.activity == .idle else { return .notIdle }
        guard !isSick(state) else { return .conditionNotMet }
        guard let course = CourseCatalog.course(id: id) else { return .unknownItem }
        let continuing = completedLessons(for: course, state: state) > 0
        if continuing {
            let maxCount = course.lessonCount - completedLessons(for: course, state: state)
            guard count >= 1, count <= maxCount else { return .invalidCount }
        } else {
            guard course.requirementMet(by: state) else { return .requirementNotMet }
            guard !courseAlreadyCompleted(course, state: state) else { return .alreadyCompleted }
            guard !courseAttributeMaxed(course, state: state) else { return .attributeMaxed }
            refreshDailyIfNeeded(&state, at: now, calendar: calendar)
            if course.repeatable, hasStudiedRepeatableToday(state, courseID: id, at: now, calendar: calendar) {
                return .alreadyStudiedToday
            }
            let cost = tuition(for: course, at: now, calendar: calendar)
            guard state.currency >= cost else { return .insufficientShells }
            let maxCount = course.repeatable ? 1 : course.lessonCount
            guard count >= 1, count <= maxCount else { return .invalidCount }
            state.currency -= cost
            if course.repeatable {
                state.daily.repeatableDone.append(id)
            }
        }
        state.activity = .studying
        state.activityID = id
        state.activityEndAt = now.addingTimeInterval(course.duration)
        state.activityTotalCount = count
        state.activityRemainingCount = count - 1
        return nil
    }

    static func maxCourseCount(
        _ state: GameState,
        id: String,
        at now: Date,
        calendar: Calendar = .current
    ) -> Int {
        guard canStartCourse(state, id: id, at: now, calendar: calendar),
              let course = CourseCatalog.course(id: id) else { return 0 }
        if course.repeatable { return 1 }
        return course.lessonCount - completedLessons(for: course, state: state)
    }

    static func tuition(for course: CourseDefinition, at now: Date, calendar: Calendar = .current) -> Int {
        TodayTide.tide(for: now, calendar: calendar) == .tuition
            ? scaled(course.tuition, by: tuitionTideMultiplier)
            : course.tuition
    }

    static func tuitionDue(
        for course: CourseDefinition,
        state: GameState,
        at now: Date,
        calendar: Calendar = .current
    ) -> Int {
        completedLessons(for: course, state: state) > 0 ? 0 : tuition(for: course, at: now, calendar: calendar)
    }

    static func hasStudiedRepeatableToday(
        _ state: GameState,
        courseID: String,
        at now: Date,
        calendar: Calendar = .current
    ) -> Bool {
        guard state.daily.date == dayKey(for: now, calendar: calendar) else { return false }
        return state.daily.repeatableDone.contains(courseID)
    }

    // MARK: 冒险

    static func canStartAdventure(_ state: GameState, id: String) -> Bool {
        guard state.activity == .idle, !isSick(state), let location = AdventureCatalog.location(id: id) else {
            return false
        }
        return location.requirementMet(by: state) && state.stats.energy >= location.costEnergy
    }

    static func startAdventure(
        _ state: inout GameState,
        id: String,
        at now: Date,
        count: Int = 1,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        guard state.activity == .idle else { return .notIdle }
        guard !isSick(state) else { return .conditionNotMet }
        guard let location = AdventureCatalog.location(id: id) else { return .unknownItem }
        guard location.requirementMet(by: state) else { return .requirementNotMet }
        guard state.stats.energy >= location.costEnergy else { return .insufficientEnergy }
        let maxCount = maxAdventureCount(state, id: id)
        guard count >= 1, count <= maxCount else { return .invalidCount }
        state.activity = .adventuring
        state.activityID = id
        state.activityEndAt = now.addingTimeInterval(location.duration)
        state.activityTotalCount = count
        state.activityRemainingCount = count - 1
        return nil
    }

    static func maxAdventureCount(_ state: GameState, id: String) -> Int {
        guard canStartAdventure(state, id: id),
              let location = AdventureCatalog.location(id: id) else { return 0 }
        return maxBatchCount(
            stats: state.stats,
            homeLevel: state.homeLevel,
            costEnergy: location.costEnergy,
            costSatiety: location.costSatiety,
            costCleanliness: location.costCleanliness,
            costMood: location.costMood
        ) { stats in
            stats.health > sickThreshold
                && location.requirementMet(by: state)
                && stats.energy >= location.costEnergy
        }
    }

    // MARK: 剩余次数取消

    static func canCancelRemainingActivity(_ state: GameState) -> Bool {
        state.activity.isOccupied && state.activityRemainingCount > 0
    }

    static func cancelRemainingActivity(
        _ state: inout GameState,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        guard canCancelRemainingActivity(state) else { return .nothingToCancel }
        let cancelled = state.activityRemainingCount
        state.activityTotalCount = max(1, state.activityTotalCount - cancelled)
        state.activityRemainingCount = 0
        let title = activeActivityTitle(state) ?? state.activityID ?? ""
        log?.record(.activityRemainingCancelled(title: title, remaining: cancelled))
        return nil
    }

    private static func activeActivityTitle(_ state: GameState) -> String? {
        guard let id = state.activityID else { return nil }
        switch state.activity {
        case .working:
            return JobCatalog.job(id: id)?.name
        case .studying:
            return CourseCatalog.course(id: id)?.name
        case .adventuring:
            return AdventureCatalog.location(id: id)?.name
        case .idle, .sleeping:
            return nil
        }
    }

    // MARK: 联赛

    static func canChallengeLeague(_ state: GameState, event: LeagueEvent) -> Bool {
        guard state.activity == .idle, !isSick(state) else { return false }
        guard let tier = LeagueCatalog.nextTier(for: event, medals: state.codex.medals) else { return false }
        return event.attribute.value(in: state.attributes) >= tier.threshold
    }

    static func challengeLeague(
        _ state: inout GameState,
        event: LeagueEvent,
        at now: Date,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        guard state.activity == .idle else { return .notIdle }
        guard !isSick(state) else { return .conditionNotMet }
        guard let tier = LeagueCatalog.nextTier(for: event, medals: state.codex.medals) else {
            return .conditionNotMet
        }
        guard event.attribute.value(in: state.attributes) >= tier.threshold else { return .requirementNotMet }
        state.codex.medals.append(LeagueCatalog.medalID(event: event, tier: tier))
        state.currency += tier.rewardShells
        state.growthXp += tier.rewardGrowth
        recordMemoir(&state, id: "league_\(event.rawValue)_\(tier.rawValue)", at: now)
        evaluateProgress(&state, at: now, calendar: calendar, log: log)
        return nil
    }
}

// MARK: - 家园 / 日常任务 / 称号

nonisolated extension GameRules {
    static func canUpgradeHome(_ state: GameState) -> Bool {
        guard let next = HomeCatalog.next(after: state.homeLevel) else { return false }
        return state.currency >= next.upgradeCost
    }

    static func upgradeHome(
        _ state: inout GameState,
        at now: Date,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        guard let next = HomeCatalog.next(after: state.homeLevel) else { return .maxLevel }
        guard state.currency >= next.upgradeCost else { return .insufficientShells }
        state.currency -= next.upgradeCost
        state.homeLevel = next.level
        recordMemoir(&state, id: "home_lv\(next.level)", at: now)
        evaluateProgress(&state, at: now, calendar: calendar, log: log)
        return nil
    }

    static func canClaimDailyTask(_ state: GameState, id: String) -> Bool {
        guard let task = TaskCatalog.dailyTask(id: id) else { return false }
        let progress = state.daily.taskProgress[id] ?? 0
        return progress >= task.target && !state.daily.taskClaimed.contains(id)
    }

    static func hasClaimableDailyTask(_ state: GameState) -> Bool {
        TaskCatalog.dailyTasks.contains { canClaimDailyTask(state, id: $0.id) }
    }

    static func claimDailyTask(
        _ state: inout GameState,
        id: String,
        at now: Date,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        refreshDailyIfNeeded(&state, at: now, calendar: calendar)
        guard let task = TaskCatalog.dailyTask(id: id) else { return .unknownItem }
        guard !state.daily.taskClaimed.contains(id) else { return .alreadyClaimed }
        guard (state.daily.taskProgress[id] ?? 0) >= task.target else { return .taskNotComplete }
        state.daily.taskClaimed.append(id)
        state.currency += task.rewardShells
        state.growthXp += task.rewardGrowth
        // .dailyTaskClaimed 事件由 recordProgressEvents 对比前后状态生成
        evaluateProgress(&state, at: now, calendar: calendar, log: log)
        return nil
    }

    static func equipTitle(_ state: inout GameState, id: String?) -> GameRuleError? {
        guard let id else {
            state.equippedTitle = nil
            return nil
        }
        guard state.unlockedTitles.contains(id) else { return .titleLocked }
        state.equippedTitle = id
        return nil
    }
}
