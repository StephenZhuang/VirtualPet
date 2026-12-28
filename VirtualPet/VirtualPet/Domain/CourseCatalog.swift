import Foundation

nonisolated enum CourseCategory: String, Equatable {
    case basic, advanced

    var displayName: String {
        self == .basic ? "基础课程" : "进修课程"
    }
}

nonisolated struct CourseDefinition: Identifiable, Equatable {
    let id: String
    let name: String
    let category: CourseCategory
    let requiredEducation: EducationLevel
    let requiredIntelligence: Int
    let requiredPhysique: Int
    let requiredCharm: Int
    let duration: TimeInterval
    let lessonCount: Int
    let tuition: Int
    let repeatable: Bool
    let educationAward: EducationLevel?
    let intelligenceGain: Int
    let physiqueGain: Int
    let charmGain: Int
    let growth: Int
    let symbolName: String

    /// 可重复课程对应的封顶属性（不可重复课程为 nil）
    var capAttribute: AttributeKind? {
        guard repeatable else { return nil }
        if intelligenceGain > 0 { return .intelligence }
        if physiqueGain > 0 { return .physique }
        if charmGain > 0 { return .charm }
        return nil
    }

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

    var rewardText: String {
        var parts: [String] = []
        if let educationAward { parts.append("学历 → \(educationAward.displayName)") }
        if intelligenceGain > 0 { parts.append("智力 +\(intelligenceGain)") }
        if physiqueGain > 0 { parts.append("体魄 +\(physiqueGain)") }
        if charmGain > 0 { parts.append("魅力 +\(charmGain)") }
        if lessonCount > 1 {
            guard !parts.isEmpty else { return "每节成长值 \(growth)（共 \(lessonCount) 节）" }
            return "每节成长值 \(growth)（共 \(lessonCount) 节）、结业：\(parts.joined(separator: "、"))"
        }
        parts.append("成长值 \(growth)")
        return parts.joined(separator: "、")
    }
}

nonisolated enum CourseCatalog {
    static let courses: [CourseDefinition] = [
        .init(
            id: "primary_school", name: "小学课程", category: .basic,
            requiredEducation: .none, requiredIntelligence: 0, requiredPhysique: 0, requiredCharm: 0,
            duration: 1800, lessonCount: 1, tuition: 100, repeatable: false, educationAward: .primary,
            intelligenceGain: 8, physiqueGain: 0, charmGain: 0, growth: 10, symbolName: "book.fill"
        ),
        .init(
            id: "middle_school", name: "中学课程", category: .basic,
            requiredEducation: .primary, requiredIntelligence: 16, requiredPhysique: 0, requiredCharm: 0,
            duration: 1800, lessonCount: 2, tuition: 280, repeatable: false, educationAward: .middle,
            intelligenceGain: 12, physiqueGain: 0, charmGain: 0, growth: 10, symbolName: "backpack.fill"
        ),
        .init(
            id: "university", name: "大学课程", category: .basic,
            requiredEducation: .middle, requiredIntelligence: 32, requiredPhysique: 12, requiredCharm: 12,
            duration: 1800, lessonCount: 4, tuition: 1200, repeatable: false, educationAward: .university,
            intelligenceGain: 16, physiqueGain: 0, charmGain: 5, growth: 10, symbolName: "building.columns.fill"
        ),
        .init(
            id: "reading", name: "阅读课", category: .basic,
            requiredEducation: .none, requiredIntelligence: 0, requiredPhysique: 0, requiredCharm: 0,
            duration: 1800, lessonCount: 1, tuition: 20, repeatable: true, educationAward: nil,
            intelligenceGain: 4, physiqueGain: 0, charmGain: 0, growth: 5, symbolName: "text.book.closed.fill"
        ),
        .init(
            id: "swimming", name: "游泳课", category: .basic,
            requiredEducation: .none, requiredIntelligence: 0, requiredPhysique: 0, requiredCharm: 0,
            duration: 1800, lessonCount: 1, tuition: 20, repeatable: true, educationAward: nil,
            intelligenceGain: 0, physiqueGain: 4, charmGain: 0, growth: 5, symbolName: "figure.pool.swim"
        ),
        .init(
            id: "music", name: "音乐课", category: .basic,
            requiredEducation: .none, requiredIntelligence: 0, requiredPhysique: 0, requiredCharm: 0,
            duration: 1800, lessonCount: 1, tuition: 25, repeatable: true, educationAward: nil,
            intelligenceGain: 0, physiqueGain: 0, charmGain: 4, growth: 5, symbolName: "music.note"
        ),
        .init(
            id: "marine_studies", name: "海洋学进修", category: .advanced,
            requiredEducation: .university, requiredIntelligence: 56, requiredPhysique: 0, requiredCharm: 0,
            duration: 1800, lessonCount: 4, tuition: 2400, repeatable: false, educationAward: .graduate,
            intelligenceGain: 20, physiqueGain: 0, charmGain: 0, growth: 20, symbolName: "fish.fill"
        ),
        .init(
            id: "art_cultivation", name: "艺术修养进修", category: .advanced,
            requiredEducation: .university, requiredIntelligence: 0, requiredPhysique: 0, requiredCharm: 20,
            duration: 1800, lessonCount: 4, tuition: 800, repeatable: false, educationAward: nil,
            intelligenceGain: 0, physiqueGain: 0, charmGain: 20, growth: 20, symbolName: "paintpalette.fill"
        ),
        .init(
            id: "sports_science", name: "运动科学进修", category: .advanced,
            requiredEducation: .university, requiredIntelligence: 0, requiredPhysique: 20, requiredCharm: 0,
            duration: 1800, lessonCount: 4, tuition: 800, repeatable: false, educationAward: nil,
            intelligenceGain: 0, physiqueGain: 20, charmGain: 0, growth: 20, symbolName: "dumbbell.fill"
        )
    ]

    static let basicCourses: [CourseDefinition] = courses.filter { $0.category == .basic }
    static let advancedCourses: [CourseDefinition] = courses.filter { $0.category == .advanced }

    static func course(id: String) -> CourseDefinition? {
        courses.first { $0.id == id }
    }
}
