import Foundation

nonisolated enum AttributeKind: String, CaseIterable, Equatable {
    case intelligence, physique, charm

    var displayName: String {
        switch self {
        case .intelligence: return "智力"
        case .physique: return "体魄"
        case .charm: return "魅力"
        }
    }

    func value(in attributes: PetAttributes) -> Int {
        switch self {
        case .intelligence: return attributes.intelligence
        case .physique: return attributes.physique
        case .charm: return attributes.charm
        }
    }
}

nonisolated struct PetAttributes: Codable, Equatable {
    var intelligence: Int
    var physique: Int
    var charm: Int

    init(intelligence: Int = 0, physique: Int = 0, charm: Int = 0) {
        self.intelligence = intelligence
        self.physique = physique
        self.charm = charm
    }

    enum CodingKeys: String, CodingKey {
        case intelligence, physique, charm
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        intelligence = Self.clamped(try container.decodeIfPresent(Int.self, forKey: .intelligence) ?? 0)
        physique = Self.clamped(try container.decodeIfPresent(Int.self, forKey: .physique) ?? 0)
        charm = Self.clamped(try container.decodeIfPresent(Int.self, forKey: .charm) ?? 0)
    }

    private static func clamped(_ value: Int) -> Int {
        min(100, max(0, value))
    }
}

nonisolated enum EducationLevel: String, Codable, Equatable, Comparable, CaseIterable {
    case none, primary, middle, university, graduate

    var displayName: String {
        switch self {
        case .none: return "无"
        case .primary: return "小学"
        case .middle: return "中学"
        case .university: return "大学"
        case .graduate: return "研究生"
        }
    }

    var rank: Int {
        switch self {
        case .none: return 0
        case .primary: return 1
        case .middle: return 2
        case .university: return 3
        case .graduate: return 4
        }
    }

    static func < (lhs: EducationLevel, rhs: EducationLevel) -> Bool {
        lhs.rank < rhs.rank
    }
}

nonisolated struct DailyState: Codable, Equatable {
    var date: String
    var taskProgress: [String: Int]
    var taskClaimed: [String]
    var repeatableDone: [String]
    var commissionIDs: [String]
    var commissionProgress: [String: Int]
    var commissionClaimed: [String]

    init(
        date: String = "",
        taskProgress: [String: Int] = [:],
        taskClaimed: [String] = [],
        repeatableDone: [String] = [],
        commissionIDs: [String] = [],
        commissionProgress: [String: Int] = [:],
        commissionClaimed: [String] = []
    ) {
        self.date = date
        self.taskProgress = taskProgress
        self.taskClaimed = taskClaimed
        self.repeatableDone = repeatableDone
        self.commissionIDs = commissionIDs
        self.commissionProgress = commissionProgress
        self.commissionClaimed = commissionClaimed
    }

    enum CodingKeys: String, CodingKey {
        case date, taskProgress, taskClaimed, repeatableDone
        case commissionIDs, commissionProgress, commissionClaimed
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        date = try container.decodeIfPresent(String.self, forKey: .date) ?? ""
        let rawProgress = try container.decodeIfPresent([String: Int].self, forKey: .taskProgress) ?? [:]
        taskProgress = rawProgress.filter { $0.value > 0 }
        taskClaimed = try container.decodeIfPresent([String].self, forKey: .taskClaimed) ?? []
        repeatableDone = try container.decodeIfPresent([String].self, forKey: .repeatableDone) ?? []
        commissionIDs = try container.decodeIfPresent([String].self, forKey: .commissionIDs) ?? []
        let rawCommission = try container.decodeIfPresent([String: Int].self, forKey: .commissionProgress) ?? [:]
        commissionProgress = rawCommission.filter { $0.value > 0 }
        commissionClaimed = try container.decodeIfPresent([String].self, forKey: .commissionClaimed) ?? []
    }
}

nonisolated struct WeeklyState: Codable, Equatable {
    var weekKey: String
    var progress: [String: Int]
    var claimed: [String]

    init(weekKey: String = "", progress: [String: Int] = [:], claimed: [String] = []) {
        self.weekKey = weekKey
        self.progress = progress
        self.claimed = claimed
    }

    enum CodingKeys: String, CodingKey {
        case weekKey, progress, claimed
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        weekKey = try container.decodeIfPresent(String.self, forKey: .weekKey) ?? ""
        let rawProgress = try container.decodeIfPresent([String: Int].self, forKey: .progress) ?? [:]
        progress = rawProgress.filter { $0.value > 0 }
        claimed = try container.decodeIfPresent([String].self, forKey: .claimed) ?? []
    }
}

nonisolated struct OnboardingState: Codable, Equatable {
    var step: Int
    var boughtFood: Bool
    var boughtCleaner: Bool
    var boughtToy: Bool

    init(step: Int = 0, boughtFood: Bool = false, boughtCleaner: Bool = false, boughtToy: Bool = false) {
        self.step = step
        self.boughtFood = boughtFood
        self.boughtCleaner = boughtCleaner
        self.boughtToy = boughtToy
    }

    enum CodingKeys: String, CodingKey {
        case step, boughtFood, boughtCleaner, boughtToy
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        step = min(6, max(0, try container.decodeIfPresent(Int.self, forKey: .step) ?? 0))
        boughtFood = try container.decodeIfPresent(Bool.self, forKey: .boughtFood) ?? false
        boughtCleaner = try container.decodeIfPresent(Bool.self, forKey: .boughtCleaner) ?? false
        boughtToy = try container.decodeIfPresent(Bool.self, forKey: .boughtToy) ?? false
    }
}

nonisolated struct GameCounters: Codable, Equatable {
    var feed: Int
    var bath: Int
    var play: Int
    var sleep: Int
    var work: Int
    var study: Int
    var adventure: Int

    init(
        feed: Int = 0,
        bath: Int = 0,
        play: Int = 0,
        sleep: Int = 0,
        work: Int = 0,
        study: Int = 0,
        adventure: Int = 0
    ) {
        self.feed = feed
        self.bath = bath
        self.play = play
        self.sleep = sleep
        self.work = work
        self.study = study
        self.adventure = adventure
    }

    enum CodingKeys: String, CodingKey {
        case feed, bath, play, sleep, work, study, adventure
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        feed = max(0, try container.decodeIfPresent(Int.self, forKey: .feed) ?? 0)
        bath = max(0, try container.decodeIfPresent(Int.self, forKey: .bath) ?? 0)
        play = max(0, try container.decodeIfPresent(Int.self, forKey: .play) ?? 0)
        sleep = max(0, try container.decodeIfPresent(Int.self, forKey: .sleep) ?? 0)
        work = max(0, try container.decodeIfPresent(Int.self, forKey: .work) ?? 0)
        study = max(0, try container.decodeIfPresent(Int.self, forKey: .study) ?? 0)
        adventure = max(0, try container.decodeIfPresent(Int.self, forKey: .adventure) ?? 0)
    }
}

nonisolated enum GrowthStage: String, Codable, Equatable, Comparable, CaseIterable {
    case baby, juvenile, adult, elder, spirit

    var displayName: String {
        switch self {
        case .baby: return "幼龟"
        case .juvenile: return "少年龟"
        case .adult: return "成年龟"
        case .elder: return "长老龟"
        case .spirit: return "灵龟"
        }
    }

    var minXp: Int {
        switch self {
        case .baby: return 0
        case .juvenile: return 200
        case .adult: return 800
        case .elder: return 2000
        case .spirit: return 5000
        }
    }

    var scale: Double {
        switch self {
        case .baby: return 0.8
        case .juvenile: return 0.9
        case .adult, .elder, .spirit: return 1.0
        }
    }

    static func forXp(_ xp: Int) -> GrowthStage {
        switch xp {
        case ..<200: return .baby
        case ..<800: return .juvenile
        case ..<2000: return .adult
        case ..<5000: return .elder
        default: return .spirit
        }
    }

    static func < (lhs: GrowthStage, rhs: GrowthStage) -> Bool {
        lhs.minXp < rhs.minXp
    }
}

nonisolated struct CodexState: Codable, Equatable {
    var foods: [String]
    var jobs: [String]
    var locations: [String]
    var souvenirs: [String]
    var medals: [String]

    init(
        foods: [String] = [],
        jobs: [String] = [],
        locations: [String] = [],
        souvenirs: [String] = [],
        medals: [String] = []
    ) {
        self.foods = foods
        self.jobs = jobs
        self.locations = locations
        self.souvenirs = souvenirs
        self.medals = medals
    }

    enum CodingKeys: String, CodingKey {
        case foods, jobs, locations, souvenirs, medals
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        foods = try container.decodeIfPresent([String].self, forKey: .foods) ?? []
        jobs = try container.decodeIfPresent([String].self, forKey: .jobs) ?? []
        locations = try container.decodeIfPresent([String].self, forKey: .locations) ?? []
        souvenirs = try container.decodeIfPresent([String].self, forKey: .souvenirs) ?? []
        medals = try container.decodeIfPresent([String].self, forKey: .medals) ?? []
    }
}

nonisolated struct MemoirEntry: Codable, Equatable, Identifiable {
    let id: String
    let date: Date

    init(id: String, date: Date) {
        self.id = id
        self.date = date
    }

    enum CodingKeys: String, CodingKey {
        case id, date
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(String.self, forKey: .id) ?? ""
        date = try container.decodeIfPresent(Date.self, forKey: .date) ?? Date()
    }
}

nonisolated struct LineageRecord: Codable, Equatable {
    var generation: Int
    var name: String
    var startedAt: Date
    var retiredAt: Date
    var finalStage: GrowthStage
    var finalLevel: Int

    init(
        generation: Int,
        name: String,
        startedAt: Date,
        retiredAt: Date,
        finalStage: GrowthStage,
        finalLevel: Int
    ) {
        self.generation = generation
        self.name = name
        self.startedAt = startedAt
        self.retiredAt = retiredAt
        self.finalStage = finalStage
        self.finalLevel = finalLevel
    }

    enum CodingKeys: String, CodingKey {
        case generation, name, startedAt, retiredAt, finalStage, finalLevel
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        generation = max(1, try container.decodeIfPresent(Int.self, forKey: .generation) ?? 1)
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? "小龟"
        let fallback = Date()
        startedAt = try container.decodeIfPresent(Date.self, forKey: .startedAt) ?? fallback
        retiredAt = try container.decodeIfPresent(Date.self, forKey: .retiredAt) ?? fallback
        finalStage = try container.decodeIfPresent(GrowthStage.self, forKey: .finalStage) ?? .baby
        finalLevel = max(1, try container.decodeIfPresent(Int.self, forKey: .finalLevel) ?? 1)
    }
}
