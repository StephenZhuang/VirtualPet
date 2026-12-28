import Foundation

nonisolated struct SouvenirDefinition: Identifiable, Equatable {
    let id: String
    let name: String
    let symbolName: String
    let sourceLocationID: String
}

nonisolated struct AdventureLocation: Identifiable, Equatable {
    let id: String
    let name: String
    let symbolName: String
    let duration: TimeInterval
    let requiredStage: GrowthStage
    let requiredEducation: EducationLevel
    let requiredIntelligence: Int
    let requiredPhysique: Int
    let requiredCharm: Int
    let costEnergy: Double
    let costSatiety: Double
    let costCleanliness: Double
    let costMood: Double
    let shellRange: ClosedRange<Int>
    let dropIDs: [String]
    let dropInterval: Int
    let rewardGrowth: Int

    func requirementMet(by state: GameState) -> Bool {
        state.stage >= requiredStage
            && state.education >= requiredEducation
            && state.attributes.intelligence >= requiredIntelligence
            && state.attributes.physique >= requiredPhysique
            && state.attributes.charm >= requiredCharm
    }

    var requirementText: String {
        var parts: [String] = []
        if requiredStage > .baby { parts.append("阶段 ≥ \(requiredStage.displayName)") }
        if requiredEducation > .none { parts.append("学历 \(requiredEducation.displayName)") }
        if requiredIntelligence > 0 { parts.append("智力 ≥ \(requiredIntelligence)") }
        if requiredPhysique > 0 { parts.append("体魄 ≥ \(requiredPhysique)") }
        if requiredCharm > 0 { parts.append("魅力 ≥ \(requiredCharm)") }
        return parts.isEmpty ? "无门槛" : parts.joined(separator: "、")
    }

    var durationText: String { CatalogFormat.duration(duration) }

    var costText: String {
        var parts: [String] = []
        if costEnergy > 0 { parts.append("精力 \(Int(costEnergy))") }
        if costSatiety > 0 { parts.append("饱食 \(Int(costSatiety))") }
        if costCleanliness > 0 { parts.append("清洁 \(Int(costCleanliness))") }
        if costMood > 0 { parts.append("心情 \(Int(costMood))") }
        return parts.joined(separator: "、")
    }

    var rewardText: String { "贝壳 \(shellRange.lowerBound)–\(shellRange.upperBound)、成长值 \(rewardGrowth)" }

    var dropNames: [String] {
        dropIDs.map { id in
            ItemCatalog.consumable(id: id)?.name ?? AdventureCatalog.souvenir(id: id)?.name ?? id
        }
    }
}

nonisolated enum AdventureCatalog {
    static let souvenirs: [SouvenirDefinition] = [
        .init(id: "coral_fragment", name: "珊瑚碎片", symbolName: "crown.fill", sourceLocationID: "coral_reef"),
        .init(id: "firefly_specimen", name: "萤火虫标本", symbolName: "light.max", sourceLocationID: "mangrove_hike"),
        .init(id: "pearl", name: "珍珠", symbolName: "circle.circle.fill", sourceLocationID: "deep_sea_treasure"),
        .init(id: "deep_sea_shell", name: "深海贝壳", symbolName: "fossil.shell.fill", sourceLocationID: "deep_sea_treasure")
    ]

    static let locations: [AdventureLocation] = [
        .init(
            id: "shoal_walk", name: "浅滩漫步", symbolName: "water.waves",
            duration: 1800, requiredStage: .baby, requiredEducation: .none,
            requiredIntelligence: 0, requiredPhysique: 0, requiredCharm: 0,
            costEnergy: 10, costSatiety: 5, costCleanliness: 0, costMood: 0,
            shellRange: 8...15, dropIDs: ["seaweed_seed", "soap", "ball"], dropInterval: 2, rewardGrowth: 5
        ),
        .init(
            id: "coral_reef", name: "珊瑚礁探索", symbolName: "sparkles",
            duration: 1800, requiredStage: .juvenile, requiredEducation: .none,
            requiredIntelligence: 0, requiredPhysique: 0, requiredCharm: 0,
            costEnergy: 9, costSatiety: 4, costCleanliness: 3, costMood: 0,
            shellRange: 10...18, dropIDs: ["small_shrimp", "bubble_bath", "blocks", "coral_fragment"],
            dropInterval: 4, rewardGrowth: 5
        ),
        .init(
            id: "mangrove_hike", name: "红树林远足", symbolName: "tree.fill",
            duration: 1800, requiredStage: .baby, requiredEducation: .primary,
            requiredIntelligence: 0, requiredPhysique: 8, requiredCharm: 0,
            costEnergy: 8, costSatiety: 4, costCleanliness: 3, costMood: 2,
            shellRange: 13...23, dropIDs: ["fruit_platter", "spa_package", "frisbee", "firefly_specimen"],
            dropInterval: 6, rewardGrowth: 6
        ),
        .init(
            id: "deep_sea_treasure", name: "深海寻宝", symbolName: "diamond.fill",
            duration: 1800, requiredStage: .baby, requiredEducation: .middle,
            requiredIntelligence: 20, requiredPhysique: 0, requiredCharm: 0,
            costEnergy: 9, costSatiety: 4, costCleanliness: 3, costMood: 2,
            shellRange: 25...38, dropIDs: ["seafood_feast", "cold_medicine", "rc_sailboat", "pearl", "deep_sea_shell"],
            dropInterval: 8, rewardGrowth: 6
        )
    ]

    static func location(id: String) -> AdventureLocation? {
        locations.first { $0.id == id }
    }

    static func souvenir(id: String) -> SouvenirDefinition? {
        souvenirs.first { $0.id == id }
    }

    static func isSouvenir(_ id: String) -> Bool {
        souvenirs.contains { $0.id == id }
    }
}
