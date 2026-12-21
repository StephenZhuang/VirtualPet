import XCTest
@testable import VirtualPet

final class GameRulesActionsM2Tests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeState() -> GameState {
        GameState(createdAt: start, petName: "小龟")
    }

    func testFeedUpdatesCountersCodexDailyAndMemoir() {
        var state = makeState()
        state.inventory["seaweed_seed"] = 3
        XCTAssertNil(GameRules.feed(&state, itemID: "seaweed_seed", at: start))
        XCTAssertEqual(state.counters.feed, 1)
        XCTAssertEqual(state.codex.foods, ["seaweed_seed"])
        XCTAssertEqual(state.daily.taskProgress["feed_twice"], 1)
        XCTAssertTrue(state.memoir.contains { $0.id == "first_feed" })

        XCTAssertNil(GameRules.feed(&state, itemID: "seaweed_seed", at: start))
        XCTAssertEqual(state.counters.feed, 2)
        XCTAssertEqual(state.daily.taskProgress["feed_twice"], 2)

        state.stats.satiety = 10
        XCTAssertNil(GameRules.feed(&state, itemID: "seaweed_seed", at: start))
        XCTAssertEqual(state.counters.feed, 3)
        XCTAssertEqual(state.daily.taskProgress["feed_twice"], 2)
        XCTAssertEqual(state.memoir.filter { $0.id == "first_feed" }.count, 1)
        XCTAssertEqual(state.codex.foods, ["seaweed_seed"])
    }

    func testBathPlaySleepMemoirsAndCounters() {
        var state = makeState()
        state.inventory["soap"] = 1
        state.inventory["ball"] = 1
        XCTAssertNil(GameRules.bath(&state, itemID: "soap", at: start))
        XCTAssertEqual(state.counters.bath, 1)
        XCTAssertTrue(state.memoir.contains { $0.id == "first_bath" })
        XCTAssertNil(GameRules.play(&state, itemID: "ball", at: start))
        XCTAssertEqual(state.counters.play, 1)
        XCTAssertTrue(state.memoir.contains { $0.id == "first_play" })
        XCTAssertNil(GameRules.sleep(&state, at: start))
        XCTAssertEqual(state.counters.sleep, 1)
        XCTAssertTrue(state.memoir.contains { $0.id == "first_sleep" })
    }

    func testFeedWithoutBuyingDoesNotAdvanceOnboarding() {
        var state = makeState()
        state.inventory["seaweed_seed"] = 1
        XCTAssertNil(GameRules.feed(&state, itemID: "seaweed_seed", at: start))
        XCTAssertEqual(state.onboarding.step, 0)
        XCTAssertEqual(state.currency, 100)
        XCTAssertEqual(state.memoir.filter { $0.id == "first_feed" }.count, 1)
    }

    func testOnboardingChainFullFlow() {
        var state = makeState()
        state.currency = 1000

        XCTAssertNil(GameRules.purchaseConsumable(&state, itemID: "seaweed_seed", at: start))
        XCTAssertTrue(state.onboarding.boughtFood)
        XCTAssertEqual(state.onboarding.step, 0)
        XCTAssertNil(GameRules.feed(&state, itemID: "seaweed_seed", at: start))
        XCTAssertEqual(state.onboarding.step, 1)
        XCTAssertEqual(state.currency, 1012)

        XCTAssertNil(GameRules.purchaseConsumable(&state, itemID: "soap", at: start))
        XCTAssertTrue(state.onboarding.boughtCleaner)
        XCTAssertNil(GameRules.bath(&state, itemID: "soap", at: start))
        XCTAssertEqual(state.onboarding.step, 2)
        XCTAssertEqual(state.currency, 1021)

        XCTAssertNil(GameRules.purchaseConsumable(&state, itemID: "ball", at: start))
        XCTAssertTrue(state.onboarding.boughtToy)
        XCTAssertNil(GameRules.play(&state, itemID: "ball", at: start))
        XCTAssertEqual(state.onboarding.step, 3)
        XCTAssertEqual(state.currency, 1026)

        XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: start))
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: start)
        XCTAssertEqual(state.onboarding.step, 4)
        XCTAssertEqual(state.currency, 1071)

        let courseStart = start.addingTimeInterval(1800)
        XCTAssertNil(GameRules.startCourse(&state, id: "primary_school", at: courseStart))
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: courseStart)
        XCTAssertEqual(state.onboarding.step, 5)
        XCTAssertEqual(state.currency, 1091)

        let jobStart = courseStart.addingTimeInterval(1800)
        state.stats.energy = 80
        XCTAssertNil(GameRules.startJob(&state, id: "waiter", at: jobStart))
        GameRules.advance(&state, by: 3600, floor: 0, startingAt: jobStart)
        XCTAssertEqual(state.onboarding.step, 6)
        XCTAssertEqual(state.currency, 1211)
        XCTAssertTrue(state.achievements.contains("first_meet"))
        XCTAssertFalse(state.memoir.contains { $0.id.hasPrefix("stage_") && $0.id != "stage_juvenile" })
    }

    func testCompletingPrimarySchoolEarlyDoesNotBlockOnboardingChain() {
        var state = makeState()
        state.currency = 1000

        XCTAssertNil(GameRules.purchaseConsumable(&state, itemID: "seaweed_seed", at: start))
        XCTAssertNil(GameRules.feed(&state, itemID: "seaweed_seed", at: start))
        XCTAssertNil(GameRules.purchaseConsumable(&state, itemID: "soap", at: start))
        XCTAssertNil(GameRules.bath(&state, itemID: "soap", at: start))
        XCTAssertNil(GameRules.purchaseConsumable(&state, itemID: "ball", at: start))
        XCTAssertNil(GameRules.play(&state, itemID: "ball", at: start))
        XCTAssertEqual(state.onboarding.step, 3)

        // 在步骤 4 之前提前完成小学课程
        XCTAssertNil(GameRules.startCourse(&state, id: "primary_school", at: start))
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: start)
        XCTAssertEqual(state.onboarding.step, 3)
        XCTAssertEqual(state.education, .primary)
        XCTAssertEqual(state.completedCourses, ["primary_school"])

        // 完成发传单后级联补记步骤 4、5
        let beforeFlyer = state.currency
        let flyerStart = start.addingTimeInterval(1800)
        XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: flyerStart))
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: flyerStart)
        XCTAssertEqual(state.onboarding.step, 5)
        XCTAssertEqual(state.currency, beforeFlyer + 25 + 20 + 50)

        // 步骤 6：完成餐厅服务员
        state.stats.energy = 80
        let waiterStart = flyerStart.addingTimeInterval(1800)
        XCTAssertNil(GameRules.startJob(&state, id: "waiter", at: waiterStart))
        GameRules.advance(&state, by: 3600, floor: 0, startingAt: waiterStart)
        XCTAssertEqual(state.onboarding.step, 6)
        XCTAssertTrue(state.achievements.contains("first_meet"))
    }

    func testWaiterCompletedEarlyCascadesOnboardingChainToCompletion() {
        var state = makeState()
        state.currency = 1000

        XCTAssertNil(GameRules.purchaseConsumable(&state, itemID: "seaweed_seed", at: start))
        XCTAssertNil(GameRules.feed(&state, itemID: "seaweed_seed", at: start))
        XCTAssertNil(GameRules.purchaseConsumable(&state, itemID: "soap", at: start))
        XCTAssertNil(GameRules.bath(&state, itemID: "soap", at: start))
        XCTAssertNil(GameRules.purchaseConsumable(&state, itemID: "ball", at: start))
        XCTAssertNil(GameRules.play(&state, itemID: "ball", at: start))
        XCTAssertEqual(state.onboarding.step, 3)

        // 提前完成小学课程后，在步骤 4 之前也完成餐厅服务员
        XCTAssertNil(GameRules.startCourse(&state, id: "primary_school", at: start))
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: start)
        state.stats.energy = 80
        let waiterStart = start.addingTimeInterval(1800)
        XCTAssertNil(GameRules.startJob(&state, id: "waiter", at: waiterStart))
        GameRules.advance(&state, by: 3600, floor: 0, startingAt: waiterStart)
        XCTAssertEqual(state.onboarding.step, 3)
        XCTAssertEqual(state.codex.jobs, ["waiter"])

        // 最后补做发传单：一次级联补记步骤 4、5、6
        state.stats.energy = 80
        let before = state
        let flyerStart = waiterStart.addingTimeInterval(3600)
        let log = GameEventLog()
        XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: flyerStart))
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: flyerStart, log: log)
        let now = flyerStart.addingTimeInterval(1800)
        GameRules.recordProgressEvents(before: before, after: state, at: now, log: log)

        XCTAssertEqual(state.onboarding.step, 6)
        XCTAssertEqual(state.currency, before.currency + 25 + 20 + 50 + 50)
        XCTAssertTrue(state.achievements.contains("first_meet"))
        let completedSteps = log.events.compactMap { event -> Int? in
            if case .onboardingStepCompleted(let step, _) = event { return step }
            return nil
        }
        XCTAssertEqual(completedSteps, [4, 5, 6])
    }

    func testMedicineCuresSicknessAndRequiresIdleSick() {
        var state = makeState()
        state.stats.health = 25
        XCTAssertFalse(GameRules.canTakeMedicine(state))
        XCTAssertEqual(GameRules.takeMedicine(&state, at: start), .itemMissing)
        state.inventory["cold_medicine"] = 1
        XCTAssertTrue(GameRules.canTakeMedicine(state))
        XCTAssertNil(GameRules.takeMedicine(&state, at: start))
        XCTAssertNil(state.inventory["cold_medicine"])
        XCTAssertEqual(state.stats.health, 60)
        XCTAssertFalse(GameRules.isSick(state))
        XCTAssertFalse(GameRules.canTakeMedicine(state))
        XCTAssertEqual(GameRules.takeMedicine(&state, at: start), .notSick)

        state.stats.health = 20
        state.inventory["cold_medicine"] = 1
        state.activity = .sleeping
        XCTAssertFalse(GameRules.canTakeMedicine(state))
        XCTAssertEqual(GameRules.takeMedicine(&state, at: start), .conditionNotMet)
    }

    func testHospitalRules() {
        var state = makeState()
        XCTAssertEqual(GameRules.goHospital(&state, at: start), .notSick)
        state.stats.health = 20
        state.currency = 29
        XCTAssertFalse(GameRules.canHospital(state))
        XCTAssertEqual(GameRules.goHospital(&state, at: start), .insufficientShells)
        state.currency = 30
        XCTAssertTrue(GameRules.canHospital(state))
        XCTAssertNil(GameRules.goHospital(&state, at: start))
        XCTAssertEqual(state.currency, 0)
        XCTAssertEqual(state.stats.health, 80)
        XCTAssertFalse(GameRules.isSick(state))

        state.stats.health = 25
        state.currency = 100
        state.activity = .working
        XCTAssertFalse(GameRules.canHospital(state))
        XCTAssertEqual(GameRules.goHospital(&state, at: start), .conditionNotMet)
    }

    func testAidRules() {
        var broke = makeState()
        broke.stats.health = 20
        broke.currency = 19
        XCTAssertTrue(GameRules.canRequestAid(broke))
        XCTAssertNil(GameRules.requestAid(&broke, at: start))
        XCTAssertEqual(broke.stats.health, 60)
        XCTAssertEqual(broke.currency, 19)
        XCTAssertFalse(GameRules.canRequestAid(broke))

        var used = makeState()
        used.stats.health = 20
        used.currency = 10
        used.sicknessAidUsed = true
        XCTAssertFalse(GameRules.canRequestAid(used))
        XCTAssertEqual(GameRules.requestAid(&used, at: start), .conditionNotMet)

        var rich = makeState()
        rich.stats.health = 20
        rich.currency = 20
        XCTAssertFalse(GameRules.canRequestAid(rich))
        XCTAssertEqual(GameRules.requestAid(&rich, at: start), .conditionNotMet)

        XCTAssertEqual(GameRules.requestAid(&rich, at: start), .conditionNotMet)
    }

    func testDailyTaskClaimAndRefreshAcrossDays() {
        let day1 = Date(timeIntervalSince1970: 1_800_000_000) // 2027-01-15 08:00 UTC
        let day2 = day1.addingTimeInterval(24 * 3600)
        var state = GameState(createdAt: day1, petName: "小龟", calendar: TestCalendar.utc)
        XCTAssertEqual(state.daily.date, "2027-01-15")
        XCTAssertEqual(GameRules.dayKey(for: day1, calendar: TestCalendar.utc), "2027-01-15")

        XCTAssertFalse(GameRules.canClaimDailyTask(state, id: "feed_twice"))
        XCTAssertEqual(
            GameRules.claimDailyTask(&state, id: "feed_twice", at: day1, calendar: TestCalendar.utc),
            .taskNotComplete
        )
        XCTAssertEqual(
            GameRules.claimDailyTask(&state, id: "nope", at: day1, calendar: TestCalendar.utc),
            .unknownItem
        )

        state.inventory["seaweed_seed"] = 4
        XCTAssertNil(GameRules.feed(&state, itemID: "seaweed_seed", at: day1, calendar: TestCalendar.utc))
        XCTAssertNil(GameRules.feed(&state, itemID: "seaweed_seed", at: day1, calendar: TestCalendar.utc))
        XCTAssertEqual(state.daily.taskProgress["feed_twice"], 2)
        XCTAssertTrue(GameRules.canClaimDailyTask(state, id: "feed_twice"))

        let beforeClaim = state
        XCTAssertNil(
            GameRules.claimDailyTask(&state, id: "feed_twice", at: day1, calendar: TestCalendar.utc)
        )
        XCTAssertEqual(state.currency, beforeClaim.currency + 10)
        XCTAssertEqual(state.growthXp, beforeClaim.growthXp + 5)
        XCTAssertEqual(state.daily.taskClaimed, ["feed_twice"])
        XCTAssertFalse(GameRules.canClaimDailyTask(state, id: "feed_twice"))
        XCTAssertEqual(
            GameRules.claimDailyTask(&state, id: "feed_twice", at: day1, calendar: TestCalendar.utc),
            .alreadyClaimed
        )
        let log = GameEventLog()
        GameRules.recordProgressEvents(before: beforeClaim, after: state, at: day1, log: log)
        XCTAssertEqual(log.events, [.dailyTaskClaimed(taskID: "feed_twice")])

        state.stats.satiety = 50
        XCTAssertNil(GameRules.feed(&state, itemID: "seaweed_seed", at: day2, calendar: TestCalendar.utc))
        XCTAssertEqual(state.daily.date, "2027-01-16")
        XCTAssertEqual(state.daily.taskProgress["feed_twice"], 1)
        XCTAssertTrue(state.daily.taskClaimed.isEmpty)
        XCTAssertFalse(GameRules.canClaimDailyTask(state, id: "feed_twice"))
    }
}
