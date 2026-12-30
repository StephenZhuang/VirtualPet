import Foundation
import Observation

struct GameToast: Identifiable, Equatable {
    let id: UUID
    let text: String

    init(id: UUID = UUID(), text: String) {
        self.id = id
        self.text = text
    }
}

@Observable
final class GameStore {
    private(set) var state: GameState?
    private(set) var isBlocked = false
    var notice: String?
    private(set) var toasts: [GameToast] = []
    @ObservationIgnored var onSound: ((SoundEffect) -> Void)?

    private let clock: GameClock
    private let repository: SaveRepository
    private let random: RandomSource
    private var isForeground = true
    private var hasReportedSaveFailure = false
    private var lastPersistAt: Date?
    private static let tickPersistInterval: TimeInterval = 10

    init(
        clock: GameClock = SystemClock(),
        repository: SaveRepository = JSONFileSaveRepository(),
        random: RandomSource = SystemRandomSource()
    ) {
        self.clock = clock
        self.repository = repository
        self.random = random
        loadInitial()
    }

    // MARK: - Availability

    var canGreet: Bool { state.map { GameRules.canGreet($0) } ?? false }
    var canFeed: Bool { state.map { GameRules.canFeed($0) } ?? false }
    var canBath: Bool { state.map { GameRules.canBath($0) } ?? false }
    var canPlay: Bool { state.map { GameRules.canPlay($0) } ?? false }
    var canSleep: Bool { state.map { GameRules.canSleep($0) } ?? false }
    var canWake: Bool { state.map { GameRules.canWake($0) } ?? false }
    var isSick: Bool { state.map { GameRules.isSick($0) } ?? false }
    var canTakeMedicine: Bool { state.map { GameRules.canTakeMedicine($0) } ?? false }
    var canHospital: Bool { state.map { GameRules.canHospital($0) } ?? false }
    var canRequestAid: Bool { state.map { GameRules.canRequestAid($0) } ?? false }
    var canUpgradeHome: Bool { state.map { GameRules.canUpgradeHome($0) } ?? false }
    var canBreed: Bool { state.map { GameRules.canBreed($0) } ?? false }
    var hasClaimableTaskReward: Bool {
        state.map { GameRules.hasClaimableTask($0) } ?? false
    }

    func canStartJob(_ id: String) -> Bool {
        state.map { GameRules.canStartJob($0, id: id) } ?? false
    }

    func canStartCourse(_ id: String) -> Bool {
        state.map { GameRules.canStartCourse($0, id: id, at: clock.now) } ?? false
    }

    func canStartAdventure(_ id: String) -> Bool {
        state.map { GameRules.canStartAdventure($0, id: id) } ?? false
    }

    func maxJobCount(id: String) -> Int {
        state.map { GameRules.maxJobCount($0, id: id) } ?? 0
    }

    func maxCourseCount(id: String) -> Int {
        state.map { GameRules.maxCourseCount($0, id: id, at: clock.now) } ?? 0
    }

    func maxAdventureCount(id: String) -> Int {
        state.map { GameRules.maxAdventureCount($0, id: id) } ?? 0
    }

    var canCancelRemainingActivity: Bool {
        state.map { GameRules.canCancelRemainingActivity($0) } ?? false
    }

    func reservationStatus(kind: ActivityState, id: String) -> ReservationStatus {
        guard let state else { return ReservationStatus(maxCount: 0, blockReason: .notBusy) }
        return GameRules.reservationStatus(kind: kind, id: id, state: state, at: clock.now)
    }

    func canReserve(kind: ActivityState, id: String) -> Bool {
        reservationStatus(kind: kind, id: id).blockReason == nil
    }

    func maxReserveCount(kind: ActivityState, id: String) -> Int {
        reservationStatus(kind: kind, id: id).maxCount
    }

    func canChallengeLeague(_ event: LeagueEvent) -> Bool {
        state.map { GameRules.canChallengeLeague($0, event: event) } ?? false
    }

    func canClaimDailyTask(_ id: String) -> Bool {
        state.map { GameRules.canClaimDailyTask($0, id: id) } ?? false
    }

    func canClaimCommission(_ id: String) -> Bool {
        state.map { GameRules.canClaimCommission($0, id: id) } ?? false
    }

    func canClaimWeeklyGoal(_ id: String) -> Bool {
        state.map { GameRules.canClaimWeeklyGoal($0, id: id) } ?? false
    }

    // MARK: - 今日潮汐 / 学费 / 复读课当日状态

    var todayTide: TodayTide {
        TodayTide.tide(for: clock.now)
    }

    func payableTuition(for course: CourseDefinition) -> Int {
        guard let state else { return GameRules.tuition(for: course, at: clock.now) }
        return GameRules.tuitionDue(for: course, state: state, at: clock.now)
    }

    func hasStudiedToday(courseID: String) -> Bool {
        guard let state else { return false }
        return GameRules.hasStudiedRepeatableToday(state, courseID: courseID, at: clock.now)
    }

    // MARK: - Onboarding

    @discardableResult
    func completeOnboarding(name: String) -> Bool {
        guard !isBlocked else { return false }
        guard let initial = GameRules.makeInitialState(name: name, now: clock.now) else { return false }
        state = initial
        persist()
        return true
    }

    // MARK: - Lifecycle

    func tick() {
        guard isForeground, var current = state, !isBlocked else { return }
        let now = clock.now
        let delta = now.timeIntervalSince(current.lastUpdatedAt)
        let log = GameEventLog()
        let before = current
        if delta < 0 {
            current.lastUpdatedAt = now
            GameRules.evaluateProgress(&current, at: now, log: log)
            GameRules.recordProgressEvents(before: before, after: current, at: now, log: log)
            state = current
            persist()
            emit(log)
            return
        }
        guard delta > 0 else { return }
        GameRules.advance(
            &current, by: delta, floor: 0, startingAt: current.lastUpdatedAt, random: random, log: log
        )
        current.lastUpdatedAt = now
        GameRules.recordProgressEvents(before: before, after: current, at: now, log: log)
        state = current
        if !log.events.isEmpty || shouldPersistOnTick(at: now) {
            persist()
        }
        emit(log)
    }

    private func shouldPersistOnTick(at now: Date) -> Bool {
        guard let lastPersistAt else { return true }
        return now.timeIntervalSince(lastPersistAt) >= Self.tickPersistInterval
    }

    func handleBackground() {
        isForeground = false
        persist()
    }

    func handleForeground() {
        isForeground = true
        guard var current = state, !isBlocked else { return }
        let now = clock.now
        let log = GameEventLog()
        let before = current
        GameRules.settleOffline(&current, at: now, random: random, log: log)
        GameRules.recordProgressEvents(before: before, after: current, at: now, log: log)
        state = current
        persist()
        emit(log)
    }

    func clearNotice() {
        notice = nil
    }

    func dismissToast(_ id: UUID) {
        toasts.removeAll { $0.id == id }
    }

    /// 界面层交互反馈音效（如 Tab 切换、设置开关）
    func playUISound(_ effect: SoundEffect) {
        onSound?(effect)
    }

    @discardableResult
    func resetSave() -> Bool {
        guard !isBlocked else { return false }
        do {
            try repository.clear()
        } catch {
            enqueueToast("存档重置失败")
            return false
        }
        state = nil
        notice = nil
        toasts = []
        return true
    }

    // MARK: - Intents

    @discardableResult
    func greet() -> Bool {
        mutate(sound: .hello) { state, now, log in GameRules.greet(&state, at: now, log: log) }
    }

    @discardableResult
    func feed(itemID: String) -> Bool {
        mutate(sound: .feed) { state, now, log in GameRules.feed(&state, itemID: itemID, at: now, log: log) }
    }

    @discardableResult
    func bath(itemID: String) -> Bool {
        mutate(sound: .bath) { state, now, log in GameRules.bath(&state, itemID: itemID, at: now, log: log) }
    }

    @discardableResult
    func play(itemID: String) -> Bool {
        mutate(sound: .play) { state, now, log in GameRules.play(&state, itemID: itemID, at: now, log: log) }
    }

    @discardableResult
    func sleep() -> Bool {
        mutate(sound: .sleep) { state, now, log in GameRules.sleep(&state, at: now, log: log) }
    }

    @discardableResult
    func wake() -> Bool {
        mutate(sound: .wake) { state, now, log in GameRules.wake(&state, at: now, log: log) }
    }

    @discardableResult
    func buyConsumable(itemID: String) -> Bool {
        mutate(sound: .purchase) { state, now, _ in
            GameRules.purchaseConsumable(&state, itemID: itemID, at: now)
        }
    }

    @discardableResult
    func buyDecoration(itemID: String) -> Bool {
        mutate(sound: .purchase) { state, now, _ in
            GameRules.purchaseDecoration(&state, itemID: itemID, at: now)
        }
    }

    @discardableResult
    func takeMedicine() -> Bool {
        mutate { state, now, log in GameRules.takeMedicine(&state, at: now, log: log) }
    }

    @discardableResult
    func goHospital() -> Bool {
        mutate { state, now, log in GameRules.goHospital(&state, at: now, log: log) }
    }

    @discardableResult
    func requestAid() -> Bool {
        mutate { state, now, log in GameRules.requestAid(&state, at: now, log: log) }
    }

    @discardableResult
    func startJob(id: String, count: Int = 1) -> Bool {
        mutate { state, now, log in
            GameRules.startJob(&state, id: id, at: now, count: count, log: log)
        }
    }

    @discardableResult
    func startCourse(id: String, count: Int = 1) -> Bool {
        mutate { state, now, log in
            GameRules.startCourse(&state, id: id, at: now, count: count, log: log)
        }
    }

    @discardableResult
    func startAdventure(id: String, count: Int = 1) -> Bool {
        mutate { state, now, log in
            GameRules.startAdventure(&state, id: id, at: now, count: count, log: log)
        }
    }

    @discardableResult
    func cancelRemainingActivity() -> Bool {
        mutate { state, _, log in GameRules.cancelRemainingActivity(&state, log: log) }
    }

    @discardableResult
    func reserveJob(id: String, count: Int = 1) -> Bool {
        mutate { state, now, log in
            GameRules.reserveActivity(&state, kind: .working, id: id, at: now, count: count, log: log)
        }
    }

    @discardableResult
    func reserveCourse(id: String, count: Int = 1) -> Bool {
        mutate { state, now, log in
            GameRules.reserveActivity(&state, kind: .studying, id: id, at: now, count: count, log: log)
        }
    }

    @discardableResult
    func reserveAdventure(id: String, count: Int = 1) -> Bool {
        mutate { state, now, log in
            GameRules.reserveActivity(&state, kind: .adventuring, id: id, at: now, count: count, log: log)
        }
    }

    @discardableResult
    func cancelReservation(at index: Int) -> Bool {
        mutate { state, _, log in GameRules.cancelReservation(&state, at: index, log: log) }
    }

    @discardableResult
    func challengeLeague(event: LeagueEvent) -> Bool {
        mutate { state, now, log in
            GameRules.challengeLeague(&state, event: event, at: now, log: log)
        }
    }

    @discardableResult
    func upgradeHome() -> Bool {
        mutate { state, now, log in GameRules.upgradeHome(&state, at: now, log: log) }
    }

    @discardableResult
    func claimDailyTask(id: String) -> Bool {
        mutate { state, now, log in GameRules.claimDailyTask(&state, id: id, at: now, log: log) }
    }

    @discardableResult
    func claimCommission(id: String) -> Bool {
        mutate { state, now, log in GameRules.claimCommission(&state, id: id, at: now, log: log) }
    }

    @discardableResult
    func claimWeeklyGoal(id: String) -> Bool {
        mutate { state, now, log in GameRules.claimWeeklyGoal(&state, id: id, at: now, log: log) }
    }

    @discardableResult
    func equipTitle(id: String?) -> Bool {
        mutate(sound: .tap) { state, _, _ in GameRules.equipTitle(&state, id: id) }
    }

    @discardableResult
    func breedNextGeneration(name: String) -> Bool {
        mutate { state, now, log in
            GameRules.breedNextGeneration(&state, name: name, at: now, log: log)
        }
    }

    // MARK: - Private

    private func loadInitial() {
        switch repository.load() {
        case .empty:
            state = nil
        case .loaded(var loaded):
            let now = clock.now
            let log = GameEventLog()
            let before = loaded
            GameRules.settleOffline(&loaded, at: now, random: random, log: log)
            GameRules.recordProgressEvents(before: before, after: loaded, at: now, log: log)
            state = loaded
            persist()
            emit(log)
        case .corrupted:
            state = nil
            notice = "存档损坏，已重新开始"
        case .unsupportedVersion:
            state = nil
            isBlocked = true
            notice = "存档版本过高，无法读取"
        }
    }

    private func mutate(
        sound: SoundEffect? = nil,
        _ body: (inout GameState, Date, GameEventLog) -> GameRuleError?
    ) -> Bool {
        guard var current = state, !isBlocked else { return false }
        let now = clock.now
        let log = GameEventLog()
        let before = current
        let delta = now.timeIntervalSince(current.lastUpdatedAt)
        if delta > 0 {
            GameRules.advance(
                &current, by: delta, floor: 0, startingAt: current.lastUpdatedAt, random: random, log: log
            )
            current.lastUpdatedAt = now
        } else if delta < 0 {
            current.lastUpdatedAt = now
        }
        let error = body(&current, now, log)
        GameRules.recordProgressEvents(before: before, after: current, at: now, log: log)
        state = current
        persist()
        if error == nil, let sound {
            onSound?(sound)
        }
        emit(log)
        return error == nil
    }

    private func emit(_ log: GameEventLog) {
        for event in log.events {
            if let text = event.toastText {
                enqueueToast(text)
            }
            if let sound = event.soundEffect {
                onSound?(sound)
            }
        }
    }

    private func enqueueToast(_ text: String) {
        let toast = GameToast(text: text)
        toasts.append(toast)
        if toasts.count > 6 {
            toasts.removeFirst(toasts.count - 6)
        }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.8))
            self?.dismissToast(toast.id)
        }
    }

    private func persist() {
        guard let state, !isBlocked else { return }
        do {
            try repository.save(state)
            lastPersistAt = clock.now
            hasReportedSaveFailure = false
        } catch {
            guard !hasReportedSaveFailure else { return }
            hasReportedSaveFailure = true
            enqueueToast("存档保存失败")
        }
    }
}
