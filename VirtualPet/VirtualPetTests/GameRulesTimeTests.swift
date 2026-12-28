import XCTest
@testable import VirtualPet

final class GameRulesTimeTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeState() -> GameState {
        GameState(createdAt: start, petName: "小龟")
    }

    func testAwakeDecayOneHour() {
        var state = makeState()
        GameRules.advance(&state, by: 3600, floor: 0, startingAt: start)
        XCTAssertEqual(state.stats.satiety, 76, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 77, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 77, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 76, accuracy: 0.0001)
        XCTAssertEqual(state.stats.health, 100, accuracy: 0.0001)
    }

    func testLowSatietyAndCleanlinessAddMoodPenalty() {
        var state = makeState()
        state.stats.satiety = 18
        state.stats.cleanliness = 12
        state.stats.mood = 80
        GameRules.advance(&state, by: 3600, floor: 0, startingAt: start)
        XCTAssertEqual(state.stats.satiety, 14, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 9, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 73, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 76, accuracy: 0.0001)
        XCTAssertEqual(state.stats.health, 96, accuracy: 0.0001)
    }

    func testOfflineFloorOnlyStopsDecayAndNeverRaisesStats() {
        var state = makeState()
        state.stats.satiety = 5
        state.stats.cleanliness = 12
        state.stats.mood = 80
        state.stats.energy = 80
        GameRules.advance(&state, by: 3600, floor: 10, startingAt: start)
        XCTAssertEqual(state.stats.satiety, 5, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 10, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 73, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 76, accuracy: 0.0001)
    }

    func testSleepingAddsEnergyNoMoodDecayAndAutoWakesWithGrowth() {
        var state = makeState()
        state.activity = .sleeping
        state.stats.energy = 90
        state.stats.satiety = 80
        state.stats.cleanliness = 80
        state.stats.mood = 80
        state.growthXp = 0
        GameRules.advance(&state, by: 7200, floor: 0, startingAt: start)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertEqual(state.growthXp, 3)
        XCTAssertEqual(state.stats.energy, 94, accuracy: 0.0001)
        XCTAssertEqual(state.stats.satiety, 73, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 74.75, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 75.5, accuracy: 0.0001)
    }

    func testOfflineIntervalCapsAtSevenDaysAndHandlesRollback() {
        XCTAssertEqual(GameRules.offlineInterval(from: start, to: start.addingTimeInterval(3600)), 3600)
        XCTAssertEqual(
            GameRules.offlineInterval(from: start, to: start.addingTimeInterval(8 * 86400)), 7 * 86400
        )
        XCTAssertEqual(GameRules.offlineInterval(from: start, to: start.addingTimeInterval(-60)), 0)
    }

    func testSettleOfflineAppliesFloorAndResetsTimestamp() {
        var state = GameState(createdAt: start, petName: "小龟")
        state.lastUpdatedAt = start
        state.stats.satiety = 12
        let now = start.addingTimeInterval(3600)
        GameRules.settleOffline(&state, at: now)
        XCTAssertEqual(state.stats.satiety, 10, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 77, accuracy: 0.0001)
        XCTAssertEqual(state.lastUpdatedAt, now)
    }

    func testSettleOfflineOnClockRollbackDoesNotDecay() {
        var state = GameState(createdAt: start, petName: "小龟", calendar: TestCalendar.utc)
        state.lastUpdatedAt = start.addingTimeInterval(3600)
        state.daily.taskProgress["feed_twice"] = 1
        let rollback = start.addingTimeInterval(-86400)
        GameRules.settleOffline(&state, at: rollback, calendar: TestCalendar.utc)
        XCTAssertEqual(state.stats, PetStats())
        XCTAssertEqual(state.lastUpdatedAt, rollback)
        XCTAssertEqual(state.daily.date, "2027-01-14")
        XCTAssertEqual(state.daily.commissionIDs, ["part_time", "feast_day"])
        XCTAssertTrue(state.daily.taskProgress.isEmpty)
    }

    func testOfflineAfterBriefOnlineReachesAllOfflineFloors() {
        var state = makeState()
        GameRules.advance(&state, by: 10, floor: 0, startingAt: start)
        GameRules.advance(&state, by: 24 * 3600, floor: 10, startingAt: start)
        XCTAssertEqual(state.stats.satiety, 10, accuracy: 0.000001)
        XCTAssertEqual(state.stats.cleanliness, 10, accuracy: 0.000001)
        XCTAssertEqual(state.stats.mood, 10, accuracy: 0.000001)
        XCTAssertEqual(state.stats.energy, 10, accuracy: 0.000001)
    }

    func testRepeatedOfflineSettlementsKeepFloorsWithoutFreezingAtThreshold() {
        var state = makeState()
        GameRules.advance(&state, by: 10, floor: 0, startingAt: start)
        GameRules.advance(&state, by: 24 * 3600, floor: 10, startingAt: start)
        GameRules.advance(&state, by: 12 * 3600, floor: 10, startingAt: start)
        XCTAssertEqual(state.stats.satiety, 10, accuracy: 0.000001)
        XCTAssertEqual(state.stats.cleanliness, 10, accuracy: 0.000001)
        XCTAssertEqual(state.stats.mood, 10, accuracy: 0.000001)
        XCTAssertEqual(state.stats.energy, 10, accuracy: 0.000001)
    }

    func testMoodPenaltyAppliesAfterCrossingSatietyThreshold() {
        var state = makeState()
        state.stats.satiety = 24
        state.stats.cleanliness = 80
        state.stats.mood = 80
        state.stats.energy = 80
        GameRules.advance(&state, by: 2 * 3600, floor: 0, startingAt: start)
        XCTAssertEqual(state.stats.satiety, 16, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 74, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 72, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 72, accuracy: 0.0001)
    }

    func testMoodPenaltyAppliesAfterCrossingCleanlinessThreshold() {
        var state = makeState()
        state.stats.satiety = 80
        state.stats.cleanliness = 24
        state.stats.mood = 80
        state.stats.energy = 80
        GameRules.advance(&state, by: 2 * 3600, floor: 0, startingAt: start)
        XCTAssertEqual(state.stats.satiety, 72, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 18, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 72.6667, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 72, accuracy: 0.0001)
    }

    func testInProgressActivityWithoutEndTimeFallsBackToIdleAndDecays() {
        for activity in [ActivityState.working, .studying, .adventuring] {
            var state = makeState()
            state.activity = activity
            GameRules.advance(&state, by: 3600, floor: 0, startingAt: start)
            XCTAssertEqual(state.activity, .idle)
            XCTAssertNil(state.activityID)
            XCTAssertEqual(state.stats.satiety, 76, accuracy: 0.0001)
            XCTAssertEqual(state.stats.cleanliness, 77, accuracy: 0.0001)
            XCTAssertEqual(state.stats.mood, 77, accuracy: 0.0001)
            XCTAssertEqual(state.stats.energy, 76, accuracy: 0.0001)
        }
    }

    func testZeroAndNegativeIntervalsAreNoOp() {
        var state = makeState()
        GameRules.advance(&state, by: 0, floor: 10, startingAt: start)
        GameRules.advance(&state, by: -60, floor: 10, startingAt: start)
        XCTAssertEqual(state.stats, PetStats())
    }

    func testOfflineIdleExactlyOneHourDoesNotAutoSleep() {
        var state = makeState()
        state.lastUpdatedAt = start
        GameRules.settleOffline(&state, at: start.addingTimeInterval(3600))
        XCTAssertEqual(state.activity, .idle)
        XCTAssertEqual(state.counters.sleep, 0)
        XCTAssertEqual(state.stats.energy, 76, accuracy: 0.0001)
    }

    func testOfflineIdleAutoSleepsAfterOneHourAndWakesOnReturn() {
        var state = makeState()
        state.lastUpdatedAt = start
        GameRules.settleOffline(&state, at: start.addingTimeInterval(3 * 3600))
        XCTAssertEqual(state.activity, .idle)
        XCTAssertEqual(state.counters.sleep, 1)
        XCTAssertTrue(state.memoir.contains { $0.id == "first_sleep" })
        XCTAssertEqual(state.growthXp, 3)
        XCTAssertEqual(state.stats.satiety, 72, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 74, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 77, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 100, accuracy: 0.0001)
        XCTAssertEqual(state.stats.health, 100, accuracy: 0.0001)
    }

    func testOfflineAutoSleepStaysAsleepUntilEnergyFullOnReturn() {
        var state = makeState()
        state.lastUpdatedAt = start
        GameRules.settleOffline(&state, at: start.addingTimeInterval(5400))
        XCTAssertEqual(state.activity, .sleeping)
        XCTAssertEqual(state.growthXp, 0)
        XCTAssertEqual(state.counters.sleep, 1)
        XCTAssertEqual(state.stats.energy, 86, accuracy: 0.0001)
        XCTAssertEqual(state.stats.satiety, 75, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 76.25, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 77, accuracy: 0.0001)

        GameRules.advance(&state, by: 2520, floor: 0, startingAt: start.addingTimeInterval(5400))
        XCTAssertEqual(state.activity, .idle)
        XCTAssertEqual(state.stats.energy, 100, accuracy: 0.0001)
        XCTAssertEqual(state.growthXp, 3)
    }

    func testOfflineAutoSleepWaitsForActivityCompletionBeforeCountingIdle() {
        var state = makeState()
        XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: start))
        state.lastUpdatedAt = start
        GameRules.settleOffline(&state, at: start.addingTimeInterval(2 * 3600))
        XCTAssertEqual(state.activity, .sleeping)
        XCTAssertEqual(state.currency, 125)
        XCTAssertEqual(state.growthXp, 8)
        XCTAssertEqual(state.counters.sleep, 1)
        XCTAssertEqual(state.stats.satiety, 63, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 64.75, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 75.5, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 59, accuracy: 0.0001)
    }

    func testOnlineIdleDoesNotAutoSleep() {
        var state = makeState()
        GameRules.advance(&state, by: 3 * 3600, floor: 0, startingAt: start)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertEqual(state.counters.sleep, 0)
        XCTAssertEqual(state.stats.energy, 68, accuracy: 0.0001)
    }

    func testOfflineManualSleepWakesThenIdleAutoSleepsToReturn() {
        var state = makeState()
        state.activity = .sleeping
        state.stats.energy = 90
        state.lastUpdatedAt = start
        GameRules.settleOffline(&state, at: start.addingTimeInterval(2 * 3600))
        XCTAssertEqual(state.activity, .idle)
        XCTAssertEqual(state.growthXp, 6)
        XCTAssertEqual(state.counters.sleep, 1)
        XCTAssertEqual(state.stats.satiety, 74, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 75.5, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 77, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 100, accuracy: 0.0001)
    }

    func testSettleOfflineClampsLegacyLongActivityToThirtyMinutesFromNow() {
        var state = makeState()
        state.activity = .working
        state.activityID = "flyer"
        state.activityEndAt = start.addingTimeInterval(14400)
        state.lastUpdatedAt = start
        GameRules.settleOffline(&state, at: start.addingTimeInterval(600))
        XCTAssertEqual(state.activity, .working)
        XCTAssertEqual(state.activityEndAt, start.addingTimeInterval(2400))
        XCTAssertEqual(state.currency, 100)
        XCTAssertEqual(state.counters.work, 0)

        GameRules.settleOffline(&state, at: start.addingTimeInterval(2400))
        XCTAssertEqual(state.activity, .idle)
        XCTAssertNil(state.activityID)
        XCTAssertNil(state.activityEndAt)
        XCTAssertEqual(state.currency, 125)
        XCTAssertEqual(state.counters.work, 1)
        XCTAssertEqual(state.growthXp, 8)
    }

    func testSettleOfflineClampsLegacyActivityBeforeClockRollback() {
        var state = makeState()
        state.activity = .working
        state.activityID = "flyer"
        state.activityEndAt = start.addingTimeInterval(14400)
        state.lastUpdatedAt = start.addingTimeInterval(3600)
        let rollback = start.addingTimeInterval(600)
        GameRules.settleOffline(&state, at: rollback)
        XCTAssertEqual(state.activity, .working)
        XCTAssertEqual(state.activityEndAt, rollback.addingTimeInterval(1800))
        XCTAssertEqual(state.lastUpdatedAt, rollback)
        XCTAssertEqual(state.currency, 100)
        XCTAssertEqual(state.counters.work, 0)
    }

    func testSettleOfflineLeavesValidThirtyMinuteActivityUnclamped() {
        var state = makeState()
        state.activity = .working
        state.activityID = "flyer"
        state.activityEndAt = start.addingTimeInterval(1800)
        state.lastUpdatedAt = start
        GameRules.settleOffline(&state, at: start.addingTimeInterval(600))
        XCTAssertEqual(state.activity, .working)
        XCTAssertEqual(state.activityEndAt, start.addingTimeInterval(1800))
    }
}
