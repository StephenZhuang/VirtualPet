import Foundation

nonisolated enum LeagueEvent: String, CaseIterable, Equatable, Identifiable {
    case intelligence, physique, charm

    var id: String { rawValue }

    var name: String {
        switch self {
        case .intelligence: return "知识竞赛"
        case .physique: return "体能大赛"
        case .charm: return "才艺大赛"
        }
    }

    var attribute: AttributeKind {
        switch self {
        case .intelligence: return .intelligence
        case .physique: return .physique
        case .charm: return .charm
        }
    }

    var diamondTitleID: String {
        switch self {
        case .intelligence: return "knowledge_king"
        case .physique: return "fitness_king"
        case .charm: return "talent_star"
        }
    }

    var symbolName: String {
        switch self {
        case .intelligence: return "brain.head.profile"
        case .physique: return "figure.run"
        case .charm: return "theatermasks.fill"
        }
    }
}

nonisolated enum LeagueTier: String, CaseIterable, Equatable, Comparable, Identifiable {
    case bronze, silver, gold, platinum, diamond

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .bronze: return "铜牌"
        case .silver: return "银牌"
        case .gold: return "金牌"
        case .platinum: return "铂金"
        case .diamond: return "钻石"
        }
    }

    var threshold: Int {
        switch self {
        case .bronze: return 12
        case .silver: return 28
        case .gold: return 48
        case .platinum: return 72
        case .diamond: return 96
        }
    }

    var rewardShells: Int {
        switch self {
        case .bronze: return 20
        case .silver: return 60
        case .gold: return 150
        case .platinum: return 400
        case .diamond: return 1000
        }
    }

    var rewardGrowth: Int {
        switch self {
        case .bronze: return 5
        case .silver: return 10
        case .gold: return 20
        case .platinum: return 40
        case .diamond: return 80
        }
    }

    private var order: Int {
        switch self {
        case .bronze: return 0
        case .silver: return 1
        case .gold: return 2
        case .platinum: return 3
        case .diamond: return 4
        }
    }

    static func < (lhs: LeagueTier, rhs: LeagueTier) -> Bool {
        lhs.order < rhs.order
    }
}

nonisolated enum LeagueCatalog {
    static func medalID(event: LeagueEvent, tier: LeagueTier) -> String {
        "\(event.rawValue)_\(tier.rawValue)"
    }

    static var allMedalIDs: [String] {
        LeagueEvent.allCases.flatMap { event in
            LeagueTier.allCases.map { medalID(event: event, tier: $0) }
        }
    }

    static let totalMedalCount = LeagueEvent.allCases.count * LeagueTier.allCases.count

    /// 下一待挑战段位（按顺序取尚未获得的最高顺序段位）；全部达成返回 nil
    static func nextTier(for event: LeagueEvent, medals: [String]) -> LeagueTier? {
        for tier in LeagueTier.allCases where !medals.contains(medalID(event: event, tier: tier)) {
            return tier
        }
        return nil
    }

    static func highestTier(for event: LeagueEvent, medals: [String]) -> LeagueTier? {
        LeagueTier.allCases.last { medals.contains(medalID(event: event, tier: $0)) }
    }

    static func parseMedal(_ medalID: String) -> (event: LeagueEvent, tier: LeagueTier)? {
        let parts = medalID.split(separator: "_")
        guard parts.count == 2,
              let event = LeagueEvent(rawValue: String(parts[0])),
              let tier = LeagueTier(rawValue: String(parts[1])) else { return nil }
        return (event, tier)
    }

    static func medalName(_ medalID: String) -> String {
        guard let (event, tier) = parseMedal(medalID) else { return medalID }
        return "\(event.name)\(tier.displayName)"
    }
}
