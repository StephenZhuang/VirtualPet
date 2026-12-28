import XCTest
@testable import VirtualPet

final class GameRulesActivitiesTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeState() -> GameState {
        GameState(createdAt: start, petName: "小龟")
    }

    // MARK: - 打工

    func testJobStartValidationOrderAndGating() {
        var state = makeState()
        state.activity = .sleeping
        XCTAssertEqual(GameRules.startJob(&state, id: "nope", at: start), .notIdle)
        state.activity = .idle
        state.stats.health = 20
        XCTAssertEqual(GameRules.startJob(&state, id: "nope", at: start), .conditionNotMet)
        XCTAssertFalse(GameRules.canStartJob(state, id: "flyer"))
        state.stats.health = 100
        XCTAssertEqual(GameRules.startJob(&state, id: "nope", at: start), .unknownItem)
        XCTAssertEqual(GameRules.startJob(&state, id: "waiter", at: start), .requirementNotMet)
        state.stats.energy = 24
        XCTAssertFalse(GameRules.canStartJob(state, id: "flyer"))
        XCTAssertEqual(GameRules.startJob(&state, id: "flyer", at: start), .insufficientEnergy)
        state.stats.energy = 25
        XCTAssertTrue(GameRules.canStartJob(state, id: "flyer"))
        XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: start))
        XCTAssertEqual(state.activity, .working)
        XCTAssertEqual(state.activityID, "flyer")
        XCTAssertEqual(state.activityEndAt, start.addingTimeInterval(1800))
        XCTAssertFalse(GameRules.canStartJob(state, id: "flyer"))
        XCTAssertEqual(GameRules.startJob(&state, id: "flyer", at: start), .notIdle)
    }

    func testSpecialtyJobRequirement() {
        var state = makeState()
        state.education = .university
        state.attributes = PetAttributes(intelligence: 10, physique: 40, charm: 40)
        XCTAssertTrue(GameRules.canStartJob(state, id: "diving_coach"))
        XCTAssertTrue(GameRules.canStartJob(state, id: "aquarium_star"))
        XCTAssertFalse(GameRules.canStartJob(state, id: "deep_sea_captain"))
        state.education = .graduate
        state.attributes.intelligence = 83
        XCTAssertFalse(GameRules.canStartJob(state, id: "deep_sea_captain"))
        state.attributes.intelligence = 84
        XCTAssertTrue(GameRules.canStartJob(state, id: "deep_sea_captain"))
    }

    // MARK: - 学习

    func testCourseStartValidationOrderAndTuitionDeduction() {
        var state = makeState()
        state.activity = .adventuring
        XCTAssertEqual(GameRules.startCourse(&state, id: "primary_school", at: start), .notIdle)
        state.activity = .idle
        state.stats.health = 20
        XCTAssertEqual(GameRules.startCourse(&state, id: "nope", at: start), .conditionNotMet)
        state.stats.health = 100
        XCTAssertEqual(GameRules.startCourse(&state, id: "nope", at: start), .unknownItem)
        XCTAssertEqual(GameRules.startCourse(&state, id: "middle_school", at: start), .requirementNotMet)
        state.currency = 99
        XCTAssertFalse(GameRules.canStartCourse(state, id: "primary_school", at: start))
        XCTAssertEqual(GameRules.startCourse(&state, id: "primary_school", at: start), .insufficientShells)
        state.currency = 100
        XCTAssertTrue(GameRules.canStartCourse(state, id: "primary_school", at: start))
        XCTAssertNil(GameRules.startCourse(&state, id: "primary_school", at: start))
        XCTAssertEqual(state.currency, 0)
        XCTAssertEqual(state.activity, .studying)
        XCTAssertEqual(state.activityID, "primary_school")
        XCTAssertEqual(state.activityEndAt, start.addingTimeInterval(1800))
    }

    func testCourseCompletionEffectsAndNonRepeatableGuard() {
        var state = makeState()
        state.currency = 500
        state.activity = .studying
        state.activityID = "primary_school"
        state.activityEndAt = start.addingTimeInterval(1800)
        let log = GameEventLog()
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: start, log: log)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertNil(state.activityID)
        XCTAssertNil(state.activityEndAt)
        XCTAssertEqual(state.education, .primary)
        XCTAssertEqual(state.attributes.intelligence, 8)
        XCTAssertEqual(state.growthXp, 10)
        XCTAssertEqual(state.counters.study, 1)
        XCTAssertEqual(state.completedCourses, ["primary_school"])
        XCTAssertEqual(state.daily.taskProgress["study_once"], 1)
        XCTAssertTrue(state.memoir.contains { $0.id == "course_primary_school" })
        XCTAssertTrue(state.achievements.contains("primary_grad"))
        XCTAssertEqual(log.events, [.courseCompleted(courseID: "primary_school", growth: 10)])
        XCTAssertFalse(GameRules.canStartCourse(state, id: "primary_school", at: start))
        XCTAssertEqual(GameRules.startCourse(&state, id: "primary_school", at: start), .alreadyCompleted)
    }

    func testRepeatableCourseCapsAttributeAtHundred() {
        var study = makeState()
        study.currency = 100
        study.attributes.intelligence = 98
        XCTAssertTrue(GameRules.canStartCourse(study, id: "reading", at: start))
        XCTAssertNil(GameRules.startCourse(&study, id: "reading", at: start))
        XCTAssertEqual(study.currency, 80)
        XCTAssertEqual(study.activityEndAt, start.addingTimeInterval(1800))
        let log = GameEventLog()
        GameRules.advance(&study, by: 1800, floor: 0, startingAt: start, log: log)
        XCTAssertEqual(study.attributes.intelligence, 100)
        XCTAssertEqual(study.growthXp, 5)
        XCTAssertEqual(study.counters.study, 1)
        XCTAssertTrue(study.completedCourses.isEmpty)
        XCTAssertFalse(study.memoir.contains { $0.id.hasPrefix("course_") })
        XCTAssertEqual(log.events, [.courseCompleted(courseID: "reading", growth: 5)])
        XCTAssertFalse(GameRules.canStartCourse(study, id: "reading", at: start))
        XCTAssertEqual(GameRules.startCourse(&study, id: "reading", at: start), .attributeMaxed)
        XCTAssertTrue(GameRules.canStartCourse(study, id: "swimming", at: start))
    }

    func testAdvancedCourseGatingAndGraduateAward() throws {
        let marine = try XCTUnwrap(CourseCatalog.course(id: "marine_studies"))
        var adv = makeState()
        adv.currency = 2400
        adv.education = .university
        adv.attributes.intelligence = 56
        XCTAssertTrue(GameRules.canStartCourse(adv, id: "marine_studies", at: start))
        adv.attributes.intelligence = 55
        XCTAssertFalse(GameRules.canStartCourse(adv, id: "marine_studies", at: start))
        adv.attributes.intelligence = 56
        XCTAssertFalse(GameRules.canStartCourse(adv, id: "art_cultivation", at: start))
        XCTAssertEqual(GameRules.tuitionDue(for: marine, state: adv, at: start), 2400)
        XCTAssertNil(GameRules.startCourse(&adv, id: "marine_studies", at: start))
        XCTAssertEqual(adv.currency, 0)
        XCTAssertEqual(adv.activityEndAt, start.addingTimeInterval(1800))

        for lesson in 1...4 {
            let lessonStart = start.addingTimeInterval(Double(lesson - 1) * 1800)
            let lessonEnd = lessonStart.addingTimeInterval(1800)
            GameRules.advance(&adv, by: 1800, floor: 0, startingAt: lessonStart)
            XCTAssertEqual(adv.growthXp, lesson * 20)
            XCTAssertEqual(adv.counters.study, lesson)
            if lesson < 4 {
                XCTAssertEqual(adv.courseLessonProgress["marine_studies"], lesson)
                XCTAssertEqual(adv.education, .university)
                XCTAssertEqual(adv.attributes.intelligence, 56)
                XCTAssertTrue(adv.completedCourses.isEmpty)
                XCTAssertFalse(adv.memoir.contains { $0.id == "course_marine_studies" })
                XCTAssertEqual(GameRules.tuitionDue(for: marine, state: adv, at: lessonEnd), 0)
                XCTAssertTrue(GameRules.canStartCourse(adv, id: "marine_studies", at: lessonEnd))
                XCTAssertNil(GameRules.startCourse(&adv, id: "marine_studies", at: lessonEnd))
                XCTAssertEqual(adv.currency, 0)
            } else {
                XCTAssertNil(adv.courseLessonProgress["marine_studies"])
                XCTAssertEqual(adv.education, .graduate)
                XCTAssertEqual(adv.attributes.intelligence, 76)
                XCTAssertEqual(adv.completedCourses, ["marine_studies"])
                XCTAssertTrue(adv.memoir.contains { $0.id == "course_marine_studies" })
                XCTAssertTrue(adv.achievements.contains("graduate_grad"))
                XCTAssertTrue(adv.unlockedTitles.contains("path_of_learning"))
            }
        }
    }

    // MARK: - 联赛

    func testLeagueSequentialPromotionAndRewards() {
        var state = makeState()
        state.attributes.intelligence = 12
        XCTAssertTrue(GameRules.canChallengeLeague(state, event: .intelligence))
        XCTAssertNil(GameRules.challengeLeague(&state, event: .intelligence, at: start))
        XCTAssertEqual(state.codex.medals, ["intelligence_bronze"])
        XCTAssertEqual(state.currency, 120)
        XCTAssertEqual(state.growthXp, 5)
        XCTAssertTrue(state.memoir.contains { $0.id == "league_intelligence_bronze" })
        XCTAssertTrue(state.achievements.contains("first_medal"))
        XCTAssertNil(state.equippedTitle)
        XCTAssertEqual(state.displayTitle, "幼龟")

        XCTAssertFalse(GameRules.canChallengeLeague(state, event: .intelligence))
        XCTAssertEqual(GameRules.challengeLeague(&state, event: .intelligence, at: start), .requirementNotMet)
        XCTAssertEqual(GameRules.challengeLeague(&state, event: .physique, at: start), .requirementNotMet)

        state.attributes.intelligence = 28
        XCTAssertNil(GameRules.challengeLeague(&state, event: .intelligence, at: start))
        XCTAssertEqual(state.codex.medals, ["intelligence_bronze", "intelligence_silver"])
        XCTAssertEqual(state.growthXp, 15)
        XCTAssertEqual(state.currency, 180)
    }

    func testLeagueDiamondTitleAndAllRoundChampion() {
        var state = makeState()
        state.currency = 0
        state.attributes = PetAttributes(intelligence: 96, physique: 96, charm: 96)
        state.codex.medals = [
            "intelligence_bronze", "intelligence_silver", "intelligence_gold", "intelligence_platinum",
            "physique_bronze", "physique_silver", "physique_gold", "physique_platinum",
            "charm_bronze", "charm_silver", "charm_gold", "charm_platinum"
        ]
        XCTAssertNil(GameRules.challengeLeague(&state, event: .intelligence, at: start))
        XCTAssertTrue(state.unlockedTitles.contains("knowledge_king"))
        XCTAssertTrue(state.memoir.contains { $0.id == "title_knowledge_king" })
        XCTAssertEqual(state.currency, 1000)

        XCTAssertNil(GameRules.challengeLeague(&state, event: .physique, at: start))
        XCTAssertTrue(state.unlockedTitles.contains("fitness_king"))

        XCTAssertNil(GameRules.challengeLeague(&state, event: .charm, at: start))
        XCTAssertTrue(state.achievements.contains("all_diamond"))
        XCTAssertTrue(state.unlockedTitles.contains("all_round_champion"))
        XCTAssertTrue(state.unlockedTitles.contains("talent_star"))
        XCTAssertEqual(state.currency, 3300)

        XCTAssertFalse(GameRules.canChallengeLeague(state, event: .intelligence))
        XCTAssertEqual(GameRules.challengeLeague(&state, event: .intelligence, at: start), .conditionNotMet)
    }

    func testLeagueBlockedWhenBusyOrSick() {
        var state = makeState()
        state.attributes.intelligence = 96
        state.activity = .sleeping
        XCTAssertFalse(GameRules.canChallengeLeague(state, event: .intelligence))
        XCTAssertEqual(GameRules.challengeLeague(&state, event: .intelligence, at: start), .notIdle)
        state.activity = .idle
        state.stats.health = 25
        XCTAssertEqual(GameRules.challengeLeague(&state, event: .intelligence, at: start), .conditionNotMet)
    }

    // MARK: - 冒险

    func testAdventureStartValidationOrder() {
        var state = makeState()
        state.activity = .studying
        XCTAssertEqual(GameRules.startAdventure(&state, id: "nope", at: start), .notIdle)
        state.activity = .idle
        state.stats.health = 20
        XCTAssertEqual(GameRules.startAdventure(&state, id: "nope", at: start), .conditionNotMet)
        state.stats.health = 100
        XCTAssertEqual(GameRules.startAdventure(&state, id: "nope", at: start), .unknownItem)
        XCTAssertEqual(GameRules.startAdventure(&state, id: "coral_reef", at: start), .requirementNotMet)
        XCTAssertEqual(GameRules.startAdventure(&state, id: "mangrove_hike", at: start), .requirementNotMet)
        XCTAssertEqual(GameRules.startAdventure(&state, id: "deep_sea_treasure", at: start), .requirementNotMet)
        state.stats.energy = 9
        XCTAssertFalse(GameRules.canStartAdventure(state, id: "shoal_walk"))
        XCTAssertEqual(GameRules.startAdventure(&state, id: "shoal_walk", at: start), .insufficientEnergy)
        state.stats.energy = 10
        XCTAssertTrue(GameRules.canStartAdventure(state, id: "shoal_walk"))
        XCTAssertNil(GameRules.startAdventure(&state, id: "shoal_walk", at: start))
        XCTAssertEqual(state.activity, .adventuring)
        XCTAssertEqual(state.activityID, "shoal_walk")
        XCTAssertEqual(state.activityEndAt, start.addingTimeInterval(1800))
    }

    func testAdventureGatingByRequirements() {
        var state = makeState()
        state.growthXp = 200
        XCTAssertTrue(GameRules.canStartAdventure(state, id: "coral_reef"))
        state.education = .primary
        state.attributes.physique = 8
        XCTAssertTrue(GameRules.canStartAdventure(state, id: "mangrove_hike"))
        state.education = .middle
        state.attributes.intelligence = 20
        XCTAssertTrue(GameRules.canStartAdventure(state, id: "deep_sea_treasure"))
    }

    func testAdventureCompletionWithDeterministicDrop() {
        var state = makeState()
        state.activity = .adventuring
        state.activityID = "shoal_walk"
        state.activityEndAt = start.addingTimeInterval(1800)
        let random = StubRandomSource([10])
        let log = GameEventLog()
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: start, random: random, log: log)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertEqual(state.currency, 110)
        XCTAssertEqual(state.growthXp, 5)
        XCTAssertEqual(state.stats.energy, 68, accuracy: 0.0001)
        XCTAssertEqual(state.stats.satiety, 73, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 78.5, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 78.5, accuracy: 0.0001)
        XCTAssertTrue(state.inventory.isEmpty)
        XCTAssertEqual(state.adventureDropProgress, ["shoal_walk": 1])
        XCTAssertEqual(state.codex.locations, ["shoal_walk"])
        XCTAssertEqual(state.counters.adventure, 1)
        XCTAssertNil(state.daily.taskProgress["work_once"])
        XCTAssertTrue(state.memoir.contains { $0.id == "first_adventure" })
        XCTAssertTrue(state.achievements.contains("first_adventure"))
        XCTAssertEqual(log.events, [
            .adventureCompleted(locationID: "shoal_walk", shells: 10, growth: 5, dropID: "")
        ])
    }

    func testAdventureDropEveryIntervalAndClearsCounter() {
        var state = makeState()
        state.adventureDropProgress["shoal_walk"] = 1
        state.activity = .adventuring
        state.activityID = "shoal_walk"
        state.activityEndAt = start.addingTimeInterval(1800)
        let random = StubRandomSource([10, 0])
        let log = GameEventLog()
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: start, random: random, log: log)
        XCTAssertEqual(state.currency, 110)
        XCTAssertEqual(state.inventory, ["seaweed_seed": 1])
        XCTAssertNil(state.adventureDropProgress["shoal_walk"])
        XCTAssertEqual(log.events, [
            .adventureCompleted(locationID: "shoal_walk", shells: 10, growth: 5, dropID: "seaweed_seed")
        ])
    }

    func testAdventureSouvenirDropAndHomeBonuses() {
        var state = makeState()
        state.homeLevel = 5
        state.growthXp = 200
        state.adventureDropProgress["coral_reef"] = 3
        state.activity = .adventuring
        state.activityID = "coral_reef"
        state.activityEndAt = start.addingTimeInterval(1800)
        let random = StubRandomSource([50, 3])
        let log = GameEventLog()
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: start, random: random, log: log)
        XCTAssertEqual(state.currency, 120)
        XCTAssertEqual(state.growthXp, 206)
        XCTAssertEqual(state.stats.energy, 69.2, accuracy: 0.0001)
        XCTAssertEqual(state.stats.satiety, 74.2, accuracy: 0.0001)
        XCTAssertEqual(state.stats.cleanliness, 75.65, accuracy: 0.0001)
        XCTAssertEqual(state.stats.mood, 78.65, accuracy: 0.0001)
        XCTAssertNil(state.adventureDropProgress["coral_reef"])
        XCTAssertEqual(state.codex.locations, ["coral_reef"])
        XCTAssertEqual(state.codex.souvenirs, ["coral_fragment"])
        XCTAssertTrue(state.inventory.isEmpty)
        XCTAssertEqual(log.events, [
            .adventureCompleted(locationID: "coral_reef", shells: 20, growth: 6, dropID: "coral_fragment")
        ])
    }

    // MARK: - 家园

    func testHomeUpgradeFlowCostsMemoirsAndMaxLevel() {
        var state = makeState()
        state.currency = 299
        XCTAssertFalse(GameRules.canUpgradeHome(state))
        XCTAssertEqual(GameRules.upgradeHome(&state, at: start), .insufficientShells)
        state.currency = 300
        XCTAssertTrue(GameRules.canUpgradeHome(state))
        XCTAssertNil(GameRules.upgradeHome(&state, at: start))
        XCTAssertEqual(state.homeLevel, 2)
        XCTAssertEqual(state.currency, 0)
        XCTAssertTrue(state.memoir.contains { $0.id == "home_lv2" })
        XCTAssertTrue(state.achievements.contains("housewarming"))

        state.currency = 1000
        XCTAssertNil(GameRules.upgradeHome(&state, at: start))
        XCTAssertEqual(state.homeLevel, 3)
        XCTAssertEqual(state.currency, 0)
        state.currency = 3000
        XCTAssertNil(GameRules.upgradeHome(&state, at: start))
        XCTAssertEqual(state.homeLevel, 4)
        XCTAssertEqual(state.currency, 0)
        state.currency = 14999
        XCTAssertFalse(GameRules.canUpgradeHome(state))
        XCTAssertEqual(GameRules.upgradeHome(&state, at: start), .insufficientShells)
        XCTAssertEqual(state.homeLevel, 4)
        state.currency = 15000
        XCTAssertTrue(GameRules.canUpgradeHome(state))
        XCTAssertNil(GameRules.upgradeHome(&state, at: start))
        XCTAssertEqual(state.homeLevel, 5)
        XCTAssertEqual(state.currency, 0)
        XCTAssertTrue(state.achievements.contains("palace"))
        XCTAssertEqual(
            state.memoir.filter { $0.id.hasPrefix("home_lv") }.map(\.id),
            ["home_lv2", "home_lv3", "home_lv4", "home_lv5"]
        )
        XCTAssertFalse(GameRules.canUpgradeHome(state))
        XCTAssertEqual(GameRules.upgradeHome(&state, at: start), .maxLevel)

        var busy = makeState()
        busy.currency = 300
        busy.activity = .sleeping
        busy.stats.health = 20
        XCTAssertTrue(GameRules.canUpgradeHome(busy))
        XCTAssertNil(GameRules.upgradeHome(&busy, at: start))
        XCTAssertEqual(busy.homeLevel, 2)
    }

    // MARK: - 日常任务

    func testHasClaimableDailyTaskReflectsCompletionClaimsAndDailyRefresh() {
        var state = GameState(createdAt: start, petName: "小龟", calendar: TestCalendar.utc)
        XCTAssertFalse(GameRules.hasClaimableDailyTask(state))

        state.daily.taskProgress["feed_twice"] = 1
        XCTAssertFalse(GameRules.hasClaimableDailyTask(state))

        state.daily.taskProgress["feed_twice"] = 2
        XCTAssertTrue(GameRules.hasClaimableDailyTask(state))

        state.daily.taskClaimed = ["feed_twice"]
        XCTAssertFalse(GameRules.hasClaimableDailyTask(state))

        state.daily.taskProgress["work_once"] = 1
        state.daily.taskProgress["study_once"] = 1
        XCTAssertTrue(GameRules.hasClaimableDailyTask(state))

        state.daily.taskClaimed.append("study_once")
        XCTAssertTrue(GameRules.hasClaimableDailyTask(state))

        state.daily.taskClaimed.append("work_once")
        XCTAssertFalse(GameRules.hasClaimableDailyTask(state))

        state.daily.taskProgress["feed_twice"] = 2
        state.daily.taskClaimed = []
        XCTAssertTrue(GameRules.hasClaimableDailyTask(state))
        GameRules.refreshDailyIfNeeded(
            &state, at: start.addingTimeInterval(24 * 3600), calendar: TestCalendar.utc
        )
        XCTAssertFalse(GameRules.hasClaimableDailyTask(state))
    }
}
