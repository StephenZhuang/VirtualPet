import Foundation

nonisolated enum ActivityState: String, Codable, Equatable {
    case idle, sleeping, working, studying, adventuring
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
    var currency: Int
    var inventory: [String: Int]
    var ownedDecorations: [String]
    var growthXp: Int

    enum CodingKeys: String, CodingKey {
        case schemaVersion, createdAt, lastUpdatedAt, petName, stats
        case activity, activityID, activityEndAt, currency, inventory
        case ownedDecorations, growthXp
    }

    init(createdAt: Date, petName: String) {
        self.schemaVersion = 1
        self.createdAt = createdAt
        self.lastUpdatedAt = createdAt
        self.petName = petName
        self.stats = PetStats()
        self.activity = .idle
        self.activityID = nil
        self.activityEndAt = nil
        self.currency = 100
        self.inventory = [:]
        self.ownedDecorations = []
        self.growthXp = 0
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
        currency = max(0, try container.decodeIfPresent(Int.self, forKey: .currency) ?? 100)
        let rawInventory = try container.decodeIfPresent([String: Int].self, forKey: .inventory) ?? [:]
        inventory = rawInventory.filter { $0.value > 0 }
        ownedDecorations = try container.decodeIfPresent([String].self, forKey: .ownedDecorations) ?? []
        growthXp = max(0, try container.decodeIfPresent(Int.self, forKey: .growthXp) ?? 0)
    }
}
