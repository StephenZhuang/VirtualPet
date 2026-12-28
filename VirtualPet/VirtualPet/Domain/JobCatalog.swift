import Foundation

nonisolated enum CatalogFormat {
    static func duration(_ seconds: TimeInterval) -> String {
        if seconds >= 3600 {
            let hours = seconds / 3600
            return hours == hours.rounded() ? "\(Int(hours)) 小时" : String(format: "%.1f 小时", hours)
        }
        return "\(Int(seconds / 60)) 分钟"
    }
}

nonisolated enum JobCategory: String, Equatable {
    case basic, specialty

    var displayName: String {
        self == .basic ? "基础岗位" : "专精岗位"
    }
}

nonisolated struct JobDefinition: Identifiable, Equatable {
    let id: String
    let name: String
    let category: JobCategory
    let requiredEducation: EducationLevel
    let requiredIntelligence: Int
    let requiredPhysique: Int
    let requiredCharm: Int
    let duration: TimeInterval
    let costEnergy: Double
    let costSatiety: Double
    let costCleanliness: Double
    let costMood: Double
    let rewardShells: Int
    let rewardGrowth: Int
    let symbolName: String

    var isSpecialty: Bool { category == .specialty }

    func requirementMet(by state: GameState) -> Bool {
        state.education >= requiredEducation
            && state.attributes.intelligence >= requiredIntelligence
            && state.attributes.physique >= requiredPhysique
            && state.attributes.charm >= requiredCharm
    }

    var requirementText: String {
        var parts: [String] = []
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

    var rewardText: String { "贝壳 \(rewardShells)、成长值 \(rewardGrowth)" }
}

nonisolated enum JobCatalog {
    static let jobs: [JobDefinition] = [
        .init(
            id: "flyer", name: "发传单", category: .basic,
            requiredEducation: .none, requiredIntelligence: 0, requiredPhysique: 0, requiredCharm: 0,
            duration: 1800, costEnergy: 25, costSatiety: 10, costCleanliness: 10, costMood: 0,
            rewardShells: 25, rewardGrowth: 8, symbolName: "doc.text.fill"
        ),
        .init(
            id: "waiter", name: "餐厅服务员", category: .basic,
            requiredEducation: .primary, requiredIntelligence: 0, requiredPhysique: 0, requiredCharm: 0,
            duration: 1800, costEnergy: 20, costSatiety: 10, costCleanliness: 8, costMood: 5,
            rewardShells: 35, rewardGrowth: 8, symbolName: "fork.knife"
        ),
        .init(
            id: "librarian", name: "图书管理员", category: .basic,
            requiredEducation: .primary, requiredIntelligence: 12, requiredPhysique: 0, requiredCharm: 0,
            duration: 1800, costEnergy: 15, costSatiety: 8, costCleanliness: 5, costMood: 0,
            rewardShells: 45, rewardGrowth: 9, symbolName: "books.vertical.fill"
        ),
        .init(
            id: "diving_guide", name: "潜水导游", category: .basic,
            requiredEducation: .middle, requiredIntelligence: 0, requiredPhysique: 8, requiredCharm: 0,
            duration: 1800, costEnergy: 15, costSatiety: 8, costCleanliness: 6, costMood: 4,
            rewardShells: 55, rewardGrowth: 8, symbolName: "figure.pool.swim"
        ),
        .init(
            id: "marine_researcher", name: "海洋研究员", category: .basic,
            requiredEducation: .university, requiredIntelligence: 0, requiredPhysique: 0, requiredCharm: 5,
            duration: 1800, costEnergy: 15, costSatiety: 6, costCleanliness: 4, costMood: 5,
            rewardShells: 90, rewardGrowth: 11, symbolName: "flask.fill"
        ),
        .init(
            id: "diving_coach", name: "潜水教练", category: .specialty,
            requiredEducation: .university, requiredIntelligence: 0, requiredPhysique: 40, requiredCharm: 0,
            duration: 1800, costEnergy: 12, costSatiety: 5, costCleanliness: 4, costMood: 0,
            rewardShells: 95, rewardGrowth: 12, symbolName: "figure.wave"
        ),
        .init(
            id: "aquarium_star", name: "海洋馆明星", category: .specialty,
            requiredEducation: .university, requiredIntelligence: 0, requiredPhysique: 0, requiredCharm: 40,
            duration: 1800, costEnergy: 12, costSatiety: 4, costCleanliness: 3, costMood: 3,
            rewardShells: 100, rewardGrowth: 12, symbolName: "star.circle.fill"
        ),
        .init(
            id: "deep_sea_captain", name: "深海考察队长", category: .specialty,
            requiredEducation: .graduate, requiredIntelligence: 84, requiredPhysique: 0, requiredCharm: 0,
            duration: 1800, costEnergy: 10, costSatiety: 4, costCleanliness: 3, costMood: 3,
            rewardShells: 125, rewardGrowth: 11, symbolName: "sailboat.fill"
        )
    ]

    static let basicJobs: [JobDefinition] = jobs.filter { $0.category == .basic }
    static let specialtyJobs: [JobDefinition] = jobs.filter { $0.category == .specialty }
    static let specialtyJobIDs: Set<String> = Set(specialtyJobs.map(\.id))

    static func job(id: String) -> JobDefinition? {
        jobs.first { $0.id == id }
    }
}
