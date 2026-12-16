import Foundation
@testable import VirtualPet

nonisolated final class TestClock: GameClock {
    var now: Date
    init(_ now: Date) {
        self.now = now
    }
}

nonisolated final class InMemorySaveRepository: SaveRepository {
    var loadResult: SaveLoadResult
    private(set) var savedStates: [GameState] = []

    init(_ loadResult: SaveLoadResult = .empty) {
        self.loadResult = loadResult
    }

    func load() -> SaveLoadResult {
        loadResult
    }

    func save(_ state: GameState) throws {
        savedStates.append(state)
        loadResult = .loaded(state)
    }
}
