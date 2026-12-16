import Foundation

nonisolated protocol GameClock {
    var now: Date { get }
}

nonisolated struct SystemClock: GameClock {
    var now: Date { Date() }
}
