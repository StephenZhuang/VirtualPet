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
    var failsSave = false
    var failsClear = false

    init(_ loadResult: SaveLoadResult = .empty) {
        self.loadResult = loadResult
    }

    func load() -> SaveLoadResult {
        loadResult
    }

    func save(_ state: GameState) throws {
        if failsSave { throw SaveStubError.failed }
        savedStates.append(state)
        loadResult = .loaded(state)
    }

    func clear() throws {
        if failsClear { throw SaveStubError.failed }
        loadResult = .empty
    }
}

nonisolated enum SaveStubError: Error {
    case failed
}

nonisolated enum TestCalendar {
    /// 固定 UTC 公历，避免日常刷新测试受本机时区影响
    static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()
}

/// 按预设序列依次返回值（超出范围自动钳制到区间内），用尽后循环；用于冒险收益 / 掉落的确定性测试
nonisolated final class StubRandomSource: RandomSource {
    private var values: [Int]
    private var index = 0

    init(_ values: [Int]) {
        self.values = values
    }

    func nextInt(in range: ClosedRange<Int>) -> Int {
        guard !values.isEmpty else { return range.lowerBound }
        let value = values[index % values.count]
        index += 1
        return min(max(value, range.lowerBound), range.upperBound)
    }
}
