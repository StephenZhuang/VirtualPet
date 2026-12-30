import Foundation

// MARK: - 派生、日常刷新与回忆录

nonisolated extension GameRules {
    static func isSick(_ state: GameState) -> Bool {
        state.stats.health <= sickThreshold
    }

    static func level(forGrowthXp xp: Int) -> Int {
        max(0, xp) / 100 + 1
    }

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", components.year ?? 0, components.month ?? 0, components.day ?? 0)
    }

    static func dayNumber(for date: Date, calendar: Calendar = .current) -> Int {
        let dayStart = calendar.startOfDay(for: date)
        let epoch = calendar.date(from: DateComponents(year: 1970, month: 1, day: 1))
            ?? Date(timeIntervalSince1970: 0)
        return calendar.dateComponents([.day], from: epoch, to: dayStart).day ?? 0
    }

    static func weekKey(for date: Date, calendar: Calendar = .current) -> String {
        let dayStart = calendar.startOfDay(for: date)
        let weekday = calendar.component(.weekday, from: dayStart)
        let daysSinceMonday = (weekday + 5) % 7
        let monday = calendar.date(byAdding: .day, value: -daysSinceMonday, to: dayStart) ?? dayStart
        return dayKey(for: monday, calendar: calendar)
    }

    static func refreshDailyIfNeeded(_ state: inout GameState, at date: Date, calendar: Calendar = .current) {
        let today = dayKey(for: date, calendar: calendar)
        if state.daily.date != today {
            state.daily = DailyState(
                date: today,
                commissionIDs: DailyCommissionCatalog.commissionIDs(for: date, calendar: calendar)
            )
        } else if !hasValidCommissionIDs(state.daily.commissionIDs) {
            // 旧档同日缺少委托字段或数据异常（为空 / 重复 / 未知 ID）：仅补齐当日委托，不动已有进度
            state.daily.commissionIDs = DailyCommissionCatalog.commissionIDs(for: date, calendar: calendar)
        }
    }

    private static func hasValidCommissionIDs(_ ids: [String]) -> Bool {
        guard !ids.isEmpty, Set(ids).count == ids.count else { return false }
        return ids.allSatisfy { DailyCommissionCatalog.commission(id: $0) != nil }
    }

    static func refreshWeeklyIfNeeded(_ state: inout GameState, at date: Date, calendar: Calendar = .current) {
        let week = weekKey(for: date, calendar: calendar)
        if state.weekly.weekKey != week {
            state.weekly = WeeklyState(weekKey: week)
        }
    }

    static func recordMemoir(_ state: inout GameState, id: String, at date: Date) {
        guard !state.memoir.contains(where: { $0.id == id }) else { return }
        state.memoir.append(MemoirEntry(id: id, date: date))
    }

    static func addCodexEntry(_ list: inout [String], id: String) {
        guard !list.contains(id) else { return }
        list.append(id)
    }

    static func incrementDailyProgress(
        _ state: inout GameState,
        taskID: String,
        by amount: Int,
        at now: Date,
        calendar: Calendar = .current
    ) {
        guard let task = TaskCatalog.dailyTask(id: taskID) else { return }
        refreshDailyIfNeeded(&state, at: now, calendar: calendar)
        let current = state.daily.taskProgress[taskID] ?? 0
        state.daily.taskProgress[taskID] = min(task.target, current + amount)
    }

    /// 新手链顺序推进：当前步骤恰为 expected 且条件满足时推进到 newStep 并发放贝壳奖励
    static func completeOnboardingStepIfNeeded(
        _ state: inout GameState,
        from expected: Int,
        condition: Bool,
        to newStep: Int
    ) {
        guard condition, state.onboarding.step == expected,
              let definition = TaskCatalog.onboardingStep(step: newStep) else { return }
        state.onboarding.step = newStep
        state.currency += definition.rewardShells
    }

    /// 按持久化历史事实补记新手链步骤 4–6：提前完成的后续步骤在到达时自动判定完成并逐级发放奖励
    static func backfillOnboardingIfNeeded(_ state: inout GameState) {
        while state.onboarding.step < TaskCatalog.onboardingStepCount {
            let next = state.onboarding.step + 1
            guard isOnboardingStepMetByHistory(step: next, state: state),
                  let definition = TaskCatalog.onboardingStep(step: next) else { return }
            state.onboarding.step = next
            state.currency += definition.rewardShells
        }
    }

    private static func isOnboardingStepMetByHistory(step: Int, state: GameState) -> Bool {
        switch step {
        case 4: return state.codex.jobs.contains("flyer")
        case 5: return state.completedCourses.contains("primary_school") || state.education >= .primary
        case 6: return state.codex.jobs.contains("waiter")
        default: return false
        }
    }

    /// 数值缩放（向下取整，容忍浮点误差）：用于星级 / 潮汐 / 学费 / 家园系数
    static func scaled(_ value: Int, by factor: Double) -> Int {
        Int((Double(value) * factor + 1e-9).rounded(.down))
    }
}

// MARK: - 成就 / 称号 / 图鉴判定

nonisolated extension GameRules {
    static func codexEntryIDs(for section: CodexSection) -> [String] {
        switch section {
        case .foods: return ItemCatalog.foods.map(\.id)
        case .jobs: return JobCatalog.jobs.map(\.id)
        case .adventure: return AdventureCatalog.locations.map(\.id) + AdventureCatalog.souvenirs.map(\.id)
        case .medals: return LeagueCatalog.allMedalIDs
        }
    }

    static func codexLitIDs(for section: CodexSection, state: GameState) -> [String] {
        switch section {
        case .foods: return state.codex.foods
        case .jobs: return state.codex.jobs
        case .adventure: return state.codex.locations + state.codex.souvenirs
        case .medals: return state.codex.medals
        }
    }

    static func isCodexComplete(_ section: CodexSection, state: GameState) -> Bool {
        let lit = Set(codexLitIDs(for: section, state: state))
        return codexEntryIDs(for: section).allSatisfy { lit.contains($0) }
    }

    static func codexProgress(_ section: CodexSection, state: GameState) -> (lit: Int, total: Int) {
        let entryIDs = codexEntryIDs(for: section)
        let lit = Set(codexLitIDs(for: section, state: state))
        return (entryIDs.filter { lit.contains($0) }.count, entryIDs.count)
    }

    static func isAchievementMet(_ id: String, state: GameState) -> Bool {
        switch id {
        case "first_meet": return state.onboarding.step >= TaskCatalog.onboardingStepCount
        case "adult_stage": return state.growthXp >= GrowthStage.adult.minXp
        case "elder_stage": return state.growthXp >= GrowthStage.elder.minXp
        case "spirit_turtle": return state.growthXp >= GrowthStage.spirit.minXp
        case "primary_grad": return state.education >= .primary
        case "middle_grad": return state.education >= .middle
        case "university_grad": return state.education >= .university
        case "graduate_grad": return state.education >= .graduate
        case "work_master": return state.counters.work >= 40
        case "specialty_debut": return state.codex.jobs.contains { JobCatalog.specialtyJobIDs.contains($0) }
        case "rich_500": return state.currency >= 500
        case "rich_3000": return state.currency >= 3000
        case "first_adventure": return state.counters.adventure >= 1
        case "deep_sea_explorer": return isCodexComplete(.adventure, state: state)
        case "first_medal": return !state.codex.medals.isEmpty
        case "all_diamond":
            return LeagueEvent.allCases.allSatisfy {
                state.codex.medals.contains(LeagueCatalog.medalID(event: $0, tier: .diamond))
            }
        case "housewarming": return state.homeLevel >= 2
        case "palace": return state.homeLevel >= 5
        case "generation_2": return state.generation >= 2
        case "generation_3": return state.generation >= 3
        default: return false
        }
    }

    static func shouldUnlockTitle(_ id: String, state: GameState) -> Bool {
        switch id {
        case "gourmet": return isCodexComplete(.foods, state: state)
        case "work_emperor": return isCodexComplete(.jobs, state: state)
        case "explorer": return isCodexComplete(.adventure, state: state)
        case "all_round_champion": return isCodexComplete(.medals, state: state)
        case "knowledge_king": return state.codex.medals.contains(LeagueCatalog.medalID(event: .intelligence, tier: .diamond))
        case "fitness_king": return state.codex.medals.contains(LeagueCatalog.medalID(event: .physique, tier: .diamond))
        case "talent_star": return state.codex.medals.contains(LeagueCatalog.medalID(event: .charm, tier: .diamond))
        case "path_of_learning": return state.achievements.contains("university_grad")
        case "coming_of_age": return state.achievements.contains("adult_stage")
        default: return false
        }
    }
}

// MARK: - 进度归一化（幂等）

nonisolated extension GameRules {
    /// 每次时间推进 / 动作 / 读档结算末尾调用：刷新日常、补记新手链、归一化求助标记、阶段与称号回忆录、成就、图鉴完成奖励、称号解锁
    static func evaluateProgress(
        _ state: inout GameState,
        at now: Date,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) {
        refreshDailyIfNeeded(&state, at: now, calendar: calendar)
        refreshWeeklyIfNeeded(&state, at: now, calendar: calendar)
        backfillOnboardingIfNeeded(&state)
        if state.stats.health > sickThreshold {
            state.sicknessAidUsed = false
        }
        if let equipped = state.equippedTitle, !state.unlockedTitles.contains(equipped) {
            state.equippedTitle = nil
        }
        for stage in GrowthStage.allCases where stage.minXp > 0 && state.growthXp >= stage.minXp {
            recordMemoir(&state, id: "stage_\(stage.rawValue)", at: now)
        }
        for achievement in AchievementCatalog.achievements
        where !state.achievements.contains(achievement.id) && isAchievementMet(achievement.id, state: state) {
            state.achievements.append(achievement.id)
        }
        for section in CodexSection.allCases
        where isCodexComplete(section, state: state) && !state.unlockedTitles.contains(section.titleID) {
            // 首次完成：发放贝壳奖励（称号在同函数内解锁并作为一次性标记）
            state.currency += section.rewardShells
        }
        for title in TitleCatalog.titles
        where !state.unlockedTitles.contains(title.id) && shouldUnlockTitle(title.id, state: state) {
            state.unlockedTitles.append(title.id)
            recordMemoir(&state, id: "title_\(title.id)", at: now)
        }
    }

    /// 对比前后状态生成提示事件（不修改状态）
    static func recordProgressEvents(before: GameState, after: GameState, at now: Date, log: GameEventLog?) {
        guard let log else { return }
        let beforeStage = GrowthStage.forXp(before.growthXp)
        let afterStage = GrowthStage.forXp(after.growthXp)
        if afterStage > beforeStage {
            log.record(.stageUp(afterStage))
        }
        let afterLevel = level(forGrowthXp: after.growthXp)
        if afterLevel > level(forGrowthXp: before.growthXp) {
            log.record(.levelUp(afterLevel))
        }
        for id in after.achievements where !before.achievements.contains(id) {
            log.record(.achievementUnlocked(id))
        }
        for section in CodexSection.allCases {
            let beforeSet = Set(codexLitIDs(for: section, state: before))
            for entryID in codexLitIDs(for: section, state: after) where !beforeSet.contains(entryID) {
                log.record(.codexEntryLit(section: section, entryID: entryID))
            }
        }
        let codexTitleIDs = Set(CodexSection.allCases.map(\.titleID))
        for section in CodexSection.allCases {
            if after.unlockedTitles.contains(section.titleID),
               !before.unlockedTitles.contains(section.titleID),
               isCodexComplete(section, state: after) {
                log.record(.codexCompleted(section, shells: section.rewardShells))
            }
        }
        for id in after.unlockedTitles where !before.unlockedTitles.contains(id) && !codexTitleIDs.contains(id) {
            log.record(.titleUnlocked(id))
        }
        for taskID in after.daily.taskClaimed where !before.daily.taskClaimed.contains(taskID) {
            log.record(.dailyTaskClaimed(taskID: taskID))
        }
        for jobID in after.jobCounts.keys.sorted() {
            let beforeStars = jobStars(count: before.jobCounts[jobID] ?? 0)
            let afterStars = jobStars(count: after.jobCounts[jobID] ?? 0)
            if afterStars > beforeStars {
                for star in (beforeStars + 1)...afterStars {
                    log.record(.jobStarUp(jobID: jobID, stars: star))
                }
            }
        }
        for commissionID in after.daily.commissionClaimed where !before.daily.commissionClaimed.contains(commissionID) {
            log.record(.commissionClaimed(commissionID: commissionID))
        }
        for goalID in after.weekly.claimed where !before.weekly.claimed.contains(goalID) {
            log.record(.weeklyGoalClaimed(goalID: goalID))
        }
        if after.onboarding.step > before.onboarding.step {
            for step in (before.onboarding.step + 1)...after.onboarding.step {
                let shells = TaskCatalog.onboardingStep(step: step)?.rewardShells ?? 0
                log.record(.onboardingStepCompleted(step: step, shells: shells))
            }
        }
        if after.homeLevel > before.homeLevel {
            log.record(.homeUpgraded(after.homeLevel))
        }
        for medal in after.codex.medals where !before.codex.medals.contains(medal) {
            if let parsed = LeagueCatalog.parseMedal(medal) {
                log.record(.leaguePromoted(event: parsed.event, tier: parsed.tier))
            }
        }
        if after.generation > before.generation {
            log.record(.generationBorn(after.generation))
        }
        let wasSick = isSick(before)
        let nowSick = isSick(after)
        if !wasSick && nowSick {
            log.record(.sickBegan)
        } else if wasSick && !nowSick {
            log.record(.cured)
        }
    }
}

// MARK: - 回忆录文案

nonisolated extension GameRules {
    static func memoirText(for id: String, state: GameState) -> String {
        if id.hasPrefix("stage_"), let stage = GrowthStage(rawValue: String(id.dropFirst("stage_".count))) {
            return "成长为\(stage.displayName)"
        }
        if id.hasPrefix("title_"), let title = TitleCatalog.title(id: String(id.dropFirst("title_".count))) {
            return "获得称号「\(title.name)」"
        }
        if id.hasPrefix("home_lv"), let level = Int(id.dropFirst("home_lv".count)) {
            return "家园升级为\(HomeCatalog.home(level: level).name)"
        }
        if id.hasPrefix("league_") {
            let rest = String(id.dropFirst("league_".count))
            if let parsed = LeagueCatalog.parseMedal(rest) {
                return "\(parsed.event.name)晋升\(parsed.tier.displayName)"
            }
        }
        if id.hasPrefix("gen_born_"), let generation = Int(id.dropFirst("gen_born_".count)) {
            let name = generation == state.generation
                ? state.petName
                : (state.lineage.first { $0.generation == generation }?.name ?? "")
            return "第 \(generation) 代诞生：\(name)"
        }
        if id.hasPrefix("course_"), let course = CourseCatalog.course(id: String(id.dropFirst("course_".count))) {
            if let award = course.educationAward {
                return "完成\(course.name)，获得\(award.displayName)学历"
            }
            return "完成\(course.name)"
        }
        switch id {
        case "first_feed": return "首次喂食"
        case "first_bath": return "首次洗澡"
        case "first_play": return "首次玩耍"
        case "first_sleep": return "首次睡觉"
        case "first_work": return "首次打工"
        case "first_adventure": return "首次冒险"
        default: return id
        }
    }

    static func memoirLine(for entry: MemoirEntry, state: GameState, calendar: Calendar = .current) -> String {
        let startDay = calendar.startOfDay(for: state.createdAt)
        let entryDay = calendar.startOfDay(for: entry.date)
        let diff = calendar.dateComponents([.day], from: startDay, to: entryDay).day ?? 0
        return "第 \(max(1, diff + 1)) 天：\(memoirText(for: entry.id, state: state))"
    }
}

// MARK: - 生蛋传承

nonisolated extension GameRules {
    /// 新一代取名：去首尾空白后非空，且不得与上一代同名；不合法返回 nil
    static func validateGenerationName(_ raw: String, previousName: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != previousName else { return nil }
        return trimmed
    }

    static func canBreed(_ state: GameState) -> Bool {
        state.activity == .idle && state.stage >= .adult && state.education >= .university
    }

    static func breedNextGeneration(
        _ state: inout GameState,
        name raw: String,
        at now: Date,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        guard canBreed(state) else { return .requirementNotMet }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return .invalidName }
        if trimmed == state.petName { return .nameDuplicate }
        guard let name = validateGenerationName(raw, previousName: state.petName) else { return .invalidName }

        let inherited = PetAttributes(
            intelligence: state.attributes.intelligence / 10,
            physique: state.attributes.physique / 10,
            charm: state.attributes.charm / 10
        )
        let previousStartedAt = state.lineage.last?.retiredAt ?? state.createdAt
        let record = LineageRecord(
            generation: state.generation,
            name: state.petName,
            startedAt: previousStartedAt,
            retiredAt: now,
            finalStage: state.stage,
            finalLevel: state.level
        )
        state.lineage.append(record)
        state.generation += 1
        state.petName = name
        state.stats = PetStats()
        state.attributes = inherited
        state.education = .none
        state.growthXp = 0
        state.activity = .idle
        state.activityID = nil
        state.activityEndAt = nil
        state.activityTotalCount = 0
        state.activityRemainingCount = 0
        state.activityQueue = []
        state.counters = GameCounters()
        state.completedCourses = []
        state.jobCounts = [:]
        state.courseLessonProgress = [:]
        state.adventureDropProgress = [:]
        state.sicknessAidUsed = false
        recordMemoir(&state, id: "gen_born_\(state.generation)", at: now)
        evaluateProgress(&state, at: now, calendar: calendar, log: log)
        return nil
    }
}
