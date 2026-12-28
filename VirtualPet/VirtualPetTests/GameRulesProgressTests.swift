import XCTest
@testable import VirtualPet

final class GameRulesProgressTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeState() -> GameState {
        GameState(createdAt: start, petName: "小龟")
    }

    // MARK: - 阶段 / 等级

    func testStageAndLevelDerivation() {
        XCTAssertEqual(GrowthStage.forXp(0), .baby)
        XCTAssertEqual(GrowthStage.forXp(199), .baby)
        XCTAssertEqual(GrowthStage.forXp(200), .juvenile)
        XCTAssertEqual(GrowthStage.forXp(799), .juvenile)
        XCTAssertEqual(GrowthStage.forXp(800), .adult)
        XCTAssertEqual(GrowthStage.forXp(1999), .adult)
        XCTAssertEqual(GrowthStage.forXp(2000), .elder)
        XCTAssertEqual(GrowthStage.forXp(4999), .elder)
        XCTAssertEqual(GrowthStage.forXp(5000), .spirit)
        XCTAssertEqual(GameRules.level(forGrowthXp: 0), 1)
        XCTAssertEqual(GameRules.level(forGrowthXp: 99), 1)
        XCTAssertEqual(GameRules.level(forGrowthXp: 100), 2)
        XCTAssertEqual(GameRules.level(forGrowthXp: 899), 9)
        let state = makeState()
        XCTAssertEqual(state.stage, .baby)
        XCTAssertEqual(state.level, 1)
    }

    func testEvaluateProgressIsIdempotentAndUnlocksTitleFromAchievement() {
        var state = makeState()
        state.growthXp = 800
        GameRules.evaluateProgress(&state, at: start)
        XCTAssertEqual(state.stage, .adult)
        XCTAssertTrue(state.achievements.contains("adult_stage"))
        XCTAssertFalse(state.achievements.contains("coming_of_age"))
        XCTAssertTrue(state.unlockedTitles.contains("coming_of_age"))
        XCTAssertEqual(
            state.memoir.filter { $0.id.hasPrefix("stage_") }.map(\.id),
            ["stage_juvenile", "stage_adult"]
        )
        XCTAssertTrue(state.memoir.contains { $0.id == "title_coming_of_age" })
        XCTAssertEqual(state.currency, 100)

        GameRules.evaluateProgress(&state, at: start)
        XCTAssertEqual(state.memoir.filter { $0.id.hasPrefix("stage_") }.count, 2)
        XCTAssertEqual(state.achievements.filter { $0 == "adult_stage" }.count, 1)
        XCTAssertEqual(state.unlockedTitles.filter { $0 == "coming_of_age" }.count, 1)
        XCTAssertEqual(state.currency, 100)
    }

    func testEvaluateProgressBackfillsEarlyCompletedOnboardingSteps() {
        // 卡在 step 4 的旧档：小学课程已提前完成，归一化应补记步骤 5
        var stuck = makeState()
        stuck.onboarding = OnboardingState(step: 4, boughtFood: true, boughtCleaner: true, boughtToy: true)
        stuck.completedCourses = ["primary_school"]
        stuck.education = .primary
        stuck.codex.jobs = ["flyer"]
        GameRules.evaluateProgress(&stuck, at: start)
        XCTAssertEqual(stuck.onboarding.step, 5)
        XCTAssertEqual(stuck.currency, 150)
        XCTAssertFalse(stuck.achievements.contains("first_meet"))

        // 幂等：再次归一化不重复发奖
        GameRules.evaluateProgress(&stuck, at: start)
        XCTAssertEqual(stuck.onboarding.step, 5)
        XCTAssertEqual(stuck.currency, 150)

        // 学历已为小学（completedCourses 为空）且服务员也已提前完成：一次补到 6 并解锁「初次见面」
        var done = makeState()
        done.onboarding = OnboardingState(step: 4, boughtFood: true, boughtCleaner: true, boughtToy: true)
        done.education = .primary
        done.codex.jobs = ["flyer", "waiter"]
        GameRules.evaluateProgress(&done, at: start)
        XCTAssertEqual(done.onboarding.step, 6)
        XCTAssertEqual(done.currency, 200)
        XCTAssertTrue(done.achievements.contains("first_meet"))
    }

    // MARK: - 图鉴

    func testFoodCodexCompletionRewardsOnceAndUnlocksGourmet() {
        var state = makeState()
        state.inventory = Dictionary(uniqueKeysWithValues: ItemCatalog.foods.map { ($0.id, 2) })
        for food in ItemCatalog.foods {
            state.stats.satiety = 20
            XCTAssertNil(GameRules.feed(&state, itemID: food.id, at: start))
        }
        XCTAssertEqual(state.codex.foods.count, 6)
        XCTAssertEqual(Set(state.codex.foods), Set(ItemCatalog.foods.map(\.id)))
        XCTAssertTrue(state.unlockedTitles.contains("gourmet"))
        XCTAssertTrue(state.memoir.contains { $0.id == "title_gourmet" })
        XCTAssertEqual(state.currency, 200)

        GameRules.evaluateProgress(&state, at: start)
        XCTAssertEqual(state.currency, 200)
        XCTAssertEqual(state.unlockedTitles.filter { $0 == "gourmet" }.count, 1)
    }

    func testCodexJobsAdventureMedalsEvaluationRewards() {
        var state = makeState()
        state.currency = 0
        state.codex.jobs = JobCatalog.jobs.map(\.id)
        GameRules.evaluateProgress(&state, at: start)
        XCTAssertEqual(state.currency, 200)
        XCTAssertTrue(state.unlockedTitles.contains("work_emperor"))
        XCTAssertTrue(state.memoir.contains { $0.id == "title_work_emperor" })

        state.codex.locations = AdventureCatalog.locations.map(\.id)
        state.codex.souvenirs = AdventureCatalog.souvenirs.map(\.id)
        GameRules.evaluateProgress(&state, at: start)
        XCTAssertEqual(state.currency, 400)
        XCTAssertTrue(state.unlockedTitles.contains("explorer"))
        XCTAssertTrue(state.achievements.contains("deep_sea_explorer"))
        XCTAssertFalse(state.achievements.contains("first_adventure"))

        state.codex.medals = LeagueCatalog.allMedalIDs
        GameRules.evaluateProgress(&state, at: start)
        XCTAssertEqual(state.currency, 700)
        XCTAssertTrue(state.unlockedTitles.contains("all_round_champion"))
        XCTAssertTrue(state.unlockedTitles.contains("knowledge_king"))
        XCTAssertTrue(state.unlockedTitles.contains("fitness_king"))
        XCTAssertTrue(state.unlockedTitles.contains("talent_star"))
        XCTAssertTrue(state.achievements.contains("first_medal"))
        XCTAssertTrue(state.achievements.contains("all_diamond"))

        GameRules.evaluateProgress(&state, at: start)
        XCTAssertEqual(state.currency, 700)
    }

    // MARK: - 称号

    func testEquipTitleRulesAndCleanup() {
        var state = makeState()
        XCTAssertEqual(GameRules.equipTitle(&state, id: "gourmet"), .titleLocked)
        XCTAssertNil(state.equippedTitle)
        state.unlockedTitles = ["gourmet"]
        XCTAssertNil(GameRules.equipTitle(&state, id: "gourmet"))
        XCTAssertEqual(state.equippedTitle, "gourmet")
        XCTAssertEqual(state.displayTitle, "美食家")
        XCTAssertNil(GameRules.equipTitle(&state, id: nil))
        XCTAssertNil(state.equippedTitle)
        XCTAssertEqual(state.displayTitle, "幼龟")

        state.equippedTitle = "ghost"
        GameRules.evaluateProgress(&state, at: start)
        XCTAssertNil(state.equippedTitle)
    }

    // MARK: - 回忆录

    func testMemoirTextsAndLine() {
        let day1 = Date(timeIntervalSince1970: 1_800_000_000) // 2027-01-15 08:00 UTC
        var state = GameState(createdAt: day1, petName: "小豆", calendar: TestCalendar.utc)
        state.growthXp = 900
        state.homeLevel = 3
        state.generation = 2
        state.lineage = [
            LineageRecord(
                generation: 1, name: "老龟", startedAt: day1, retiredAt: day1, finalStage: .adult, finalLevel: 9
            )
        ]
        XCTAssertEqual(GameRules.memoirText(for: "first_feed", state: state), "首次喂食")
        XCTAssertEqual(GameRules.memoirText(for: "stage_adult", state: state), "成长为成年龟")
        XCTAssertEqual(GameRules.memoirText(for: "title_gourmet", state: state), "获得称号「美食家」")
        XCTAssertEqual(GameRules.memoirText(for: "home_lv3", state: state), "家园升级为贝壳小筑")
        XCTAssertEqual(GameRules.memoirText(for: "league_intelligence_gold", state: state), "知识竞赛晋升金牌")
        XCTAssertEqual(GameRules.memoirText(for: "gen_born_2", state: state), "第 2 代诞生：小豆")
        XCTAssertEqual(GameRules.memoirText(for: "gen_born_1", state: state), "第 1 代诞生：老龟")
        XCTAssertEqual(
            GameRules.memoirText(for: "course_primary_school", state: state),
            "完成小学课程，获得小学学历"
        )
        XCTAssertEqual(GameRules.memoirText(for: "course_art_cultivation", state: state), "完成艺术修养进修")
        let entry = MemoirEntry(id: "first_feed", date: day1.addingTimeInterval(2 * 86400))
        XCTAssertEqual(
            GameRules.memoirLine(for: entry, state: state, calendar: TestCalendar.utc),
            "第 3 天：首次喂食"
        )
    }

    // MARK: - 生蛋传承

    func testBreedRequiresAdultAndUniversity() {
        var state = makeState()
        XCTAssertFalse(GameRules.canBreed(state))
        state.growthXp = 800
        XCTAssertFalse(GameRules.canBreed(state))
        state.education = .middle
        XCTAssertFalse(GameRules.canBreed(state))
        state.education = .university
        XCTAssertTrue(GameRules.canBreed(state))
        state.growthXp = 799
        XCTAssertFalse(GameRules.canBreed(state))
    }

    func testBreedRequiresIdleActivity() {
        var state = makeState()
        state.growthXp = 900
        state.education = .university
        XCTAssertTrue(GameRules.canBreed(state))
        for activity in [ActivityState.working, .studying, .adventuring, .sleeping] {
            state.activity = activity
            XCTAssertFalse(GameRules.canBreed(state))
            XCTAssertEqual(GameRules.breedNextGeneration(&state, name: "小豆", at: start), .requirementNotMet)
            XCTAssertEqual(state.generation, 1)
            XCTAssertEqual(state.petName, "小龟")
        }
        state.activity = .idle
        XCTAssertTrue(GameRules.canBreed(state))
    }

    func testBreedValidationOrderAndNameRules() {
        var state = makeState()
        XCTAssertEqual(GameRules.breedNextGeneration(&state, name: "小豆", at: start), .requirementNotMet)
        state.growthXp = 900
        state.education = .university
        XCTAssertEqual(GameRules.breedNextGeneration(&state, name: "   ", at: start), .invalidName)
        XCTAssertEqual(GameRules.breedNextGeneration(&state, name: " 小龟 ", at: start), .nameDuplicate)
        XCTAssertEqual(state.generation, 1)
        XCTAssertNil(GameRules.validateGenerationName(" 小龟 ", previousName: "小龟"))
        XCTAssertNil(GameRules.validateGenerationName("  ", previousName: "小龟"))
        XCTAssertEqual(GameRules.validateGenerationName(" 小豆 ", previousName: "小龟"), "小豆")
    }

    func testBreedNextGenerationCarriesOverAndResetsProperly() {
        let later = start.addingTimeInterval(3600)
        var state = GameState(createdAt: start, petName: "小龟", calendar: TestCalendar.utc)
        state.growthXp = 900
        state.education = .university
        state.attributes = PetAttributes(intelligence: 45, physique: 38, charm: 12)
        state.stats = PetStats(satiety: 30, cleanliness: 40, mood: 50, energy: 60, health: 20)
        state.counters = GameCounters(feed: 3, bath: 2, play: 1, sleep: 2, work: 5, study: 4, adventure: 2)
        state.completedCourses = ["primary_school", "middle_school", "university"]
        state.sicknessAidUsed = true
        state.currency = 777
        state.inventory = ["soap": 2]
        state.ownedDecorations = ["shell_wind_chime"]
        state.homeLevel = 3
        state.codex.jobs = ["flyer"]
        state.achievements = ["rich_500"]
        state.unlockedTitles = ["gourmet"]
        state.equippedTitle = "gourmet"
        state.onboarding = OnboardingState(step: 3, boughtFood: true, boughtCleaner: true, boughtToy: true)
        state.memoir = [MemoirEntry(id: "first_feed", date: start)]
        state.daily = DailyState(
            date: "2027-01-15",
            taskProgress: ["feed_twice": 1],
            taskClaimed: ["work_once"],
            repeatableDone: ["reading"],
            commissionIDs: DailyCommissionCatalog.commissionIDs(for: start, calendar: TestCalendar.utc),
            commissionProgress: ["study_day": 1]
        )
        state.weekly = WeeklyState(weekKey: "2027-01-11", progress: ["weekly_work": 2])
        state.jobCounts = ["flyer": 3]
        state.courseLessonProgress = ["middle_school": 1]
        state.adventureDropProgress = ["shoal_walk": 1]

        XCTAssertNil(
            GameRules.breedNextGeneration(&state, name: " 小豆 ", at: later, calendar: TestCalendar.utc)
        )
        XCTAssertEqual(state.generation, 2)
        XCTAssertEqual(state.petName, "小豆")
        XCTAssertEqual(state.lineage, [
            LineageRecord(
                generation: 1, name: "小龟", startedAt: start, retiredAt: later,
                finalStage: .adult, finalLevel: 10
            )
        ])
        XCTAssertEqual(state.stats, PetStats())
        XCTAssertEqual(state.attributes, PetAttributes(intelligence: 4, physique: 3, charm: 1))
        XCTAssertEqual(state.education, EducationLevel.none)
        XCTAssertEqual(state.growthXp, 0)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertNil(state.activityID)
        XCTAssertNil(state.activityEndAt)
        XCTAssertEqual(state.counters, GameCounters())
        XCTAssertTrue(state.completedCourses.isEmpty)
        XCTAssertTrue(state.jobCounts.isEmpty)
        XCTAssertTrue(state.courseLessonProgress.isEmpty)
        XCTAssertTrue(state.adventureDropProgress.isEmpty)
        XCTAssertFalse(state.sicknessAidUsed)
        // codex.jobs 保留 flyer：新手链不重置，归一化按历史记录补记步骤 4（贝壳 +20）
        XCTAssertEqual(state.currency, 797)
        XCTAssertEqual(state.inventory, ["soap": 2])
        XCTAssertEqual(state.ownedDecorations, ["shell_wind_chime"])
        XCTAssertEqual(state.homeLevel, 3)
        XCTAssertEqual(state.codex.jobs, ["flyer"])
        XCTAssertTrue(state.achievements.contains("rich_500"))
        XCTAssertTrue(state.achievements.contains("housewarming"))
        XCTAssertTrue(state.achievements.contains("generation_2"))
        XCTAssertEqual(state.unlockedTitles, ["gourmet"])
        XCTAssertEqual(state.equippedTitle, "gourmet")
        XCTAssertEqual(state.onboarding.step, 4)
        XCTAssertTrue(state.onboarding.boughtFood)
        XCTAssertEqual(state.daily.date, "2027-01-15")
        XCTAssertEqual(state.daily.taskProgress, ["feed_twice": 1])
        XCTAssertEqual(state.daily.taskClaimed, ["work_once"])
        XCTAssertEqual(state.daily.repeatableDone, ["reading"])
        XCTAssertEqual(state.daily.commissionIDs, DailyCommissionCatalog.commissionIDs(for: start, calendar: TestCalendar.utc))
        XCTAssertEqual(state.daily.commissionProgress, ["study_day": 1])
        XCTAssertEqual(state.weekly, WeeklyState(weekKey: "2027-01-11", progress: ["weekly_work": 2]))
        XCTAssertEqual(state.createdAt, start)
        XCTAssertEqual(state.memoir.first, MemoirEntry(id: "first_feed", date: start))
        XCTAssertTrue(state.memoir.contains { $0.id == "gen_born_2" })
        XCTAssertFalse(GameRules.canBreed(state))

        state.growthXp = 800
        state.education = .university
        let later2 = later.addingTimeInterval(3600)
        XCTAssertNil(
            GameRules.breedNextGeneration(&state, name: "小圆", at: later2, calendar: TestCalendar.utc)
        )
        XCTAssertEqual(state.generation, 3)
        XCTAssertEqual(state.lineage.count, 2)
        XCTAssertEqual(state.lineage[1], LineageRecord(
            generation: 2, name: "小豆", startedAt: later, retiredAt: later2,
            finalStage: .adult, finalLevel: 9
        ))
        XCTAssertTrue(state.achievements.contains("generation_3"))
        XCTAssertEqual(state.attributes, PetAttributes())
        XCTAssertTrue(state.memoir.contains { $0.id == "gen_born_3" })
        XCTAssertEqual(GameRules.memoirText(for: "gen_born_2", state: state), "第 2 代诞生：小豆")
        XCTAssertEqual(GameRules.memoirText(for: "gen_born_3", state: state), "第 3 代诞生：小圆")
    }

    func testWorkMasterRequiresFortyJobs() {
        var state = makeState()
        state.counters.work = 39
        GameRules.evaluateProgress(&state, at: start)
        XCTAssertFalse(state.achievements.contains("work_master"))
        state.counters.work = 40
        GameRules.evaluateProgress(&state, at: start)
        XCTAssertTrue(state.achievements.contains("work_master"))
    }
}
