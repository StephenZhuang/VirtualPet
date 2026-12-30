import Foundation

nonisolated enum ActivityState: String, Codable, Equatable {
    case idle, sleeping, working, studying, adventuring

    /// 是否处于打工 / 学习 / 冒险等占用型活动
    var isOccupied: Bool {
        self == .working || self == .studying || self == .adventuring
    }
}

nonisolated struct QueuedActivity: Codable, Equatable {
    var kind: ActivityState
    var id: String
    var count: Int

    enum CodingKeys: String, CodingKey {
        case kind, id, count
    }

    init(kind: ActivityState, id: String, count: Int) {
        self.kind = kind
        self.id = id
        self.count = count
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rawKind = try container.decodeIfPresent(String.self, forKey: .kind) ?? ""
        kind = ActivityState(rawValue: rawKind) ?? .idle
        id = try container.decodeIfPresent(String.self, forKey: .id) ?? ""
        count = max(1, try container.decodeIfPresent(Int.self, forKey: .count) ?? 1)
    }

    var isValid: Bool {
        switch kind {
        case .working:
            return JobCatalog.job(id: id) != nil
        case .studying:
            return CourseCatalog.course(id: id) != nil
        case .adventuring:
            return AdventureCatalog.location(id: id) != nil
        case .idle, .sleeping:
            return false
        }
    }
}

nonisolated struct PetStats: Codable, Equatable {
    var satiety: Double
    var cleanliness: Double
    var mood: Double
    var energy: Double
    var health: Double

    init(
        satiety: Double = 80,
        cleanliness: Double = 80,
        mood: Double = 80,
        energy: Double = 80,
        health: Double = 100
    ) {
        self.satiety = satiety
        self.cleanliness = cleanliness
        self.mood = mood
        self.energy = energy
        self.health = health
    }

    enum CodingKeys: String, CodingKey {
        case satiety, cleanliness, mood, energy, health
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        satiety = min(100, max(0, try container.decodeIfPresent(Double.self, forKey: .satiety) ?? 80))
        cleanliness = min(100, max(0, try container.decodeIfPresent(Double.self, forKey: .cleanliness) ?? 80))
        mood = min(100, max(0, try container.decodeIfPresent(Double.self, forKey: .mood) ?? 80))
        energy = min(100, max(0, try container.decodeIfPresent(Double.self, forKey: .energy) ?? 80))
        health = min(100, max(0, try container.decodeIfPresent(Double.self, forKey: .health) ?? 100))
    }
}

nonisolated struct GameState: Codable, Equatable {
    var schemaVersion: Int
    var createdAt: Date
    var lastUpdatedAt: Date
    var petName: String
    var stats: PetStats
    var activity: ActivityState
    var activityID: String?
    var activityEndAt: Date?
    var activityTotalCount: Int
    var activityRemainingCount: Int
    var activityQueue: [QueuedActivity]
    var currency: Int
    var inventory: [String: Int]
    var ownedDecorations: [String]
    var growthXp: Int
    var attributes: PetAttributes
    var education: EducationLevel
    var daily: DailyState
    var weekly: WeeklyState
    var onboarding: OnboardingState
    var sicknessAidUsed: Bool
    var achievements: [String]
    var counters: GameCounters
    var completedCourses: [String]
    var jobCounts: [String: Int]
    var courseLessonProgress: [String: Int]
    var adventureDropProgress: [String: Int]
    var generation: Int
    var lineage: [LineageRecord]
    var homeLevel: Int
    var codex: CodexState
    var unlockedTitles: [String]
    var equippedTitle: String?
    var memoir: [MemoirEntry]

    enum CodingKeys: String, CodingKey {
        case schemaVersion, createdAt, lastUpdatedAt, petName, stats
        case activity, activityID, activityEndAt, activityTotalCount, activityRemainingCount, activityQueue, currency, inventory
        case ownedDecorations, growthXp
        case attributes, education, daily, weekly, onboarding, sicknessAidUsed
        case achievements, counters, completedCourses, jobCounts
        case courseLessonProgress, adventureDropProgress
        case generation, lineage, homeLevel, codex
        case unlockedTitles, equippedTitle, memoir
    }

    init(createdAt: Date, petName: String, calendar: Calendar = .current) {
        self.schemaVersion = 1
        self.createdAt = createdAt
        self.lastUpdatedAt = createdAt
        self.petName = petName
        self.stats = PetStats()
        self.activity = .idle
        self.activityID = nil
        self.activityEndAt = nil
        self.activityTotalCount = 0
        self.activityRemainingCount = 0
        self.activityQueue = []
        self.currency = 100
        self.inventory = [:]
        self.ownedDecorations = []
        self.growthXp = 0
        self.attributes = PetAttributes()
        self.education = .none
        self.daily = DailyState(
            date: GameRules.dayKey(for: createdAt, calendar: calendar),
            commissionIDs: DailyCommissionCatalog.commissionIDs(for: createdAt, calendar: calendar)
        )
        self.weekly = WeeklyState(weekKey: GameRules.weekKey(for: createdAt, calendar: calendar))
        self.onboarding = OnboardingState()
        self.sicknessAidUsed = false
        self.achievements = []
        self.counters = GameCounters()
        self.completedCourses = []
        self.jobCounts = [:]
        self.courseLessonProgress = [:]
        self.adventureDropProgress = [:]
        self.generation = 1
        self.lineage = []
        self.homeLevel = 1
        self.codex = CodexState()
        self.unlockedTitles = []
        self.equippedTitle = nil
        self.memoir = []
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        let created = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        createdAt = created
        lastUpdatedAt = try container.decodeIfPresent(Date.self, forKey: .lastUpdatedAt) ?? created
        petName = try container.decodeIfPresent(String.self, forKey: .petName) ?? "小龟"
        stats = try container.decodeIfPresent(PetStats.self, forKey: .stats) ?? PetStats()
        activity = try container.decodeIfPresent(ActivityState.self, forKey: .activity) ?? .idle
        activityID = try container.decodeIfPresent(String.self, forKey: .activityID)
        activityEndAt = try container.decodeIfPresent(Date.self, forKey: .activityEndAt)
        let rawTotal = max(0, try container.decodeIfPresent(Int.self, forKey: .activityTotalCount) ?? 0)
        let rawRemaining = max(0, try container.decodeIfPresent(Int.self, forKey: .activityRemainingCount) ?? 0)
        if activity.isOccupied {
            let total = rawTotal == 0 ? 1 : rawTotal
            activityTotalCount = total
            activityRemainingCount = min(rawRemaining, max(0, total - 1))
            let rawQueue = try container.decodeIfPresent([QueuedActivity].self, forKey: .activityQueue) ?? []
            activityQueue = Array(rawQueue.filter(\.isValid).prefix(GameRules.maxQueueSize))
        } else {
            activityTotalCount = 0
            activityRemainingCount = 0
            activityQueue = []
        }
        currency = max(0, try container.decodeIfPresent(Int.self, forKey: .currency) ?? 100)
        let rawInventory = try container.decodeIfPresent([String: Int].self, forKey: .inventory) ?? [:]
        inventory = rawInventory.filter { $0.value > 0 }
        ownedDecorations = try container.decodeIfPresent([String].self, forKey: .ownedDecorations) ?? []
        growthXp = max(0, try container.decodeIfPresent(Int.self, forKey: .growthXp) ?? 0)
        attributes = try container.decodeIfPresent(PetAttributes.self, forKey: .attributes) ?? PetAttributes()
        education = try container.decodeIfPresent(EducationLevel.self, forKey: .education) ?? .none
        daily = try container.decodeIfPresent(DailyState.self, forKey: .daily) ?? DailyState()
        weekly = try container.decodeIfPresent(WeeklyState.self, forKey: .weekly) ?? WeeklyState()
        onboarding = try container.decodeIfPresent(OnboardingState.self, forKey: .onboarding) ?? OnboardingState()
        sicknessAidUsed = try container.decodeIfPresent(Bool.self, forKey: .sicknessAidUsed) ?? false
        achievements = try container.decodeIfPresent([String].self, forKey: .achievements) ?? []
        counters = try container.decodeIfPresent(GameCounters.self, forKey: .counters) ?? GameCounters()
        completedCourses = try container.decodeIfPresent([String].self, forKey: .completedCourses) ?? []
        let rawJobCounts = try container.decodeIfPresent([String: Int].self, forKey: .jobCounts) ?? [:]
        jobCounts = rawJobCounts.filter { $0.value > 0 }
        let rawLessonProgress = try container.decodeIfPresent([String: Int].self, forKey: .courseLessonProgress) ?? [:]
        courseLessonProgress = rawLessonProgress.filter { $0.value > 0 }
        let rawDropProgress = try container.decodeIfPresent([String: Int].self, forKey: .adventureDropProgress) ?? [:]
        adventureDropProgress = rawDropProgress.filter { $0.value > 0 }
        generation = max(1, try container.decodeIfPresent(Int.self, forKey: .generation) ?? 1)
        lineage = try container.decodeIfPresent([LineageRecord].self, forKey: .lineage) ?? []
        homeLevel = min(5, max(1, try container.decodeIfPresent(Int.self, forKey: .homeLevel) ?? 1))
        codex = try container.decodeIfPresent(CodexState.self, forKey: .codex) ?? CodexState()
        unlockedTitles = try container.decodeIfPresent([String].self, forKey: .unlockedTitles) ?? []
        equippedTitle = try container.decodeIfPresent(String.self, forKey: .equippedTitle)
        let rawMemoir = try container.decodeIfPresent([MemoirEntry].self, forKey: .memoir) ?? []
        memoir = rawMemoir.filter { !$0.id.isEmpty }
    }
}

nonisolated extension GameState {
    var stage: GrowthStage { GrowthStage.forXp(growthXp) }
    var level: Int { GameRules.level(forGrowthXp: growthXp) }
    var isSick: Bool { GameRules.isSick(self) }
    var home: HomeDefinition { HomeCatalog.home(level: homeLevel) }
    var isBusy: Bool { activity.isOccupied }
    /// 当前展示称谓：佩戴称号优先，未佩戴显示阶段称谓
    var displayTitle: String {
        if let equippedTitle, let title = TitleCatalog.title(id: equippedTitle) {
            return title.name
        }
        return stage.displayName
    }
}
