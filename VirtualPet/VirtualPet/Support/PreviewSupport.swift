#if DEBUG
import Foundation

nonisolated final class PreviewSaveRepository: SaveRepository {
    var result: SaveLoadResult
    init(_ result: SaveLoadResult = .empty) {
        self.result = result
    }
    func load() -> SaveLoadResult { result }
    func save(_ state: GameState) throws {}
    func clear() throws { result = .empty }
}

extension GameStore {
    static func preview(state: GameState? = nil) -> GameStore {
        let now = Date()
        let base = state ?? GameState(createdAt: now, petName: "小龟")
        return GameStore(
            clock: SystemClock(),
            repository: PreviewSaveRepository(.loaded(base))
        )
    }
}

nonisolated final class PreviewSettingsRepository: SettingsRepository {
    var settings: GameSettings
    init(_ settings: GameSettings = GameSettings()) {
        self.settings = settings
    }
    func load() -> GameSettings { settings }
    func save(_ settings: GameSettings) { self.settings = settings }
}

extension SettingsStore {
    static func preview() -> SettingsStore {
        SettingsStore(repository: PreviewSettingsRepository())
    }
}
#endif
