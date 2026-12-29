import Foundation

nonisolated struct ActiveOccupation: Equatable {
    let symbolName: String
    let title: String
    /// 专属循环动画主题（= 活动 id），对应 imageset 前缀 `turtle_<主题>_01..04`
    let animationTheme: String
    /// 活动地点场景 imageset 名（`scene_<地点>`）；素材缺失时由视图回退家园场景
    let sceneName: String?
    let endAt: Date
    let duration: TimeInterval
    let index: Int
    let totalCount: Int
    let remainingCount: Int
}

/// 活动主题（= 活动 id）→ 活动地点场景 imageset 名；21 个主题按地点归并共用 15 张场景
nonisolated enum ActivityStageScenes {
    static let sceneNameByTheme: [String: String] = [
        "flyer": "scene_street",
        "waiter": "scene_restaurant",
        "librarian": "scene_library",
        "diving_guide": "scene_coral_reef",
        "marine_researcher": "scene_lab",
        "diving_coach": "scene_pool",
        "aquarium_star": "scene_aquarium",
        "deep_sea_captain": "scene_ship",
        "primary_school": "scene_classroom",
        "middle_school": "scene_classroom",
        "university": "scene_classroom",
        "reading": "scene_library",
        "swimming": "scene_pool",
        "music": "scene_music_room",
        "marine_studies": "scene_lab",
        "art_cultivation": "scene_art_room",
        "sports_science": "scene_gym",
        "shoal_walk": "scene_shoal",
        "coral_reef": "scene_coral_reef",
        "mangrove_hike": "scene_mangrove",
        "deep_sea_treasure": "scene_deep_sea"
    ]

    static func sceneName(for theme: String) -> String? {
        sceneNameByTheme[theme]
    }
}

extension GameState {
    /// 当前进行中的占用型活动（打工 / 学习 / 冒险）展示信息
    nonisolated var activeOccupation: ActiveOccupation? {
        guard let endAt = activityEndAt, let id = activityID else { return nil }
        let total = max(1, activityTotalCount)
        let remaining = min(max(0, activityRemainingCount), max(0, total - 1))
        let index = total - remaining
        switch activity {
        case .working:
            guard let job = JobCatalog.job(id: id) else { return nil }
            return ActiveOccupation(
                symbolName: job.symbolName, title: job.name,
                animationTheme: job.id, sceneName: ActivityStageScenes.sceneName(for: job.id),
                endAt: endAt, duration: job.duration,
                index: index, totalCount: total, remainingCount: remaining
            )
        case .studying:
            guard let course = CourseCatalog.course(id: id) else { return nil }
            return ActiveOccupation(
                symbolName: course.symbolName, title: course.name,
                animationTheme: course.id, sceneName: ActivityStageScenes.sceneName(for: course.id),
                endAt: endAt, duration: course.duration,
                index: index, totalCount: total, remainingCount: remaining
            )
        case .adventuring:
            guard let location = AdventureCatalog.location(id: id) else { return nil }
            return ActiveOccupation(
                symbolName: location.symbolName, title: location.name,
                animationTheme: location.id, sceneName: ActivityStageScenes.sceneName(for: location.id),
                endAt: endAt, duration: location.duration,
                index: index, totalCount: total, remainingCount: remaining
            )
        case .idle, .sleeping:
            return nil
        }
    }
}
