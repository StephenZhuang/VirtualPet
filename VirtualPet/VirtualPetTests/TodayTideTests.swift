import XCTest
@testable import VirtualPet

final class TodayTideTests: XCTestCase {
    func testTideOrderAndDisplayText() {
        XCTAssertEqual(TodayTide.allCases.map(\.rawValue), [
            "music", "reading", "swimming", "workShells",
            "adventureShells", "tuition", "careGrowth", "workGrowth"
        ])
        XCTAssertEqual(TodayTide.workShells.displayText, "今日潮汐 · 打工贝壳 +30%")
        XCTAssertEqual(TodayTide.adventureShells.displayText, "今日潮汐 · 冒险贝壳 +50%")
        XCTAssertEqual(TodayTide.tuition.displayText, "今日潮汐 · 学费 −25%")
        XCTAssertEqual(TodayTide.reading.displayText, "今日潮汐 · 阅读课属性翻倍")
        XCTAssertEqual(TodayTide.swimming.displayText, "今日潮汐 · 游泳课属性翻倍")
        XCTAssertEqual(TodayTide.music.displayText, "今日潮汐 · 音乐课属性翻倍")
        XCTAssertEqual(TodayTide.careGrowth.displayText, "今日潮汐 · 照料成长值翻倍")
        XCTAssertEqual(TodayTide.workGrowth.displayText, "今日潮汐 · 打工成长值 +50%")
        XCTAssertTrue(TodayTide.allCases.allSatisfy { $0.displayText.hasPrefix("今日潮汐 · ") })
        XCTAssertEqual(TodayTide.reading.repeatableAttribute, .intelligence)
        XCTAssertEqual(TodayTide.swimming.repeatableAttribute, .physique)
        XCTAssertEqual(TodayTide.music.repeatableAttribute, .charm)
        for tide in [TodayTide.workShells, .adventureShells, .tuition, .careGrowth, .workGrowth] {
            XCTAssertNil(tide.repeatableAttribute)
        }
    }

    func testTideDeterminedByLocalDateAndCoversPool() {
        let base = TideDates.base
        XCTAssertEqual(TodayTide.tide(for: base, calendar: TestCalendar.utc), .reading)
        XCTAssertEqual(TodayTide.tide(for: base.addingTimeInterval(-86400), calendar: TestCalendar.utc), .music)
        XCTAssertEqual(TodayTide.tide(for: base.addingTimeInterval(86400), calendar: TestCalendar.utc), .swimming)
        XCTAssertEqual(
            TodayTide.tide(for: base, calendar: TestCalendar.utc),
            TodayTide.tide(for: base.addingTimeInterval(3600), calendar: TestCalendar.utc)
        )
        let covered = Set((0..<8).map {
            TodayTide.tide(for: base.addingTimeInterval(Double($0) * 86400), calendar: TestCalendar.utc)
        })
        XCTAssertEqual(covered, Set(TodayTide.allCases))
        XCTAssertEqual(TideDates.date(for: .tuition), base.addingTimeInterval(4 * 86400))
    }

    func testDayNumberAndWeekKey() {
        let base = TideDates.base
        XCTAssertEqual(GameRules.dayNumber(for: Date(timeIntervalSince1970: 0), calendar: TestCalendar.utc), 0)
        XCTAssertEqual(GameRules.dayNumber(for: base, calendar: TestCalendar.utc), 20833)
        XCTAssertEqual(GameRules.dayNumber(for: base.addingTimeInterval(-86400), calendar: TestCalendar.utc), 20832)
        XCTAssertEqual(GameRules.dayNumber(for: base.addingTimeInterval(86400), calendar: TestCalendar.utc), 20834)
        XCTAssertEqual(GameRules.weekKey(for: base.addingTimeInterval(-374400), calendar: TestCalendar.utc), "2027-01-11")
        XCTAssertEqual(GameRules.weekKey(for: base, calendar: TestCalendar.utc), "2027-01-11")
        XCTAssertEqual(GameRules.weekKey(for: base.addingTimeInterval(230340), calendar: TestCalendar.utc), "2027-01-11")
        XCTAssertEqual(GameRules.weekKey(for: base.addingTimeInterval(230400), calendar: TestCalendar.utc), "2027-01-18")
        XCTAssertEqual(GameRules.weekKey(for: base.addingTimeInterval(-417600), calendar: TestCalendar.utc), "2027-01-04")
    }
}
