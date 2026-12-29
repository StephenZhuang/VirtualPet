import XCTest
@testable import VirtualPet

final class ActivityBatchTests: XCTestCase {
    private let base = TideDates.base
    private let utc = TestCalendar.utc

    private func makeState() -> GameState {
        GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
    }

    private func decodeState(_ json: String) throws -> GameState {
        try JSONDecoder().decode(GameState.self, from: Data(json.utf8))
    }

    // MARK: - 次数上限

    func testMaxJobCountSimulatesEnergyHealthAndHomeDecay() {
        let state = makeState()
        XCTAssertEqual(GameRules.maxJobCount(state, id: "flyer"), 3)
        XCTAssertEqual(GameRules.maxJobCount(state, id: "nope"), 0)
        XCTAssertEqual(GameRules.maxJobCount(state, id: "waiter"), 0)

        var lowEnergy = makeState()
        lowEnergy.stats.energy = 25
        XCTAssertEqual(GameRules.maxJobCount(lowEnergy, id: "flyer"), 1)
        lowEnergy.stats.energy = 24
        XCTAssertEqual(GameRules.maxJobCount(lowEnergy, id: "flyer"), 0)

        var sick = makeState()
        sick.stats.health = 30
        XCTAssertEqual(GameRules.maxJobCount(sick, id: "flyer"), 0)

        var fragile = makeState()
        fragile.stats = PetStats(satiety: 15, cleanliness: 15, mood: 80, energy: 80, health: 32)
        XCTAssertEqual(GameRules.maxJobCount(fragile, id: "flyer"), 1)

        var exact = makeState()
        exact.stats.energy = 78.8
        XCTAssertEqual(GameRules.maxJobCount(exact, id: "flyer"), 2)
        exact.homeLevel = 3
        XCTAssertEqual(GameRules.maxJobCount(exact, id: "flyer"), 3)
    }

    func testMaxAdventureCountSimulatesCostAndRequirements() {
        var state = makeState()
        XCTAssertEqual(GameRules.maxAdventureCount(state, id: "shoal_walk"), 6)
        XCTAssertEqual(GameRules.maxAdventureCount(state, id: "nope"), 0)
        XCTAssertEqual(GameRules.maxAdventureCount(state, id: "coral_reef"), 0)

        state.stats.energy = 10
        XCTAssertEqual(GameRules.maxAdventureCount(state, id: "shoal_walk"), 1)
        state.stats.energy = 9
        XCTAssertEqual(GameRules.maxAdventureCount(state, id: "shoal_walk"), 0)

        var deep = makeState()
        deep.education = .middle
        deep.attributes.intelligence = 20
        XCTAssertEqual(GameRules.maxAdventureCount(deep, id: "deep_sea_treasure"), 7)
    }

    func testMaxCourseCountFollowsLessonChainAndDailyLimits() {
        var state = makeState()
        state.currency = 5000
        XCTAssertEqual(GameRules.maxCourseCount(state, id: "primary_school", at: base, calendar: utc), 1)
        XCTAssertEqual(GameRules.maxCourseCount(state, id: "reading", at: base, calendar: utc), 1)
        XCTAssertEqual(GameRules.maxCourseCount(state, id: "middle_school", at: base, calendar: utc), 0)
        XCTAssertEqual(GameRules.maxCourseCount(state, id: "nope", at: base, calendar: utc), 0)

        var middleReady = makeState()
        middleReady.currency = 5000
        middleReady.education = .primary
        middleReady.attributes.intelligence = 16
        XCTAssertEqual(GameRules.maxCourseCount(middleReady, id: "middle_school", at: base, calendar: utc), 2)
        middleReady.courseLessonProgress["middle_school"] = 1
        XCTAssertEqual(GameRules.maxCourseCount(middleReady, id: "middle_school", at: base, calendar: utc), 1)

        var universityReady = makeState()
        universityReady.currency = 5000
        universityReady.education = .middle
        universityReady.attributes = PetAttributes(intelligence: 32, physique: 12, charm: 12)
        XCTAssertEqual(GameRules.maxCourseCount(universityReady, id: "university", at: base, calendar: utc), 4)
        universityReady.courseLessonProgress["university"] = 2
        XCTAssertEqual(GameRules.maxCourseCount(universityReady, id: "university", at: base, calendar: utc), 2)

        var broke = makeState()
        broke.education = .primary
        broke.attributes.intelligence = 16
        broke.currency = 0
        XCTAssertEqual(GameRules.maxCourseCount(broke, id: "middle_school", at: base, calendar: utc), 0)
        broke.courseLessonProgress["middle_school"] = 1
        XCTAssertEqual(GameRules.maxCourseCount(broke, id: "middle_school", at: base, calendar: utc), 1)

        var repeatDone = makeState()
        repeatDone.currency = 5000
        repeatDone.daily.repeatableDone = ["reading"]
        XCTAssertEqual(GameRules.maxCourseCount(repeatDone, id: "reading", at: base, calendar: utc), 0)

        var maxed = makeState()
        maxed.currency = 5000
        maxed.attributes.intelligence = 100
        XCTAssertEqual(GameRules.maxCourseCount(maxed, id: "reading", at: base, calendar: utc), 0)
    }

    // MARK: - 开始校验与批次字段

    func testStartJobCountValidationAndBatchFields() {
        var state = makeState()
        let initial = state
        XCTAssertEqual(GameRules.startJob(&state, id: "nope", at: base, count: 0, calendar: utc), .unknownItem)
        XCTAssertEqual(GameRules.startJob(&state, id: "waiter", at: base, count: 0, calendar: utc), .requirementNotMet)
        state.stats.energy = 24
        XCTAssertEqual(
            GameRules.startJob(&state, id: "flyer", at: base, count: 0, calendar: utc),
            .insufficientEnergy
        )
        state.stats.energy = 80
        XCTAssertEqual(GameRules.startJob(&state, id: "flyer", at: base, count: 0, calendar: utc), .invalidCount)
        XCTAssertEqual(GameRules.startJob(&state, id: "flyer", at: base, count: 4, calendar: utc), .invalidCount)
        XCTAssertEqual(GameRules.startJob(&state, id: "flyer", at: base, count: -1, calendar: utc), .invalidCount)
        XCTAssertEqual(state, initial)
        XCTAssertEqual(state.activityTotalCount, 0)
        XCTAssertEqual(state.activityRemainingCount, 0)

        XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: base, count: 3, calendar: utc))
        XCTAssertEqual(state.activity, .working)
        XCTAssertEqual(state.activityID, "flyer")
        XCTAssertEqual(state.activityEndAt, base.addingTimeInterval(1800))
        XCTAssertEqual(state.activityTotalCount, 3)
        XCTAssertEqual(state.activityRemainingCount, 2)

        var single = makeState()
        XCTAssertNil(GameRules.startJob(&single, id: "flyer", at: base, calendar: utc))
        XCTAssertEqual(single.activityTotalCount, 1)
        XCTAssertEqual(single.activityRemainingCount, 0)

        var sleeping = makeState()
        sleeping.activity = .sleeping
        XCTAssertEqual(
            GameRules.startJob(&sleeping, id: "nope", at: base, count: 0, calendar: utc),
            .notIdle
        )
        var sick = makeState()
        sick.stats.health = 20
        XCTAssertEqual(
            GameRules.startJob(&sick, id: "nope", at: base, count: 0, calendar: utc),
            .conditionNotMet
        )
    }

    func testStartAdventureCountValidationAndBatchFields() {
        var state = makeState()
        XCTAssertEqual(GameRules.startAdventure(&state, id: "nope", at: base, count: 0, calendar: utc), .unknownItem)
        XCTAssertEqual(
            GameRules.startAdventure(&state, id: "coral_reef", at: base, count: 0, calendar: utc),
            .requirementNotMet
        )
        state.stats.energy = 9
        XCTAssertEqual(
            GameRules.startAdventure(&state, id: "shoal_walk", at: base, count: 0, calendar: utc),
            .insufficientEnergy
        )
        state.stats.energy = 80
        XCTAssertEqual(
            GameRules.startAdventure(&state, id: "shoal_walk", at: base, count: 0, calendar: utc),
            .invalidCount
        )
        XCTAssertEqual(
            GameRules.startAdventure(&state, id: "shoal_walk", at: base, count: 7, calendar: utc),
            .invalidCount
        )
        XCTAssertEqual(
            GameRules.startAdventure(&state, id: "shoal_walk", at: base, count: -1, calendar: utc),
            .invalidCount
        )
        XCTAssertEqual(state.activity, .idle)
        XCTAssertEqual(state.activityTotalCount, 0)
        XCTAssertEqual(state.activityRemainingCount, 0)

        XCTAssertNil(GameRules.startAdventure(&state, id: "shoal_walk", at: base, count: 6, calendar: utc))
        XCTAssertEqual(state.activity, .adventuring)
        XCTAssertEqual(state.activityID, "shoal_walk")
        XCTAssertEqual(state.activityEndAt, base.addingTimeInterval(1800))
        XCTAssertEqual(state.activityTotalCount, 6)
        XCTAssertEqual(state.activityRemainingCount, 5)

        var single = makeState()
        XCTAssertNil(GameRules.startAdventure(&single, id: "shoal_walk", at: base, calendar: utc))
        XCTAssertEqual(single.activityTotalCount, 1)
        XCTAssertEqual(single.activityRemainingCount, 0)

        var sleeping = makeState()
        sleeping.activity = .sleeping
        XCTAssertEqual(
            GameRules.startAdventure(&sleeping, id: "nope", at: base, count: 0, calendar: utc),
            .notIdle
        )
        var sick = makeState()
        sick.stats.health = 20
        XCTAssertEqual(
            GameRules.startAdventure(&sick, id: "nope", at: base, count: 0, calendar: utc),
            .conditionNotMet
        )
    }

    func testStartCourseCountValidationAndNoSideEffectsOnFailure() {
        var state = makeState()
        XCTAssertEqual(GameRules.startCourse(&state, id: "nope", at: base, count: 0, calendar: utc), .unknownItem)
        XCTAssertEqual(
            GameRules.startCourse(&state, id: "middle_school", at: base, count: 0, calendar: utc),
            .requirementNotMet
        )
        state.currency = 99
        XCTAssertEqual(
            GameRules.startCourse(&state, id: "primary_school", at: base, count: 0, calendar: utc),
            .insufficientShells
        )
        state.currency = 100
        XCTAssertEqual(
            GameRules.startCourse(&state, id: "primary_school", at: base, count: 2, calendar: utc),
            .invalidCount
        )
        XCTAssertEqual(state.currency, 100)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertEqual(state.activityTotalCount, 0)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertEqual(GameRules.startCourse(&state, id: "reading", at: base, count: 0, calendar: utc), .invalidCount)
        XCTAssertEqual(GameRules.startCourse(&state, id: "reading", at: base, count: 2, calendar: utc), .invalidCount)
        XCTAssertEqual(state.currency, 100)
        XCTAssertTrue(state.daily.repeatableDone.isEmpty)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertEqual(state.activityTotalCount, 0)
        XCTAssertEqual(state.activityRemainingCount, 0)

        var middle = makeState()
        middle.education = .primary
        middle.attributes.intelligence = 16
        middle.currency = 280
        XCTAssertEqual(
            GameRules.startCourse(&middle, id: "middle_school", at: base, count: 3, calendar: utc),
            .invalidCount
        )
        XCTAssertEqual(middle.currency, 280)
        XCTAssertEqual(middle.activity, .idle)
        XCTAssertEqual(middle.activityTotalCount, 0)
        XCTAssertEqual(middle.activityRemainingCount, 0)
        XCTAssertTrue(middle.courseLessonProgress.isEmpty)
        XCTAssertNil(GameRules.startCourse(&middle, id: "middle_school", at: base, count: 2, calendar: utc))
        XCTAssertEqual(middle.currency, 0)
        XCTAssertEqual(middle.activity, .studying)
        XCTAssertEqual(middle.activityID, "middle_school")
        XCTAssertEqual(middle.activityEndAt, base.addingTimeInterval(1800))
        XCTAssertEqual(middle.activityTotalCount, 2)
        XCTAssertEqual(middle.activityRemainingCount, 1)

        var continuing = makeState()
        continuing.education = .primary
        continuing.attributes.intelligence = 16
        continuing.currency = 0
        continuing.courseLessonProgress["middle_school"] = 1
        XCTAssertEqual(
            GameRules.startCourse(&continuing, id: "middle_school", at: base, count: 2, calendar: utc),
            .invalidCount
        )
        XCTAssertEqual(continuing.courseLessonProgress["middle_school"], 1)
        XCTAssertEqual(continuing.activity, .idle)
        XCTAssertEqual(continuing.activityTotalCount, 0)
        XCTAssertEqual(continuing.activityRemainingCount, 0)
        XCTAssertNil(GameRules.startCourse(&continuing, id: "middle_school", at: base, count: 1, calendar: utc))
        XCTAssertEqual(continuing.currency, 0)
        XCTAssertEqual(continuing.activityTotalCount, 1)
        XCTAssertEqual(continuing.activityRemainingCount, 0)

        var repeatDone = makeState()
        repeatDone.currency = 0
        repeatDone.daily.repeatableDone = ["reading"]
        XCTAssertEqual(
            GameRules.startCourse(&repeatDone, id: "reading", at: base, count: 0, calendar: utc),
            .alreadyStudiedToday
        )

        var sleeping = makeState()
        sleeping.activity = .sleeping
        XCTAssertEqual(
            GameRules.startCourse(&sleeping, id: "nope", at: base, count: 0, calendar: utc),
            .notIdle
        )
        var sick = makeState()
        sick.stats.health = 20
        XCTAssertEqual(
            GameRules.startCourse(&sick, id: "nope", at: base, count: 0, calendar: utc),
            .conditionNotMet
        )
    }

    // MARK: - 批次连续执行

    func testJobBatchRunsConsecutiveUnitsAndSettlesEach() {
        var state = makeState()
        XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: base, count: 3, calendar: utc))
        XCTAssertEqual(state.activityTotalCount, 3)
        XCTAssertEqual(state.activityRemainingCount, 2)

        let log1 = GameEventLog()
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: utc, log: log1)
        XCTAssertEqual(state.activity, .working)
        XCTAssertEqual(state.activityID, "flyer")
        XCTAssertEqual(state.activityEndAt, base.addingTimeInterval(3600))
        XCTAssertEqual(state.activityTotalCount, 3)
        XCTAssertEqual(state.activityRemainingCount, 1)
        XCTAssertEqual(state.currency, 125)
        XCTAssertEqual(state.growthXp, 8)
        XCTAssertEqual(state.counters.work, 1)
        XCTAssertEqual(state.jobCounts["flyer"], 1)
        XCTAssertEqual(state.codex.jobs, ["flyer"])
        XCTAssertTrue(state.memoir.contains { $0.id == "first_work" })
        XCTAssertEqual(state.daily.taskProgress["work_once"], 1)
        XCTAssertEqual(state.weekly.progress["weekly_work"], 1)
        XCTAssertEqual(log1.events, [.jobCompleted(jobID: "flyer", shells: 25, growth: 8)])

        let log2 = GameEventLog()
        GameRules.advance(
            &state, by: 1800, floor: 0, startingAt: base.addingTimeInterval(1800),
            calendar: utc, log: log2
        )
        XCTAssertEqual(state.activity, .working)
        XCTAssertEqual(state.activityEndAt, base.addingTimeInterval(5400))
        XCTAssertEqual(state.activityTotalCount, 3)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertEqual(state.currency, 150)
        XCTAssertEqual(state.growthXp, 16)
        XCTAssertEqual(state.counters.work, 2)
        XCTAssertEqual(state.jobCounts["flyer"], 2)
        XCTAssertEqual(state.stats.satiety, 56, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 57, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 77, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 26, accuracy: 0.0001)
        XCTAssertEqual(state.weekly.progress["weekly_work"], 2)
        XCTAssertEqual(log2.events, [.jobCompleted(jobID: "flyer", shells: 25, growth: 8)])

        let log3 = GameEventLog()
        GameRules.advance(
            &state, by: 1800, floor: 0, startingAt: base.addingTimeInterval(3600),
            calendar: utc, log: log3
        )
        XCTAssertEqual(state.activity, .idle)
        XCTAssertNil(state.activityID)
        XCTAssertNil(state.activityEndAt)
        XCTAssertEqual(state.activityTotalCount, 0)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertEqual(state.currency, 175)
        XCTAssertEqual(state.growthXp, 24)
        XCTAssertEqual(state.counters.work, 3)
        XCTAssertEqual(state.jobCounts["flyer"], 3)
        XCTAssertEqual(state.weekly.progress["weekly_work"], 3)
        XCTAssertEqual(state.stats.satiety, 44, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 45.5, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 75.5, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 0, accuracy: 0.0001)
        XCTAssertEqual(state.stats.health, 100, accuracy: 0.0001)
        XCTAssertEqual(log3.events, [.jobCompleted(jobID: "flyer", shells: 25, growth: 8)])
    }

    func testSingleAdvanceMatchesPerUnitBatchProgress() {
        var batched = makeState()
        XCTAssertNil(GameRules.startJob(&batched, id: "flyer", at: base, count: 3, calendar: utc))
        let bigLog = GameEventLog()
        GameRules.advance(&batched, by: 5400, floor: 0, startingAt: base, calendar: utc, log: bigLog)

        var stepwise = makeState()
        XCTAssertNil(GameRules.startJob(&stepwise, id: "flyer", at: base, count: 3, calendar: utc))
        let stepLog = GameEventLog()
        for index in 0..<3 {
            GameRules.advance(
                &stepwise, by: 1800, floor: 0,
                startingAt: base.addingTimeInterval(Double(index) * 1800),
                calendar: utc, log: stepLog
            )
        }
        XCTAssertEqual(batched, stepwise)
        XCTAssertEqual(bigLog.events, stepLog.events)
        XCTAssertEqual(bigLog.events.count, 3)
        XCTAssertTrue(bigLog.events.allSatisfy {
            if case .jobCompleted = $0 { return true }
            return false
        })
    }

    func testJobBatchStopsWhenHealthDropsToSickAfterUnit() {
        var state = makeState()
        XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: base, count: 3, calendar: utc))
        state.stats = PetStats(satiety: 15, cleanliness: 15, mood: 80, energy: 80, health: 32)
        let log = GameEventLog()
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: utc, log: log)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertNil(state.activityID)
        XCTAssertNil(state.activityEndAt)
        XCTAssertEqual(state.activityTotalCount, 0)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertEqual(state.currency, 125)
        XCTAssertEqual(state.growthXp, 8)
        XCTAssertEqual(state.counters.work, 1)
        XCTAssertEqual(state.jobCounts["flyer"], 1)
        XCTAssertEqual(state.stats.satiety, 3, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 3.5, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 76.5, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 53, accuracy: 0.0001)
        XCTAssertEqual(state.stats.health, 30, accuracy: 0.0001)
        XCTAssertTrue(GameRules.isSick(state))
        XCTAssertEqual(log.events, [.jobCompleted(jobID: "flyer", shells: 25, growth: 8)])
    }

    func testAdventureBatchStopsWhenEnergyInsufficientForNextUnit() {
        var state = makeState()
        XCTAssertNil(GameRules.startAdventure(&state, id: "shoal_walk", at: base, count: 2, calendar: utc))
        state.stats.energy = 10
        let log = GameEventLog()
        GameRules.advance(
            &state, by: 1800, floor: 0, startingAt: base, calendar: utc,
            random: StubRandomSource([10]), log: log
        )
        XCTAssertEqual(state.activity, .idle)
        XCTAssertNil(state.activityID)
        XCTAssertNil(state.activityEndAt)
        XCTAssertEqual(state.activityTotalCount, 0)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertEqual(state.currency, 110)
        XCTAssertEqual(state.growthXp, 5)
        XCTAssertEqual(state.counters.adventure, 1)
        XCTAssertEqual(state.stats.satiety, 73, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 78.5, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 78.5, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 0, accuracy: 0.0001)
        XCTAssertEqual(state.stats.health, 100, accuracy: 0.0001)
        XCTAssertEqual(state.adventureDropProgress["shoal_walk"], 1)
        XCTAssertEqual(log.events, [.adventureCompleted(locationID: "shoal_walk", shells: 10, growth: 5, dropID: "")])
    }

    func testAdventureBatchContinuesAndDropsOnSecondUnit() {
        var state = makeState()
        state.adventureDropProgress["shoal_walk"] = 1
        XCTAssertNil(GameRules.startAdventure(&state, id: "shoal_walk", at: base, count: 2, calendar: utc))
        let random = StubRandomSource([10, 1, 12])

        let log1 = GameEventLog()
        GameRules.advance(
            &state, by: 1800, floor: 0, startingAt: base, calendar: utc, random: random, log: log1
        )
        XCTAssertEqual(state.activity, .adventuring)
        XCTAssertEqual(state.activityID, "shoal_walk")
        XCTAssertEqual(state.activityEndAt, base.addingTimeInterval(3600))
        XCTAssertEqual(state.activityTotalCount, 2)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertEqual(state.currency, 110)
        XCTAssertEqual(state.growthXp, 5)
        XCTAssertEqual(state.counters.adventure, 1)
        XCTAssertEqual(state.inventory["soap"], 1)
        XCTAssertEqual(state.codex.locations, ["shoal_walk"])
        XCTAssertTrue(state.codex.souvenirs.isEmpty)
        XCTAssertNil(state.adventureDropProgress["shoal_walk"])
        XCTAssertEqual(state.stats.satiety, 73, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 78.5, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 78.5, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 68, accuracy: 0.0001)
        XCTAssertEqual(state.stats.health, 100, accuracy: 0.0001)
        XCTAssertEqual(
            log1.events,
            [.adventureCompleted(locationID: "shoal_walk", shells: 10, growth: 5, dropID: "soap")]
        )

        let log2 = GameEventLog()
        GameRules.advance(
            &state, by: 1800, floor: 0, startingAt: base.addingTimeInterval(1800),
            calendar: utc, random: random, log: log2
        )
        XCTAssertEqual(state.activity, .idle)
        XCTAssertNil(state.activityID)
        XCTAssertNil(state.activityEndAt)
        XCTAssertEqual(state.activityTotalCount, 0)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertEqual(state.currency, 122)
        XCTAssertEqual(state.growthXp, 10)
        XCTAssertEqual(state.counters.adventure, 2)
        XCTAssertEqual(state.inventory["soap"], 1)
        XCTAssertEqual(state.adventureDropProgress["shoal_walk"], 1)
        XCTAssertEqual(state.codex.locations, ["shoal_walk"])
        XCTAssertEqual(state.stats.satiety, 66, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 77, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 77, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 56, accuracy: 0.0001)
        XCTAssertEqual(state.stats.health, 100, accuracy: 0.0001)
        XCTAssertEqual(
            log2.events,
            [.adventureCompleted(locationID: "shoal_walk", shells: 12, growth: 5, dropID: "")]
        )
    }

    func testCourseBatchRunsAllLessonsWithSingleTuition() {
        var state = makeState()
        state.education = .primary
        state.attributes.intelligence = 16
        state.currency = 280
        XCTAssertNil(GameRules.startCourse(&state, id: "middle_school", at: base, count: 2, calendar: utc))
        XCTAssertEqual(state.currency, 0)
        XCTAssertEqual(state.activity, .studying)
        XCTAssertEqual(state.activityID, "middle_school")
        XCTAssertEqual(state.activityEndAt, base.addingTimeInterval(1800))
        XCTAssertEqual(state.activityTotalCount, 2)
        XCTAssertEqual(state.activityRemainingCount, 1)

        let log1 = GameEventLog()
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: utc, log: log1)
        XCTAssertEqual(state.activity, .studying)
        XCTAssertEqual(state.activityID, "middle_school")
        XCTAssertEqual(state.activityEndAt, base.addingTimeInterval(3600))
        XCTAssertEqual(state.activityTotalCount, 2)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertEqual(state.courseLessonProgress["middle_school"], 1)
        XCTAssertEqual(state.education, .primary)
        XCTAssertEqual(state.attributes.intelligence, 16)
        XCTAssertTrue(state.completedCourses.isEmpty)
        XCTAssertEqual(state.growthXp, 10)
        XCTAssertEqual(state.counters.study, 1)
        XCTAssertEqual(state.currency, 0)
        XCTAssertEqual(state.daily.taskProgress["study_once"], 1)
        XCTAssertEqual(state.daily.commissionProgress["study_day"], 1)
        XCTAssertEqual(state.weekly.progress["weekly_study"], 1)
        XCTAssertEqual(log1.events, [.courseCompleted(courseID: "middle_school", growth: 10)])

        let log2 = GameEventLog()
        GameRules.advance(
            &state, by: 1800, floor: 0, startingAt: base.addingTimeInterval(1800),
            calendar: utc, log: log2
        )
        XCTAssertEqual(state.activity, .idle)
        XCTAssertNil(state.activityID)
        XCTAssertNil(state.activityEndAt)
        XCTAssertEqual(state.activityTotalCount, 0)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertNil(state.courseLessonProgress["middle_school"])
        XCTAssertEqual(state.education, .middle)
        XCTAssertEqual(state.attributes.intelligence, 28)
        XCTAssertEqual(state.completedCourses, ["middle_school"])
        XCTAssertTrue(state.memoir.contains { $0.id == "course_middle_school" })
        XCTAssertEqual(state.growthXp, 20)
        XCTAssertEqual(state.counters.study, 2)
        XCTAssertEqual(state.currency, 0)
        XCTAssertEqual(state.daily.commissionProgress["study_day"], 2)
        XCTAssertEqual(state.weekly.progress["weekly_study"], 2)
        XCTAssertEqual(state.stats.satiety, 76, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 77, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 77, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 76, accuracy: 0.0001)
        XCTAssertEqual(state.stats.health, 100, accuracy: 0.0001)
        XCTAssertEqual(log2.events, [.courseCompleted(courseID: "middle_school", growth: 10)])
    }

    func testCourseBatchStopsWhenSickAfterLessonAndKeepsProgress() {
        var state = makeState()
        state.education = .primary
        state.attributes.intelligence = 16
        state.currency = 280
        XCTAssertNil(GameRules.startCourse(&state, id: "middle_school", at: base, count: 2, calendar: utc))
        state.stats = PetStats(satiety: 15, cleanliness: 15, mood: 80, energy: 80, health: 32)
        let log = GameEventLog()
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: utc, log: log)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertNil(state.activityID)
        XCTAssertNil(state.activityEndAt)
        XCTAssertEqual(state.activityTotalCount, 0)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertEqual(state.courseLessonProgress["middle_school"], 1)
        XCTAssertEqual(state.education, .primary)
        XCTAssertEqual(state.attributes.intelligence, 16)
        XCTAssertEqual(state.currency, 0)
        XCTAssertEqual(state.growthXp, 10)
        XCTAssertEqual(state.counters.study, 1)
        XCTAssertEqual(state.stats.satiety, 13, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 13.5, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 76.5, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 78, accuracy: 0.0001)
        XCTAssertEqual(state.stats.health, 30, accuracy: 0.0001)
        XCTAssertEqual(log.events, [.courseCompleted(courseID: "middle_school", growth: 10)])
    }

    func testOfflineSettlementAdvancesBatchUnitByUnit() {
        var state = makeState()
        XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: base, count: 3, calendar: utc))
        state.lastUpdatedAt = base
        let log1 = GameEventLog()
        GameRules.settleOffline(&state, at: base.addingTimeInterval(3600), calendar: utc, log: log1)
        XCTAssertEqual(state.activity, .working)
        XCTAssertEqual(state.activityID, "flyer")
        XCTAssertEqual(state.activityEndAt, base.addingTimeInterval(5400))
        XCTAssertEqual(state.activityTotalCount, 3)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertEqual(state.currency, 150)
        XCTAssertEqual(state.growthXp, 16)
        XCTAssertEqual(state.counters.work, 2)
        XCTAssertEqual(state.lastUpdatedAt, base.addingTimeInterval(3600))
        XCTAssertEqual(
            log1.events,
            [
                .jobCompleted(jobID: "flyer", shells: 25, growth: 8),
                .jobCompleted(jobID: "flyer", shells: 25, growth: 8)
            ]
        )

        let log2 = GameEventLog()
        GameRules.settleOffline(&state, at: base.addingTimeInterval(5400), calendar: utc, log: log2)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertNil(state.activityID)
        XCTAssertNil(state.activityEndAt)
        XCTAssertEqual(state.activityTotalCount, 0)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertEqual(state.currency, 175)
        XCTAssertEqual(state.growthXp, 24)
        XCTAssertEqual(state.counters.work, 3)
        XCTAssertEqual(state.stats.satiety, 44, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 45.5, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 75.5, accuracy: 0.0001)
        XCTAssertEqual(state.stats.energy, 0, accuracy: 0.0001)
        XCTAssertEqual(state.lastUpdatedAt, base.addingTimeInterval(5400))
        XCTAssertEqual(log2.events, [.jobCompleted(jobID: "flyer", shells: 25, growth: 8)])

        var partial = makeState()
        XCTAssertNil(GameRules.startJob(&partial, id: "flyer", at: base, count: 3, calendar: utc))
        partial.lastUpdatedAt = base
        let log3 = GameEventLog()
        GameRules.settleOffline(&partial, at: base.addingTimeInterval(1200), calendar: utc, log: log3)
        XCTAssertEqual(partial.activity, .working)
        XCTAssertEqual(partial.activityID, "flyer")
        XCTAssertEqual(partial.activityEndAt, base.addingTimeInterval(1800))
        XCTAssertEqual(partial.activityTotalCount, 3)
        XCTAssertEqual(partial.activityRemainingCount, 2)
        XCTAssertEqual(partial.currency, 100)
        XCTAssertEqual(partial.counters.work, 0)
        XCTAssertEqual(partial.lastUpdatedAt, base.addingTimeInterval(1200))
        XCTAssertTrue(log3.events.isEmpty)
    }

    func testActivityWithoutEndTimeClearsBatchFields() {
        for activity in [ActivityState.working, .studying, .adventuring] {
            var state = makeState()
            state.activity = activity
            state.activityID = "flyer"
            state.activityTotalCount = 3
            state.activityRemainingCount = 2
            GameRules.advance(&state, by: 3600, floor: 0, startingAt: base, calendar: utc)
            XCTAssertEqual(state.activity, .idle)
            XCTAssertNil(state.activityID)
            XCTAssertNil(state.activityEndAt)
            XCTAssertEqual(state.activityTotalCount, 0)
            XCTAssertEqual(state.activityRemainingCount, 0)
        }
    }

    // MARK: - 取消剩余次数

    func testCancelRemainingActivityDisablesOnlyQueuedUnits() {
        var idle = makeState()
        XCTAssertFalse(GameRules.canCancelRemainingActivity(idle))
        let idleLog = GameEventLog()
        XCTAssertEqual(GameRules.cancelRemainingActivity(&idle, log: idleLog), .nothingToCancel)
        XCTAssertTrue(idleLog.events.isEmpty)

        var sleeping = makeState()
        sleeping.activity = .sleeping
        sleeping.activityTotalCount = 2
        sleeping.activityRemainingCount = 1
        XCTAssertFalse(GameRules.canCancelRemainingActivity(sleeping))
        XCTAssertEqual(GameRules.cancelRemainingActivity(&sleeping), .nothingToCancel)
        XCTAssertEqual(sleeping.activityTotalCount, 2)
        XCTAssertEqual(sleeping.activityRemainingCount, 1)

        var state = makeState()
        XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: base, count: 3, calendar: utc))
        let startEndAt = base.addingTimeInterval(1800)
        XCTAssertTrue(GameRules.canCancelRemainingActivity(state))
        let log = GameEventLog()
        XCTAssertNil(GameRules.cancelRemainingActivity(&state, log: log))
        XCTAssertEqual(state.activity, .working)
        XCTAssertEqual(state.activityID, "flyer")
        XCTAssertEqual(state.activityEndAt, startEndAt)
        XCTAssertEqual(state.activityTotalCount, 1)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertEqual(log.events, [.activityRemainingCancelled(title: "发传单", remaining: 2)])
        XCTAssertFalse(GameRules.canCancelRemainingActivity(state))
        XCTAssertEqual(GameRules.cancelRemainingActivity(&state, log: log), .nothingToCancel)
        XCTAssertEqual(log.events.count, 1)

        let doneLog = GameEventLog()
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: utc, log: doneLog)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertNil(state.activityID)
        XCTAssertNil(state.activityEndAt)
        XCTAssertEqual(state.activityTotalCount, 0)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertEqual(state.currency, 125)
        XCTAssertEqual(state.growthXp, 8)
        XCTAssertEqual(state.counters.work, 1)
        XCTAssertEqual(doneLog.events, [.jobCompleted(jobID: "flyer", shells: 25, growth: 8)])
    }

    func testCancelAfterFirstUnitTargetsRemainingAndKeepsCurrentUnit() {
        var state = makeState()
        XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: base, count: 3, calendar: utc))
        let log1 = GameEventLog()
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: utc, log: log1)
        XCTAssertEqual(state.activity, .working)
        XCTAssertEqual(state.activityTotalCount, 3)
        XCTAssertEqual(state.activityRemainingCount, 1)
        XCTAssertEqual(state.activityEndAt, base.addingTimeInterval(3600))

        let cancelLog = GameEventLog()
        XCTAssertNil(GameRules.cancelRemainingActivity(&state, log: cancelLog))
        XCTAssertEqual(state.activity, .working)
        XCTAssertEqual(state.activityEndAt, base.addingTimeInterval(3600))
        XCTAssertEqual(state.activityTotalCount, 2)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertEqual(cancelLog.events, [.activityRemainingCancelled(title: "发传单", remaining: 1)])

        let log3 = GameEventLog()
        GameRules.advance(
            &state, by: 1800, floor: 0, startingAt: base.addingTimeInterval(1800),
            calendar: utc, log: log3
        )
        XCTAssertEqual(state.activity, .idle)
        XCTAssertNil(state.activityID)
        XCTAssertNil(state.activityEndAt)
        XCTAssertEqual(state.activityTotalCount, 0)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertEqual(state.currency, 150)
        XCTAssertEqual(state.growthXp, 16)
        XCTAssertEqual(state.counters.work, 2)
        XCTAssertEqual(log3.events, [.jobCompleted(jobID: "flyer", shells: 25, growth: 8)])
    }

    func testCancelRemainingCoversCourseAdventureAndUnknownTitleFallback() {
        var course = makeState()
        course.education = .middle
        course.attributes = PetAttributes(intelligence: 32, physique: 12, charm: 12)
        course.currency = 1200
        XCTAssertNil(GameRules.startCourse(&course, id: "university", at: base, count: 4, calendar: utc))
        XCTAssertEqual(course.currency, 0)
        XCTAssertEqual(course.activityTotalCount, 4)
        XCTAssertEqual(course.activityRemainingCount, 3)
        let courseLog = GameEventLog()
        XCTAssertNil(GameRules.cancelRemainingActivity(&course, log: courseLog))
        XCTAssertEqual(course.activity, .studying)
        XCTAssertEqual(course.activityID, "university")
        XCTAssertEqual(course.activityEndAt, base.addingTimeInterval(1800))
        XCTAssertEqual(course.activityTotalCount, 1)
        XCTAssertEqual(course.activityRemainingCount, 0)
        XCTAssertEqual(course.currency, 0)
        XCTAssertEqual(courseLog.events, [.activityRemainingCancelled(title: "大学课程", remaining: 3)])

        var adventure = makeState()
        XCTAssertNil(GameRules.startAdventure(&adventure, id: "shoal_walk", at: base, count: 2, calendar: utc))
        let adventureLog = GameEventLog()
        XCTAssertNil(GameRules.cancelRemainingActivity(&adventure, log: adventureLog))
        XCTAssertEqual(adventure.activity, .adventuring)
        XCTAssertEqual(adventure.activityID, "shoal_walk")
        XCTAssertEqual(adventure.activityEndAt, base.addingTimeInterval(1800))
        XCTAssertEqual(adventure.activityTotalCount, 1)
        XCTAssertEqual(adventure.activityRemainingCount, 0)
        XCTAssertEqual(adventureLog.events, [.activityRemainingCancelled(title: "浅滩漫步", remaining: 1)])

        for activity in [ActivityState.working, .studying, .adventuring] {
            var legacy = makeState()
            legacy.activity = activity
            legacy.activityID = "legacy_activity"
            legacy.activityEndAt = base.addingTimeInterval(1800)
            legacy.activityTotalCount = 3
            legacy.activityRemainingCount = 2
            let log = GameEventLog()
            XCTAssertNil(GameRules.cancelRemainingActivity(&legacy, log: log))
            XCTAssertEqual(legacy.activity, activity)
            XCTAssertEqual(legacy.activityID, "legacy_activity")
            XCTAssertEqual(legacy.activityEndAt, base.addingTimeInterval(1800))
            XCTAssertEqual(legacy.activityTotalCount, 1)
            XCTAssertEqual(legacy.activityRemainingCount, 0)
            XCTAssertEqual(log.events, [.activityRemainingCancelled(title: "legacy_activity", remaining: 2)])
        }
    }

    func testCancelledEventToastIsSilent() {
        let event = GameEvent.activityRemainingCancelled(title: "发传单", remaining: 2)
        XCTAssertEqual(event.toastText, "已取消剩余 2 次「发传单」")
        XCTAssertNil(event.soundEffect)
    }

    func testBreedNextGenerationResetsBatchFields() {
        var state = makeState()
        state.growthXp = 900
        state.education = .university
        state.activityTotalCount = 2
        state.activityRemainingCount = 1
        XCTAssertNil(
            GameRules.breedNextGeneration(
                &state, name: "小豆", at: base.addingTimeInterval(3600), calendar: utc
            )
        )
        XCTAssertEqual(state.activityTotalCount, 0)
        XCTAssertEqual(state.activityRemainingCount, 0)
    }

    // MARK: - 存档兼容

    func testDecodeNormalizesBatchFields() throws {
        let missing = try decodeState("{}")
        XCTAssertEqual(missing.activity, .idle)
        XCTAssertEqual(missing.activityTotalCount, 0)
        XCTAssertEqual(missing.activityRemainingCount, 0)

        let idle = try decodeState(#"{"activity":"idle","activityTotalCount":3,"activityRemainingCount":2}"#)
        XCTAssertEqual(idle.activityTotalCount, 0)
        XCTAssertEqual(idle.activityRemainingCount, 0)

        let sleeping = try decodeState(#"{"activity":"sleeping","activityTotalCount":3,"activityRemainingCount":2}"#)
        XCTAssertEqual(sleeping.activityTotalCount, 0)
        XCTAssertEqual(sleeping.activityRemainingCount, 0)

        let legacyWorking = try decodeState(#"{"activity":"working","activityID":"flyer"}"#)
        XCTAssertEqual(legacyWorking.activityTotalCount, 1)
        XCTAssertEqual(legacyWorking.activityRemainingCount, 0)

        let valid = try decodeState(
            #"{"activity":"working","activityID":"flyer","activityTotalCount":4,"activityRemainingCount":2}"#
        )
        XCTAssertEqual(valid.activityTotalCount, 4)
        XCTAssertEqual(valid.activityRemainingCount, 2)

        let clampedRemaining = try decodeState(
            #"{"activity":"studying","activityID":"middle_school","activityTotalCount":3,"activityRemainingCount":9}"#
        )
        XCTAssertEqual(clampedRemaining.activityTotalCount, 3)
        XCTAssertEqual(clampedRemaining.activityRemainingCount, 2)

        let negative = try decodeState(
            #"{"activity":"adventuring","activityID":"shoal_walk","activityTotalCount":-2,"activityRemainingCount":-3}"#
        )
        XCTAssertEqual(negative.activityTotalCount, 1)
        XCTAssertEqual(negative.activityRemainingCount, 0)

        let zeroTotal = try decodeState(
            #"{"activity":"working","activityID":"flyer","activityTotalCount":0,"activityRemainingCount":2}"#
        )
        XCTAssertEqual(zeroTotal.activityTotalCount, 1)
        XCTAssertEqual(zeroTotal.activityRemainingCount, 0)

        let defaultRemaining = try decodeState(
            #"{"activity":"working","activityID":"flyer","activityTotalCount":2}"#
        )
        XCTAssertEqual(defaultRemaining.activityTotalCount, 2)
        XCTAssertEqual(defaultRemaining.activityRemainingCount, 0)
    }

    func testRoundTripPreservesBatchFields() throws {
        var state = makeState()
        XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: base, count: 3, calendar: utc))
        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(GameState.self, from: data)
        XCTAssertEqual(decoded, state)
        XCTAssertEqual(decoded.activityTotalCount, 3)
        XCTAssertEqual(decoded.activityRemainingCount, 2)
    }
}
