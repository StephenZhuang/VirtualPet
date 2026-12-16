import Foundation

nonisolated struct ActiveOccupation: Equatable {
    let symbolName: String
    let title: String
    let endAt: Date
    let duration: TimeInterval
}

extension GameState {
    /// 当前进行中的占用型活动（打工 / 学习 / 冒险）展示信息
    nonisolated var activeOccupation: ActiveOccupation? {
        guard let endAt = activityEndAt, let id = activityID else { return nil }
        switch activity {
        case .working:
            guard let job = JobCatalog.job(id: id) else { return nil }
            return ActiveOccupation(symbolName: job.symbolName, title: job.name, endAt: endAt, duration: job.duration)
        case .studying:
            guard let course = CourseCatalog.course(id: id) else { return nil }
            return ActiveOccupation(
                symbolName: course.symbolName, title: course.name, endAt: endAt, duration: course.duration
            )
        case .adventuring:
            guard let location = AdventureCatalog.location(id: id) else { return nil }
            return ActiveOccupation(
                symbolName: location.symbolName, title: location.name, endAt: endAt, duration: location.duration
            )
        case .idle, .sleeping:
            return nil
        }
    }
}
