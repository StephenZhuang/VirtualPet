import XCTest
@testable import VirtualPet

final class GameRulesHealthTimeTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeState() -> GameState {
        GameState(createdAt: start, petName: "小龟")
    }

    func testSickThresholdAndBlockedActions() {
        var state = makeState()
        state.stats.health = 30
        XCTAssertTrue(GameRules.isSick(state))
        XCTAssertTrue(state.isSick)
        XCTAssertFalse(GameRules.canPlay(state))
        state.inventory["ball"] = 1
        XCTAssertEqual(GameRules.play(&state, itemID: "ball", at: start), .conditionNotMet)
        XCTAssertEqual(state.inventory["ball"], 1)
        XCTAssertTrue(GameRules.canGreet(state))
        XCTAssertTrue(GameRules.canFeed(state))
        XCTAssertTrue(GameRules.canBath(state))
        XCTAssertTrue(GameRules.canSleep(state))

        state.stats.health = 30.0001
        XCTAssertFalse(GameRules.isSick(state))
        XCTAssertTrue(GameRules.canPlay(state))
    }

    func testHealthRegenerationCapsAtHundred() {
        var state = makeState()
        state.stats.health = 98
        GameRules.advance(&state, by: 2 * 3600, floor: 0, startingAt: start)
        XCTAssertEqual(state.stats.health, 100, accuracy: 0.0001)
    }

    func testHealthDecaysWhenSatietyOrCleanlinessBelowThreshold() {
        var state = makeState()
        state.stats.health = 50
        state.stats.satiety = 18
        state.stats.cleanliness = 80
        GameRules.advance(&state, by: 3600, floor: 0, startingAt: start)
        XCTAssertEqual(state.stats.health, 46, accuracy: 0.0001)

        var dirty = makeState()
        dirty.stats.health = 50
        dirty.stats.satiety = 80
        dirty.stats.cleanliness = 18
        GameRules.advance(&dirty, by: 3600, floor: 0, startingAt: start)
        XCTAssertEqual(dirty.stats.health, 46, accuracy: 0.0001)

        var boundary = makeState()
        boundary.stats.health = 50
        boundary.stats.satiety = 20
        boundary.stats.cleanliness = 20
        GameRules.advance(&boundary, by: 3600, floor: 0, startingAt: start)
        XCTAssertEqual(boundary.stats.health, 46, accuracy: 0.0001)
    }

    func testNaturalRecoverySwitchesToDoubleRateAtThirtyAndResetsAidFlag() {
        var state = makeState()
        state.stats.health = 28
        state.sicknessAidUsed = true
        GameRules.advance(&state, by: 2 * 3600, floor: 0, startingAt: start)
        XCTAssertEqual(state.stats.health, 30, accuracy: 0.0001)
        XCTAssertTrue(GameRules.isSick(state))
        XCTAssertTrue(state.sicknessAidUsed)

        GameRules.advance(&state, by: 3600, floor: 0, startingAt: start)
        XCTAssertEqual(state.stats.health, 32, accuracy: 0.0001)
        XCTAssertFalse(GameRules.isSick(state))
        XCTAssertFalse(state.sicknessAidUsed)
    }

    func testNaturalRecoveryEventDrivenInSingleLongAdvance() {
        var state = makeState()
        state.stats.health = 28
        GameRules.advance(&state, by: 3 * 3600, floor: 0, startingAt: start)
        XCTAssertEqual(state.stats.health, 32, accuracy: 0.0001)
        XCTAssertFalse(state.sicknessAidUsed)
        XCTAssertFalse(GameRules.isSick(state))
    }

    func testHealthDecaysIntoSicknessWhenConditionsBad() {
        var state = makeState()
        state.stats.health = 32
        state.stats.satiety = 18
        state.stats.cleanliness = 80
        GameRules.advance(&state, by: 3600, floor: 0, startingAt: start)
        XCTAssertEqual(state.stats.health, 28, accuracy: 0.0001)
        XCTAssertTrue(GameRules.isSick(state))
    }

    func testSickSleepRecoveryHalved() {
        var state = makeState()
        state.activity = .sleeping
        state.stats.health = 20
        state.stats.energy = 40
        GameRules.advance(&state, by: 3600, floor: 0, startingAt: start)
        XCTAssertEqual(state.stats.energy, 50, accuracy: 0.0001)
        XCTAssertEqual(state.stats.health, 21, accuracy: 0.0001)

        var healthy = makeState()
        healthy.activity = .sleeping
        healthy.stats.health = 60
        healthy.stats.energy = 40
        GameRules.advance(&healthy, by: 3600, floor: 0, startingAt: start)
        XCTAssertEqual(healthy.stats.energy, 60, accuracy: 0.0001)
        XCTAssertEqual(healthy.stats.health, 62, accuracy: 0.0001)
    }

    func testHomeLevel2BoostSleepRecovery() {
        var healthy = makeState()
        healthy.homeLevel = 2
        healthy.activity = .sleeping
        healthy.stats.health = 60
        healthy.stats.energy = 40
        GameRules.advance(&healthy, by: 3600, floor: 0, startingAt: start)
        XCTAssertEqual(healthy.stats.energy, 62, accuracy: 0.0001)

        var sick = makeState()
        sick.homeLevel = 2
        sick.activity = .sleeping
        sick.stats.health = 20
        sick.stats.energy = 40
        GameRules.advance(&sick, by: 3600, floor: 0, startingAt: start)
        XCTAssertEqual(sick.stats.energy, 51, accuracy: 0.0001)
    }

    func testHomeLevel3ReducesAwakeAndSleepDecay() {
        var awake = makeState()
        awake.homeLevel = 3
        GameRules.advance(&awake, by: 3600, floor: 0, startingAt: start)
        XCTAssertEqual(awake.stats.satiety, 76.4, accuracy: 0.0001)
        XCTAssertEqual(awake.stats.cleanliness, 77.3, accuracy: 0.0001)
        XCTAssertEqual(awake.stats.mood, 77.3, accuracy: 0.0001)
        XCTAssertEqual(awake.stats.energy, 76.4, accuracy: 0.0001)
        XCTAssertEqual(awake.stats.health, 100, accuracy: 0.0001)

        var sleeping = makeState()
        sleeping.homeLevel = 3
        sleeping.activity = .sleeping
        sleeping.stats.health = 60
        sleeping.stats.energy = 40
        GameRules.advance(&sleeping, by: 3600, floor: 0, startingAt: start)
        XCTAssertEqual(sleeping.stats.energy, 62, accuracy: 0.0001)
        XCTAssertEqual(sleeping.stats.satiety, 78.2, accuracy: 0.0001)
        XCTAssertEqual(sleeping.stats.cleanliness, 78.65, accuracy: 0.0001)
        XCTAssertEqual(sleeping.stats.mood, 80, accuracy: 0.0001)
    }

    func testJobCompletesAtEndAtWithFullRewardsForLevelOneHome() {
        var state = makeState()
        XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: start))
        XCTAssertEqual(state.activity, .working)
        XCTAssertEqual(state.activityID, "flyer")
        XCTAssertEqual(state.activityEndAt, start.addingTimeInterval(1800))
        XCTAssertEqual(state.currency, 100)

        let log = GameEventLog()
        GameRules.advance(&state, by: 7200, floor: 0, startingAt: start, log: log)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertNil(state.activityID)
        XCTAssertNil(state.activityEndAt)
        XCTAssertEqual(state.currency, 125)
        XCTAssertEqual(state.growthXp, 8)
        XCTAssertEqual(state.stats.satiety, 62, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 64, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 74, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 47, accuracy: 0.0001)
        XCTAssertEqual(state.stats.health, 100, accuracy: 0.0001)
        XCTAssertEqual(state.counters.work, 1)
        XCTAssertEqual(state.codex.jobs, ["flyer"])
        XCTAssertEqual(state.daily.taskProgress["work_once"], 1)
        XCTAssertTrue(state.memoir.contains { $0.id == "first_work" })
        XCTAssertEqual(log.events, [.jobCompleted(jobID: "flyer", shells: 25, growth: 8)])
    }

    func testJobCompletionAppliesHomeLevel4And5Bonuses() {
        var state = makeState()
        state.homeLevel = 5
        XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: start))
        let log = GameEventLog()
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: start, log: log)
        XCTAssertEqual(state.currency, 128)
        XCTAssertEqual(state.growthXp, 9)
        XCTAssertEqual(state.stats.energy, 53.2, accuracy: 0.0001)
        XCTAssertEqual(state.stats.satiety, 68.2, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 68.65, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 78.65, accuracy: 0.0001)
        XCTAssertEqual(log.events, [.jobCompleted(jobID: "flyer", shells: 28, growth: 9)])
    }

    func testOfflineSettlementCompletesActivityAtEventTime() {
        var state = makeState()
        XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: start))
        let log = GameEventLog()
        GameRules.settleOffline(&state, at: start.addingTimeInterval(1800), log: log)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertEqual(state.currency, 125)
        XCTAssertEqual(state.growthXp, 8)
        XCTAssertEqual(state.lastUpdatedAt, start.addingTimeInterval(1800))
        XCTAssertEqual(log.events, [.jobCompleted(jobID: "flyer", shells: 25, growth: 8)])
    }

    func testOfflineHealthFloorAndBelowFloorValuesAreNeverRaised() {
        var state = makeState()
        state.stats.satiety = 5
        state.stats.health = 100
        state.lastUpdatedAt = start
        GameRules.settleOffline(&state, at: start.addingTimeInterval(24 * 3600))
        XCTAssertEqual(state.stats.satiety, 5, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 10, accuracy: 0.0001)
        XCTAssertEqual(state.stats.health, 10, accuracy: 0.0001)
    }

    func testOnlineDecayReachesZeroAndStops() {
        var state = makeState()
        state.stats.satiety = 5
        state.stats.cleanliness = 5
        state.stats.mood = 5
        state.stats.energy = 5
        state.stats.health = 50
        GameRules.advance(&state, by: 48 * 3600, floor: 0, startingAt: start)
        XCTAssertEqual(state.stats.satiety, 0, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 0, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 0, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 0, accuracy: 0.0001)
        XCTAssertEqual(state.stats.health, 0, accuracy: 0.0001)
        XCTAssertTrue(GameRules.isSick(state))
    }
}
