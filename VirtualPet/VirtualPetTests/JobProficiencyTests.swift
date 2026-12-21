import XCTest
@testable import VirtualPet

final class JobProficiencyTests: XCTestCase {
    func testJobStarsAndStarText() {
        XCTAssertEqual(GameRules.jobStars(count: 0), 0)
        XCTAssertEqual(GameRules.jobStars(count: 4), 0)
        XCTAssertEqual(GameRules.jobStars(count: 5), 1)
        XCTAssertEqual(GameRules.jobStars(count: 9), 1)
        XCTAssertEqual(GameRules.jobStars(count: 10), 2)
        XCTAssertEqual(GameRules.jobStars(count: 24), 4)
        XCTAssertEqual(GameRules.jobStars(count: 25), 5)
        XCTAssertEqual(GameRules.jobStars(count: 30), 5)
        XCTAssertEqual(GameRules.jobStars(count: -3), 0)
        XCTAssertEqual(GameRules.jobStarText(count: 0), "☆☆☆☆☆ 0/5")
        XCTAssertEqual(GameRules.jobStarText(count: 4), "☆☆☆☆☆ 4/5")
        XCTAssertEqual(GameRules.jobStarText(count: 5), "★☆☆☆☆ 5/10")
        XCTAssertEqual(GameRules.jobStarText(count: 24), "★★★★☆ 24/25")
        XCTAssertEqual(GameRules.jobStarText(count: 25), "★★★★★ 25/25")
        XCTAssertEqual(GameRules.jobStarText(count: 30), "★★★★★ 25/25")
        XCTAssertEqual(GameRules.jobStarText(count: -3), "☆☆☆☆☆ 0/5")
    }

    func testJobCompletionUsesStarsFromBeforeCompletion() {
        let base = TideDates.base
        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        state.jobCounts["flyer"] = 5
        state.activity = .working
        state.activityID = "flyer"
        state.activityEndAt = base.addingTimeInterval(1800)
        let log = GameEventLog()
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc, log: log)
        XCTAssertEqual(state.jobCounts["flyer"], 6)
        XCTAssertEqual(state.currency, 126)
        XCTAssertEqual(state.growthXp, 8)
        XCTAssertEqual(log.events, [.jobCompleted(jobID: "flyer", shells: 26, growth: 8)])

        state.stats.energy = 80
        state.activity = .working
        state.activityID = "flyer"
        state.activityEndAt = base.addingTimeInterval(3600)
        let log2 = GameEventLog()
        GameRules.advance(
            &state, by: 1800, floor: 0, startingAt: base.addingTimeInterval(1800),
            calendar: TestCalendar.utc, log: log2
        )
        XCTAssertEqual(state.jobCounts["flyer"], 7)
        XCTAssertEqual(state.currency, 152)
        XCTAssertEqual(state.growthXp, 16)
        XCTAssertEqual(log2.events, [.jobCompleted(jobID: "flyer", shells: 26, growth: 8)])

        var fresh = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        fresh.jobCounts["flyer"] = 4
        fresh.activity = .working
        fresh.activityID = "flyer"
        fresh.activityEndAt = base.addingTimeInterval(1800)
        let log3 = GameEventLog()
        GameRules.advance(&fresh, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc, log: log3)
        XCTAssertEqual(fresh.jobCounts["flyer"], 5)
        XCTAssertEqual(fresh.currency, 125)
        XCTAssertEqual(fresh.growthXp, 8)
        XCTAssertEqual(log3.events, [.jobCompleted(jobID: "flyer", shells: 25, growth: 8)])
    }

    func testStarBonusShellsRoundsDownAndGrowthUnaffected() {
        let base = TideDates.base
        let cases: [(Int, Int)] = [(5, 26), (10, 27), (15, 28), (20, 30), (25, 31)]
        for (count, expectedShells) in cases {
            var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
            state.jobCounts["flyer"] = count
            state.activity = .working
            state.activityID = "flyer"
            state.activityEndAt = base.addingTimeInterval(1800)
            let log = GameEventLog()
            GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc, log: log)
            XCTAssertEqual(state.currency, 100 + expectedShells)
            XCTAssertEqual(state.growthXp, 8)
            XCTAssertEqual(log.events, [.jobCompleted(jobID: "flyer", shells: expectedShells, growth: 8)])
        }
    }

    func testStackingOrderWithTideAndHome() {
        let workShellDate = TideDates.date(for: .workShells)
        var state = GameState(createdAt: workShellDate, petName: "小龟", calendar: TestCalendar.utc)
        state.homeLevel = 5
        state.jobCounts["waiter"] = 5
        state.activity = .working
        state.activityID = "waiter"
        state.activityEndAt = workShellDate.addingTimeInterval(3600)
        let log = GameEventLog()
        GameRules.advance(&state, by: 3600, floor: 0, startingAt: workShellDate, calendar: TestCalendar.utc, log: log)
        XCTAssertEqual(state.currency, 208)
        XCTAssertEqual(state.growthXp, 18)
        XCTAssertEqual(log.events, [.jobCompleted(jobID: "waiter", shells: 108, growth: 18)])

        let workGrowthDate = TideDates.date(for: .workGrowth)
        var growthState = GameState(createdAt: workGrowthDate, petName: "小龟", calendar: TestCalendar.utc)
        growthState.homeLevel = 4
        growthState.activity = .working
        growthState.activityID = "flyer"
        growthState.activityEndAt = workGrowthDate.addingTimeInterval(1800)
        let growthLog = GameEventLog()
        GameRules.advance(
            &growthState, by: 1800, floor: 0, startingAt: workGrowthDate,
            calendar: TestCalendar.utc, log: growthLog
        )
        XCTAssertEqual(growthState.currency, 125)
        XCTAssertEqual(growthState.growthXp, 14)
        XCTAssertEqual(growthLog.events, [.jobCompleted(jobID: "flyer", shells: 25, growth: 14)])
    }

    func testRecordProgressEventsEmitsJobStarUp() {
        let base = TideDates.base
        let state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        var after = state
        after.jobCounts["flyer"] = 5
        let log = GameEventLog()
        GameRules.recordProgressEvents(before: state, after: after, at: base, log: log)
        XCTAssertEqual(log.events, [.jobStarUp(jobID: "flyer", stars: 1)])

        var before2 = state
        before2.jobCounts["flyer"] = 9
        var after2 = before2
        after2.jobCounts["flyer"] = 15
        let log2 = GameEventLog()
        GameRules.recordProgressEvents(before: before2, after: after2, at: base, log: log2)
        XCTAssertEqual(log2.events, [
            .jobStarUp(jobID: "flyer", stars: 2),
            .jobStarUp(jobID: "flyer", stars: 3)
        ])

        var before3 = state
        var after3 = state
        after3.jobCounts["flyer"] = 1
        let log3 = GameEventLog()
        GameRules.recordProgressEvents(before: before3, after: after3, at: base, log: log3)
        XCTAssertTrue(log3.events.isEmpty)
        before3.jobCounts["flyer"] = 1
        after3.jobCounts["flyer"] = 2
        let log4 = GameEventLog()
        GameRules.recordProgressEvents(before: before3, after: after3, at: base, log: log4)
        XCTAssertTrue(log4.events.isEmpty)

        var before4 = state
        before4.jobCounts["flyer"] = 24
        var after4 = before4
        after4.jobCounts["flyer"] = 25
        let log5 = GameEventLog()
        GameRules.recordProgressEvents(before: before4, after: after4, at: base, log: log5)
        XCTAssertEqual(log5.events, [.jobStarUp(jobID: "flyer", stars: 5)])

        var before5 = state
        before5.jobCounts["flyer"] = 25
        var after5 = before5
        after5.jobCounts["flyer"] = 30
        let log6 = GameEventLog()
        GameRules.recordProgressEvents(before: before5, after: after5, at: base, log: log6)
        XCTAssertTrue(log6.events.isEmpty)

        XCTAssertEqual(GameEvent.jobStarUp(jobID: "flyer", stars: 2).toastText, "「发传单」升到 2 星")
        XCTAssertNil(GameEvent.jobStarUp(jobID: "flyer", stars: 1).soundEffect)
    }

    func testAdvanceAndRecordProgressEventsEmitStarUp() {
        let base = TideDates.base
        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        state.codex.jobs = ["flyer"]
        state.jobCounts["flyer"] = 4
        state.activity = .working
        state.activityID = "flyer"
        state.activityEndAt = base.addingTimeInterval(1800)
        let before = state
        let log = GameEventLog()
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc, log: log)
        GameRules.recordProgressEvents(
            before: before, after: state, at: base.addingTimeInterval(1800), log: log
        )
        XCTAssertEqual(log.events, [
            .jobCompleted(jobID: "flyer", shells: 25, growth: 8),
            .jobStarUp(jobID: "flyer", stars: 1)
        ])
    }
}
