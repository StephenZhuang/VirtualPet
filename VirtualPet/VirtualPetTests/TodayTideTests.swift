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

    func testCareTideDoublesFeedBathPlayGrowthOnly() {
        let careDate = TideDates.date(for: .careGrowth)
        XCTAssertEqual(TodayTide.tide(for: careDate, calendar: TestCalendar.utc), .careGrowth)
        var state = GameState(createdAt: careDate, petName: "小龟", calendar: TestCalendar.utc)
        state.inventory = ["seaweed_seed": 2, "soap": 1, "ball": 1]
        state.stats.satiety = 10

        XCTAssertNil(GameRules.feed(&state, itemID: "seaweed_seed", at: careDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.growthXp, 20)
        state.stats.satiety = 10
        XCTAssertNil(GameRules.feed(&state, itemID: "seaweed_seed", at: careDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.growthXp, 40)
        XCTAssertEqual(state.daily.taskProgress["feed_twice"], 2)
        XCTAssertNil(GameRules.claimDailyTask(&state, id: "feed_twice", at: careDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.growthXp, 45)
        XCTAssertEqual(state.currency, 110)

        state.stats.cleanliness = 10
        XCTAssertNil(GameRules.bath(&state, itemID: "soap", at: careDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.growthXp, 65)

        state.stats.energy = 80
        state.stats.mood = 50
        XCTAssertNil(GameRules.play(&state, itemID: "ball", at: careDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.stats.energy, 65)
        XCTAssertEqual(state.stats.mood, 85)
        XCTAssertEqual(state.growthXp, 75)

        state.stats.mood = 50
        XCTAssertNil(GameRules.greet(&state, at: careDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.growthXp, 77)
        XCTAssertNil(GameRules.sleep(&state, at: careDate, calendar: TestCalendar.utc))
        XCTAssertNil(GameRules.wake(&state, at: careDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.growthXp, 80)
        XCTAssertEqual(state.currency, 110)
    }

    func testAdventureTideBoostsShellsBeforeHomeBonus() {
        let advDate = TideDates.date(for: .adventureShells)
        XCTAssertEqual(TodayTide.tide(for: advDate, calendar: TestCalendar.utc), .adventureShells)
        var state = GameState(createdAt: advDate, petName: "小龟", calendar: TestCalendar.utc)
        state.activity = .adventuring
        state.activityID = "shoal_walk"
        state.activityEndAt = advDate.addingTimeInterval(3600)
        let log = GameEventLog()
        GameRules.advance(
            &state, by: 3600, floor: 0, startingAt: advDate,
            calendar: TestCalendar.utc, random: StubRandomSource([20, 0]), log: log
        )
        XCTAssertEqual(state.currency, 130)
        XCTAssertEqual(state.growthXp, 10)
        XCTAssertEqual(log.events, [
            .adventureCompleted(locationID: "shoal_walk", shells: 30, growth: 10, dropID: "seaweed_seed")
        ])

        var palace = GameState(createdAt: advDate, petName: "小龟", calendar: TestCalendar.utc)
        palace.homeLevel = 5
        palace.activity = .adventuring
        palace.activityID = "shoal_walk"
        palace.activityEndAt = advDate.addingTimeInterval(3600)
        let palaceLog = GameEventLog()
        // 21 可区分叠乘顺序：先潮汐后家园得 35，反序得 36
        GameRules.advance(
            &palace, by: 3600, floor: 0, startingAt: advDate,
            calendar: TestCalendar.utc, random: StubRandomSource([21, 0]), log: palaceLog
        )
        XCTAssertEqual(palace.currency, 135)
        XCTAssertEqual(palace.growthXp, 12)
        XCTAssertEqual(palaceLog.events, [
            .adventureCompleted(locationID: "shoal_walk", shells: 35, growth: 12, dropID: "seaweed_seed")
        ])
    }

    func testTideFlipsAtLocalMidnight() {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        // 基准 UTC 08:00 在东八区为 16:00，再推进 8 小时恰为当地次日 00:00
        let localMidnight = TideDates.base.addingTimeInterval(8 * 3600)
        XCTAssertEqual(TodayTide.tide(for: localMidnight.addingTimeInterval(-1), calendar: local), .reading)
        XCTAssertEqual(TodayTide.tide(for: localMidnight, calendar: local), .swimming)
        // 同一时刻按 UTC 仍在同一日，潮汐不翻面
        XCTAssertEqual(TodayTide.tide(for: localMidnight.addingTimeInterval(-1), calendar: TestCalendar.utc), .reading)
        XCTAssertEqual(TodayTide.tide(for: localMidnight, calendar: TestCalendar.utc), .reading)
    }

    func testAdventureTideJudgedAtCompletionAcrossMidnight() {
        let midnight = TideDates.date(for: .adventureShells).addingTimeInterval(-8 * 3600)
        let startAt = midnight.addingTimeInterval(-1800)
        let finishAt = midnight.addingTimeInterval(1800)
        XCTAssertEqual(TodayTide.tide(for: startAt, calendar: TestCalendar.utc), .workShells)
        XCTAssertEqual(TodayTide.tide(for: finishAt, calendar: TestCalendar.utc), .adventureShells)
        var state = GameState(createdAt: startAt, petName: "小龟", calendar: TestCalendar.utc)
        state.activity = .adventuring
        state.activityID = "shoal_walk"
        state.activityEndAt = finishAt
        let log = GameEventLog()
        GameRules.advance(
            &state, by: 3600, floor: 0, startingAt: startAt,
            calendar: TestCalendar.utc, random: StubRandomSource([20, 0]), log: log
        )
        XCTAssertEqual(state.currency, 130)
        XCTAssertEqual(state.growthXp, 10)
        XCTAssertEqual(state.daily.date, "2027-01-18")
        XCTAssertEqual(log.events, [
            .adventureCompleted(locationID: "shoal_walk", shells: 30, growth: 10, dropID: "seaweed_seed")
        ])
    }

    func testTideDoesNotAffectLeagueDailyTaskOrCourseGrowth() {
        let careDate = TideDates.date(for: .careGrowth)
        var state = GameState(createdAt: careDate, petName: "小龟", calendar: TestCalendar.utc)
        state.attributes.intelligence = 12
        XCTAssertNil(GameRules.challengeLeague(&state, event: .intelligence, at: careDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.currency, 120)
        XCTAssertEqual(state.growthXp, 5)

        state.daily.taskProgress["work_once"] = 1
        XCTAssertNil(GameRules.claimDailyTask(&state, id: "work_once", at: careDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.currency, 135)
        XCTAssertEqual(state.growthXp, 10)

        XCTAssertNil(GameRules.startCourse(&state, id: "primary_school", at: careDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.currency, 35)
        GameRules.advance(
            &state, by: 1800, floor: 0, startingAt: careDate, calendar: TestCalendar.utc
        )
        XCTAssertEqual(state.attributes.intelligence, 20)
        XCTAssertEqual(state.growthXp, 20)
        XCTAssertEqual(state.currency, 35)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertEqual(state.education, .primary)
    }
}
