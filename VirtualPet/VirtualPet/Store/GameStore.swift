import Foundation
import Observation

@Observable
final class GameStore {
    private(set) var state: GameState?
    private(set) var isBlocked = false
    var notice: String?

    private let clock: GameClock
    private let repository: SaveRepository
    private var isForeground = true

    init(clock: GameClock = SystemClock(), repository: SaveRepository = JSONFileSaveRepository()) {
        self.clock = clock
        self.repository = repository
        loadInitial()
    }

    // MARK: - Availability

    var canGreet: Bool { state.map { GameRules.canGreet($0) } ?? false }
    var canFeed: Bool { state.map { GameRules.canFeed($0) } ?? false }
    var canBath: Bool { state.map { GameRules.canBath($0) } ?? false }
    var canPlay: Bool { state.map { GameRules.canPlay($0) } ?? false }
    var canSleep: Bool { state.map { GameRules.canSleep($0) } ?? false }
    var canWake: Bool { state.map { GameRules.canWake($0) } ?? false }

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
        guard isForeground, var current = state else { return }
        let now = clock.now
        let delta = now.timeIntervalSince(current.lastUpdatedAt)
        if delta < 0 {
            current.lastUpdatedAt = now
            state = current
            persist()
            return
        }
        guard delta > 0 else { return }
        GameRules.advance(&current, by: delta, floor: 0)
        current.lastUpdatedAt = now
        state = current
        persist()
    }

    func handleBackground() {
        isForeground = false
        persist()
    }

    func handleForeground() {
        isForeground = true
        guard var current = state else { return }
        GameRules.settleOffline(&current, at: clock.now)
        state = current
        persist()
    }

    func clearNotice() {
        notice = nil
    }

    // MARK: - Intents

    @discardableResult
    func greet() -> Bool {
        mutate { GameRules.greet(&$0) }
    }

    @discardableResult
    func feed(itemID: String) -> Bool {
        mutate { GameRules.feed(&$0, itemID: itemID) }
    }

    @discardableResult
    func bath(itemID: String) -> Bool {
        mutate { GameRules.bath(&$0, itemID: itemID) }
    }

    @discardableResult
    func play(itemID: String) -> Bool {
        mutate { GameRules.play(&$0, itemID: itemID) }
    }

    @discardableResult
    func sleep() -> Bool {
        mutate { GameRules.sleep(&$0) }
    }

    @discardableResult
    func wake() -> Bool {
        mutate { GameRules.wake(&$0) }
    }

    @discardableResult
    func buyConsumable(itemID: String) -> Bool {
        mutate { GameRules.purchaseConsumable(&$0, itemID: itemID) }
    }

    @discardableResult
    func buyDecoration(itemID: String) -> Bool {
        mutate { GameRules.purchaseDecoration(&$0, itemID: itemID) }
    }

    // MARK: - Private

    private func loadInitial() {
        switch repository.load() {
        case .empty:
            state = nil
        case .loaded(var loaded):
            GameRules.settleOffline(&loaded, at: clock.now)
            state = loaded
            persist()
        case .corrupted:
            state = nil
            notice = "存档损坏，已重新开始"
        case .unsupportedVersion:
            state = nil
            isBlocked = true
            notice = "存档版本过高，无法读取"
        }
    }

    private func mutate(_ body: (inout GameState) -> GameRuleError?) -> Bool {
        guard var current = state else { return false }
        let now = clock.now
        let delta = now.timeIntervalSince(current.lastUpdatedAt)
        if delta > 0 {
            GameRules.advance(&current, by: delta, floor: 0)
            current.lastUpdatedAt = now
        } else if delta < 0 {
            current.lastUpdatedAt = now
        }
        let error = body(&current)
        state = current
        persist()
        return error == nil
    }

    private func persist() {
        guard let state, !isBlocked else { return }
        try? repository.save(state)
    }
}
