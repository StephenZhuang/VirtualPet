import Foundation

nonisolated struct QueueProjection {
    var state: GameState
    var time: Date
    var blocked: Bool
}

nonisolated enum ReservationBlockReason: Equatable {
    case queueFull
    case queueBlocked
    case notBusy
    case sick
    case requirementNotMet
    case insufficientEnergy
    case insufficientShells
    case alreadyCompleted
    case attributeMaxed
    case alreadyStudiedToday
    case invalidCount
    case unknownItem

    var title: String {
        switch self {
        case .queueFull: return "预约已满"
        case .queueBlocked: return "预约受阻"
        case .notBusy: return "忙碌中"
        case .sick: return "生病中"
        case .requirementNotMet: return "未达门槛"
        case .insufficientEnergy: return "精力不足"
        case .insufficientShells: return "贝壳不足"
        case .alreadyCompleted: return "已完成"
        case .attributeMaxed: return "已满级"
        case .alreadyStudiedToday: return "今日已上"
        case .invalidCount: return "次数不足"
        case .unknownItem: return "活动不存在"
        }
    }
}

nonisolated struct ReservationStatus: Equatable {
    var maxCount: Int
    var blockReason: ReservationBlockReason?
}

nonisolated extension GameRules {
    static let maxQueueSize = 3
    private static let projectionIterationLimit = 200

    static func activityTitle(kind: ActivityState, id: String) -> String {
        switch kind {
        case .working:
            return JobCatalog.job(id: id)?.name ?? id
        case .studying:
            return CourseCatalog.course(id: id)?.name ?? id
        case .adventuring:
            return AdventureCatalog.location(id: id)?.name ?? id
        case .idle, .sleeping:
            return id
        }
    }

    // MARK: - 确定性投影

    static func projectQueue(
        _ state: GameState,
        at now: Date,
        calendar: Calendar = .current
    ) -> QueueProjection {
        var sim = state
        var time = now
        var blocked = false
        let log = GameEventLog()
        var iterations = 0
        while sim.activity.isOccupied && iterations < projectionIterationLimit {
            iterations += 1
            guard let endAt = sim.activityEndAt else {
                sim.activity = .idle
                sim.activityID = nil
                sim.activityEndAt = nil
                sim.activityTotalCount = 0
                sim.activityRemainingCount = 0
                sim.activityQueue = []
                blocked = true
                break
            }
            let eventCount = log.events.count
            let seconds = max(endAt.timeIntervalSince(time), 0.000001)
            advance(
                &sim, by: seconds, floor: 0, startingAt: time, calendar: calendar,
                random: MinimumRandomSource(), log: log
            )
            for event in log.events[eventCount...] {
                if case .activityQueueFailed = event { blocked = true }
            }
            time = max(time, endAt)
        }
        if sim.activity.isOccupied { blocked = true }
        return QueueProjection(state: sim, time: time, blocked: blocked)
    }

    // MARK: - 预约校验

    static func reservationStatus(
        kind: ActivityState,
        id: String,
        state: GameState,
        at now: Date,
        calendar: Calendar = .current
    ) -> ReservationStatus {
        guard state.activity.isOccupied else {
            return ReservationStatus(maxCount: 0, blockReason: .notBusy)
        }
        guard state.activityQueue.count < maxQueueSize else {
            return ReservationStatus(maxCount: 0, blockReason: .queueFull)
        }
        let projection = projectQueue(state, at: now, calendar: calendar)
        guard !projection.blocked else {
            return ReservationStatus(maxCount: 0, blockReason: .queueBlocked)
        }
        guard candidateExists(kind: kind, id: id) else {
            return ReservationStatus(maxCount: 0, blockReason: .unknownItem)
        }
        if let error = validateCandidate(
            kind: kind, id: id, in: projection.state, at: projection.time, calendar: calendar
        ) {
            return ReservationStatus(maxCount: 0, blockReason: blockReason(for: error))
        }
        let maxCount = maxCandidateCount(
            kind: kind, id: id, in: projection.state, at: projection.time, calendar: calendar
        )
        return ReservationStatus(maxCount: maxCount, blockReason: nil)
    }

    static func reservationFailureReason(for error: GameRuleError) -> String {
        switch error {
        case .conditionNotMet: return "生病中"
        case .requirementNotMet: return "未达门槛"
        case .insufficientEnergy: return "精力不足"
        case .insufficientShells: return "贝壳不足"
        case .alreadyCompleted: return "已完成"
        case .attributeMaxed: return "已满级"
        case .alreadyStudiedToday: return "今日已上"
        case .invalidCount: return "次数不足"
        case .unknownItem, .reservationNotFound: return "活动不存在"
        case .queueFull: return "预约已满"
        case .queueBlocked: return "预约受阻"
        case .notBusy: return "忙碌中"
        default: return "条件不满足"
        }
    }

    // MARK: - 预约入队与取消

    static func reserveActivity(
        _ state: inout GameState,
        kind: ActivityState,
        id: String,
        at now: Date,
        count: Int = 1,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        guard state.activity.isOccupied else { return .notBusy }
        guard state.activityQueue.count < maxQueueSize else { return .queueFull }
        let projection = projectQueue(state, at: now, calendar: calendar)
        guard !projection.blocked else { return .queueBlocked }
        guard candidateExists(kind: kind, id: id) else { return .unknownItem }
        if let error = validateCandidate(
            kind: kind, id: id, in: projection.state, at: projection.time, calendar: calendar
        ) {
            return error
        }
        let maxCount = maxCandidateCount(
            kind: kind, id: id, in: projection.state, at: projection.time, calendar: calendar
        )
        guard count >= 1, count <= maxCount else { return .invalidCount }
        state.activityQueue.append(QueuedActivity(kind: kind, id: id, count: count))
        log?.record(.activityReserved(title: activityTitle(kind: kind, id: id), count: count))
        return nil
    }

    static func cancelReservation(
        _ state: inout GameState,
        at index: Int,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        guard state.activity.isOccupied else { return .notBusy }
        guard state.activityQueue.indices.contains(index) else { return .reservationNotFound }
        let removed = state.activityQueue.remove(at: index)
        log?.record(
            .activityReservationCancelled(title: activityTitle(kind: removed.kind, id: removed.id))
        )
        return nil
    }

    // MARK: - 自动开始

    static func startNextQueuedActivity(
        _ state: inout GameState,
        at now: Date,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) {
        guard state.activity == .idle, !state.activityQueue.isEmpty else { return }
        let head = state.activityQueue.removeFirst()
        let error: GameRuleError?
        switch head.kind {
        case .working:
            error = startJob(&state, id: head.id, at: now, count: head.count, calendar: calendar, log: log)
        case .studying:
            error = startCourse(&state, id: head.id, at: now, count: head.count, calendar: calendar, log: log)
        case .adventuring:
            error = startAdventure(&state, id: head.id, at: now, count: head.count, calendar: calendar, log: log)
        case .idle, .sleeping:
            error = .unknownItem
        }
        let title = activityTitle(kind: head.kind, id: head.id)
        if let error {
            state.activity = .idle
            state.activityID = nil
            state.activityEndAt = nil
            state.activityTotalCount = 0
            state.activityRemainingCount = 0
            state.activityQueue.removeAll()
            log?.record(.activityQueueFailed(title: title, reason: reservationFailureReason(for: error)))
        } else {
            log?.record(.activityQueueStarted(title: title))
        }
    }

    // MARK: - 候选活动辅助

    private static func candidateExists(kind: ActivityState, id: String) -> Bool {
        switch kind {
        case .working: return JobCatalog.job(id: id) != nil
        case .studying: return CourseCatalog.course(id: id) != nil
        case .adventuring: return AdventureCatalog.location(id: id) != nil
        case .idle, .sleeping: return false
        }
    }

    private static func validateCandidate(
        kind: ActivityState,
        id: String,
        in state: GameState,
        at time: Date,
        calendar: Calendar
    ) -> GameRuleError? {
        var check = state
        switch kind {
        case .working:
            return startJob(&check, id: id, at: time, count: 1, calendar: calendar)
        case .studying:
            return startCourse(&check, id: id, at: time, count: 1, calendar: calendar)
        case .adventuring:
            return startAdventure(&check, id: id, at: time, count: 1, calendar: calendar)
        case .idle, .sleeping:
            return .unknownItem
        }
    }

    private static func maxCandidateCount(
        kind: ActivityState,
        id: String,
        in state: GameState,
        at time: Date,
        calendar: Calendar
    ) -> Int {
        switch kind {
        case .working: return maxJobCount(state, id: id)
        case .studying: return maxCourseCount(state, id: id, at: time, calendar: calendar)
        case .adventuring: return maxAdventureCount(state, id: id)
        case .idle, .sleeping: return 0
        }
    }

    private static func blockReason(for error: GameRuleError) -> ReservationBlockReason? {
        switch error {
        case .conditionNotMet: return .sick
        case .requirementNotMet: return .requirementNotMet
        case .insufficientEnergy: return .insufficientEnergy
        case .insufficientShells: return .insufficientShells
        case .alreadyCompleted: return .alreadyCompleted
        case .attributeMaxed: return .attributeMaxed
        case .alreadyStudiedToday: return .alreadyStudiedToday
        case .invalidCount: return .invalidCount
        case .unknownItem: return .unknownItem
        case .notIdle: return .notBusy
        case .queueFull: return .queueFull
        case .queueBlocked: return .queueBlocked
        default: return nil
        }
    }
}
