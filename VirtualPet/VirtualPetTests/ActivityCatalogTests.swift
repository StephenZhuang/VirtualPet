import XCTest
@testable import VirtualPet

final class ActivityCatalogTests: XCTestCase {
    func testJobCatalogMatchesDataModel() {
        XCTAssertEqual(JobCatalog.jobs.map(\.id), [
            "flyer", "waiter", "librarian", "diving_guide",
            "marine_researcher", "diving_coach", "aquarium_star", "deep_sea_captain"
        ])
        XCTAssertEqual(JobCatalog.jobs.map(\.duration), [
            1800, 1800, 1800, 1800, 1800, 1800, 1800, 1800
        ])
        XCTAssertEqual(JobCatalog.jobs.map(\.rewardShells), [25, 35, 45, 55, 90, 95, 100, 125])
        XCTAssertEqual(JobCatalog.jobs.map(\.rewardGrowth), [8, 8, 9, 8, 11, 12, 12, 11])
        XCTAssertEqual(JobCatalog.jobs.map(\.costEnergy), [25, 20, 15, 15, 15, 12, 12, 10])
        XCTAssertEqual(JobCatalog.jobs.map(\.costSatiety), [10, 10, 8, 8, 6, 5, 4, 4])
        XCTAssertEqual(JobCatalog.jobs.map(\.costCleanliness), [10, 8, 5, 6, 4, 4, 3, 3])
        XCTAssertEqual(JobCatalog.jobs.map(\.costMood), [0, 5, 0, 4, 5, 0, 3, 3])
        XCTAssertEqual(JobCatalog.basicJobs.count, 5)
        XCTAssertEqual(JobCatalog.specialtyJobs.map(\.id), ["diving_coach", "aquarium_star", "deep_sea_captain"])
        XCTAssertEqual(JobCatalog.job(id: "deep_sea_captain")?.requiredIntelligence, 84)
        XCTAssertNil(JobCatalog.job(id: "nope"))
        XCTAssertEqual(CatalogFormat.duration(1800), "30 分钟")
        XCTAssertEqual(CatalogFormat.duration(3600), "1 小时")
        XCTAssertEqual(CatalogFormat.duration(10800), "3 小时")
    }

    func testCourseCatalogMatchesDataModel() {
        XCTAssertEqual(CourseCatalog.courses.map(\.id), [
            "primary_school", "middle_school", "university", "reading", "swimming", "music",
            "marine_studies", "art_cultivation", "sports_science"
        ])
        XCTAssertEqual(CourseCatalog.courses.map(\.tuition), [100, 280, 1200, 20, 20, 25, 2400, 800, 800])
        XCTAssertEqual(CourseCatalog.courses.map(\.duration), [
            1800, 1800, 1800, 1800, 1800, 1800, 1800, 1800, 1800
        ])
        XCTAssertEqual(CourseCatalog.courses.map(\.lessonCount), [1, 2, 4, 1, 1, 1, 4, 4, 4])
        XCTAssertEqual(CourseCatalog.courses.map(\.growth), [10, 10, 10, 5, 5, 5, 20, 20, 20])
        XCTAssertEqual(CourseCatalog.basicCourses.count, 6)
        XCTAssertEqual(CourseCatalog.advancedCourses.count, 3)
        XCTAssertEqual(
            CourseCatalog.courses.filter(\.repeatable).map(\.id),
            ["reading", "swimming", "music"]
        )
        XCTAssertEqual(CourseCatalog.course(id: "reading")?.capAttribute, .intelligence)
        XCTAssertEqual(CourseCatalog.course(id: "swimming")?.capAttribute, .physique)
        XCTAssertEqual(CourseCatalog.course(id: "music")?.capAttribute, .charm)
        XCTAssertEqual(CourseCatalog.course(id: "middle_school")?.requiredIntelligence, 16)
        XCTAssertEqual(CourseCatalog.course(id: "university")?.requiredIntelligence, 32)
        XCTAssertEqual(CourseCatalog.course(id: "university")?.requiredPhysique, 12)
        XCTAssertEqual(CourseCatalog.course(id: "university")?.requiredCharm, 12)
        XCTAssertEqual(CourseCatalog.course(id: "marine_studies")?.requiredIntelligence, 56)
        XCTAssertNil(CourseCatalog.course(id: "primary_school")?.capAttribute)
        XCTAssertEqual(CourseCatalog.course(id: "marine_studies")?.educationAward, .graduate)
        XCTAssertNil(CourseCatalog.course(id: "art_cultivation")?.educationAward)
    }

    func testLeagueCatalogThresholdsRewardsAndMedals() {
        XCTAssertEqual(LeagueEvent.allCases.map(\.name), ["知识竞赛", "体能大赛", "才艺大赛"])
        XCTAssertEqual(LeagueTier.allCases.map(\.threshold), [12, 28, 48, 72, 96])
        XCTAssertEqual(LeagueTier.allCases.map(\.rewardShells), [20, 60, 150, 400, 1000])
        XCTAssertEqual(LeagueTier.allCases.map(\.rewardGrowth), [5, 10, 20, 40, 80])
        XCTAssertEqual(LeagueCatalog.totalMedalCount, 15)
        XCTAssertEqual(LeagueCatalog.allMedalIDs.count, 15)
        XCTAssertEqual(Set(LeagueCatalog.allMedalIDs).count, 15)
        XCTAssertEqual(LeagueCatalog.medalName("physique_gold"), "体能大赛金牌")
        XCTAssertEqual(LeagueCatalog.nextTier(for: .charm, medals: []), .bronze)
        XCTAssertEqual(
            LeagueCatalog.nextTier(for: .charm, medals: ["charm_bronze", "charm_silver"]),
            .gold
        )
        XCTAssertEqual(LeagueCatalog.nextTier(for: .charm, medals: LeagueCatalog.allMedalIDs), nil)
        XCTAssertEqual(
            LeagueCatalog.highestTier(for: .intelligence, medals: ["intelligence_bronze", "intelligence_gold"]),
            .gold
        )
        XCTAssertEqual(
            LeagueCatalog.parseMedal("charm_diamond")?.event, .charm
        )
        XCTAssertEqual(
            LeagueCatalog.parseMedal("charm_diamond")?.tier, .diamond
        )
        XCTAssertNil(LeagueCatalog.parseMedal("bad"))
        XCTAssertEqual(LeagueEvent.intelligence.diamondTitleID, "knowledge_king")
        XCTAssertEqual(LeagueEvent.physique.diamondTitleID, "fitness_king")
        XCTAssertEqual(LeagueEvent.charm.diamondTitleID, "talent_star")
    }

    func testAdventureCatalogMatchesDataModel() {
        XCTAssertEqual(AdventureCatalog.locations.map(\.id), [
            "shoal_walk", "coral_reef", "mangrove_hike", "deep_sea_treasure"
        ])
        XCTAssertEqual(AdventureCatalog.locations.map(\.duration), [1800, 1800, 1800, 1800])
        XCTAssertEqual(AdventureCatalog.locations.map(\.shellRange), [8...15, 10...18, 13...23, 25...38])
        XCTAssertEqual(AdventureCatalog.locations.map(\.rewardGrowth), [5, 5, 6, 6])
        XCTAssertEqual(AdventureCatalog.locations.map(\.costEnergy), [10, 9, 8, 9])
        XCTAssertEqual(AdventureCatalog.locations.map(\.costSatiety), [5, 4, 4, 4])
        XCTAssertEqual(AdventureCatalog.locations.map(\.costCleanliness), [0, 3, 3, 3])
        XCTAssertEqual(AdventureCatalog.locations.map(\.costMood), [0, 0, 2, 2])
        XCTAssertEqual(AdventureCatalog.locations.map(\.dropInterval), [2, 4, 6, 8])
        XCTAssertEqual(AdventureCatalog.locations.map(\.dropIDs), [
            ["seaweed_seed", "soap", "ball"],
            ["small_shrimp", "bubble_bath", "blocks", "coral_fragment"],
            ["fruit_platter", "spa_package", "frisbee", "firefly_specimen"],
            ["seafood_feast", "cold_medicine", "rc_sailboat", "pearl", "deep_sea_shell"]
        ])
        XCTAssertEqual(AdventureCatalog.souvenirs.map(\.id), [
            "coral_fragment", "firefly_specimen", "pearl", "deep_sea_shell"
        ])
        XCTAssertTrue(AdventureCatalog.isSouvenir("pearl"))
        XCTAssertFalse(AdventureCatalog.isSouvenir("ball"))
        XCTAssertEqual(AdventureCatalog.location(id: "coral_reef")?.requiredStage, .juvenile)
        XCTAssertEqual(AdventureCatalog.location(id: "mangrove_hike")?.requiredEducation, .primary)
        XCTAssertEqual(AdventureCatalog.location(id: "deep_sea_treasure")?.requiredIntelligence, 20)
        XCTAssertNil(AdventureCatalog.location(id: "nope"))
    }

    func testHomeCatalogAndTaskCatalog() {
        XCTAssertEqual(HomeCatalog.homes.map(\.level), [1, 2, 3, 4, 5])
        XCTAssertEqual(HomeCatalog.homes.map(\.name), [
            "纸箱小窝", "落叶小屋", "贝壳小筑", "珊瑚别墅", "海洋宫殿"
        ])
        XCTAssertEqual(HomeCatalog.homes.map(\.upgradeCost), [0, 300, 1000, 3000, 15000])
        XCTAssertEqual(HomeCatalog.homes.map(\.imageName), [
            "home_lv1_cardboard", "home_lv2_leaves", "home_lv3_shells",
            "home_lv4_coral", "home_lv5_palace"
        ])
        XCTAssertNil(HomeCatalog.next(after: 5))
        XCTAssertEqual(HomeCatalog.next(after: 1)?.level, 2)
        XCTAssertEqual(HomeCatalog.home(level: 99).level, 5)

        XCTAssertEqual(TaskCatalog.dailyTasks.map(\.id), ["feed_twice", "work_once", "study_once"])
        XCTAssertEqual(TaskCatalog.dailyTasks.map(\.target), [2, 1, 1])
        XCTAssertEqual(TaskCatalog.dailyTasks.map(\.rewardShells), [10, 15, 10])
        XCTAssertEqual(TaskCatalog.dailyTasks.map(\.rewardGrowth), [5, 5, 5])
        XCTAssertEqual(TaskCatalog.onboardingSteps.map(\.step), [1, 2, 3, 4, 5, 6])
        XCTAssertEqual(TaskCatalog.onboardingSteps.map(\.rewardShells), [15, 15, 15, 20, 50, 50])
        XCTAssertEqual(TaskCatalog.onboardingStepCount, 6)
        XCTAssertEqual(TaskCatalog.onboardingStep(step: 4)?.title, "完成 1 次「发传单」")
        XCTAssertNil(TaskCatalog.dailyTask(id: "nope"))
    }

    func testAchievementTitleAndCodexCatalog() {
        XCTAssertEqual(AchievementCatalog.achievements.count, 20)
        XCTAssertEqual(AchievementCatalog.achievement(id: "work_master")?.detail, "累计完成 40 次打工")
        XCTAssertEqual(Set(AchievementCatalog.achievements.map(\.id)).count, 20)
        XCTAssertEqual(TitleCatalog.titles.count, 9)
        XCTAssertEqual(Set(TitleCatalog.titles.map(\.id)).count, 9)
        XCTAssertEqual(CodexSection.allCases.map(\.titleID), [
            "gourmet", "work_emperor", "explorer", "all_round_champion"
        ])
        XCTAssertEqual(CodexSection.allCases.map(\.rewardShells), [100, 200, 200, 300])
        XCTAssertEqual(GameRules.codexEntryIDs(for: .foods).count, 6)
        XCTAssertEqual(GameRules.codexEntryIDs(for: .jobs).count, 8)
        XCTAssertEqual(GameRules.codexEntryIDs(for: .adventure).count, 8)
        XCTAssertEqual(GameRules.codexEntryIDs(for: .medals).count, 15)
    }
}
