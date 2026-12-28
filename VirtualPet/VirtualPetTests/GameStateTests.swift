import XCTest
@testable import VirtualPet

final class GameStateTests: XCTestCase {
    func testInitialStateDefaults() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let state = GameState(createdAt: now, petName: "小龟")
        XCTAssertEqual(state.schemaVersion, 1)
        XCTAssertEqual(state.petName, "小龟")
        XCTAssertEqual(state.createdAt, now)
        XCTAssertEqual(state.lastUpdatedAt, now)
        XCTAssertEqual(state.stats, PetStats())
        XCTAssertEqual(state.stats.satiety, 80)
        XCTAssertEqual(state.stats.cleanliness, 80)
        XCTAssertEqual(state.stats.mood, 80)
        XCTAssertEqual(state.stats.energy, 80)
        XCTAssertEqual(state.stats.health, 100)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertNil(state.activityID)
        XCTAssertNil(state.activityEndAt)
        XCTAssertEqual(state.currency, 100)
        XCTAssertTrue(state.inventory.isEmpty)
        XCTAssertTrue(state.ownedDecorations.isEmpty)
        XCTAssertEqual(state.growthXp, 0)
        XCTAssertEqual(state.daily.date, GameRules.dayKey(for: now))
        XCTAssertEqual(state.daily.taskProgress, [:])
        XCTAssertEqual(state.daily.taskClaimed, [])
        XCTAssertEqual(state.daily.repeatableDone, [])
        XCTAssertEqual(state.daily.commissionIDs, DailyCommissionCatalog.commissionIDs(for: now))
        XCTAssertEqual(state.daily.commissionIDs.count, 2)
        XCTAssertEqual(state.daily.commissionProgress, [:])
        XCTAssertEqual(state.daily.commissionClaimed, [])
        XCTAssertEqual(state.weekly, WeeklyState(weekKey: GameRules.weekKey(for: now)))
        XCTAssertTrue(state.jobCounts.isEmpty)
        XCTAssertTrue(state.courseLessonProgress.isEmpty)
        XCTAssertTrue(state.adventureDropProgress.isEmpty)
    }

    func testDecodeFillsMissingFieldsAndClampsOutOfRangeValues() throws {
        let json = """
        {
          "schemaVersion": 1,
          "createdAt": 0,
          "lastUpdatedAt": 0,
          "petName": "阿龟",
          "stats": { "satiety": 150, "cleanliness": -20 },
          "currency": -5,
          "inventory": { "seaweed": 2, "soap": 0 },
          "growthXp": -3
        }
        """.data(using: .utf8)!
        let state = try JSONDecoder().decode(GameState.self, from: json)
        XCTAssertEqual(state.petName, "阿龟")
        XCTAssertEqual(state.stats.satiety, 100)
        XCTAssertEqual(state.stats.cleanliness, 0)
        XCTAssertEqual(state.stats.mood, 80)
        XCTAssertEqual(state.stats.energy, 80)
        XCTAssertEqual(state.stats.health, 100)
        XCTAssertEqual(state.currency, 0)
        XCTAssertEqual(state.inventory, ["seaweed": 2])
        XCTAssertEqual(state.ownedDecorations, [])
        XCTAssertEqual(state.growthXp, 0)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertTrue(state.daily.commissionIDs.isEmpty)
        XCTAssertTrue(state.daily.repeatableDone.isEmpty)
        XCTAssertTrue(state.daily.commissionProgress.isEmpty)
        XCTAssertTrue(state.daily.commissionClaimed.isEmpty)
        XCTAssertEqual(state.weekly, WeeklyState())
        XCTAssertTrue(state.jobCounts.isEmpty)
        XCTAssertTrue(state.courseLessonProgress.isEmpty)
        XCTAssertTrue(state.adventureDropProgress.isEmpty)
    }

    func testCodableRoundTrip() throws {
        var state = GameState(createdAt: Date(timeIntervalSince1970: 100), petName: "团团")
        state.stats.mood = 42
        state.inventory["ball"] = 3
        state.ownedDecorations = ["shell_wind_chime"]
        state.growthXp = 12
        state.daily.repeatableDone = ["reading"]
        state.daily.commissionProgress["part_time"] = 1
        state.daily.commissionClaimed = ["part_time"]
        state.weekly = WeeklyState(
            weekKey: "2027-01-11", progress: ["weekly_work": 2], claimed: ["weekly_study"]
        )
        state.jobCounts = ["flyer": 7]
        state.courseLessonProgress = ["middle_school": 1]
        state.adventureDropProgress = ["shoal_walk": 1]
        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(GameState.self, from: data)
        XCTAssertEqual(decoded, state)
    }

    func testDecodeLegacyDailyAndJobCountsFiltersInvalidEntries() throws {
        let json = """
        {
          "schemaVersion": 1,
          "createdAt": 0,
          "lastUpdatedAt": 0,
          "petName": "阿龟",
          "daily": {
            "date": "2027-01-15",
            "taskProgress": { "feed_twice": 1 },
            "taskClaimed": ["work_once"],
            "repeatableDone": ["reading"]
          },
          "jobCounts": { "flyer": 3, "waiter": 0, "librarian": -2 },
          "courseLessonProgress": { "middle_school": 1, "university": 0, "marine_studies": -2 },
          "adventureDropProgress": { "shoal_walk": 1, "coral_reef": 0, "mangrove_hike": -3 }
        }
        """.data(using: .utf8)!
        let state = try JSONDecoder().decode(GameState.self, from: json)
        XCTAssertEqual(state.daily.date, "2027-01-15")
        XCTAssertEqual(state.daily.taskProgress, ["feed_twice": 1])
        XCTAssertEqual(state.daily.taskClaimed, ["work_once"])
        XCTAssertEqual(state.daily.repeatableDone, ["reading"])
        XCTAssertTrue(state.daily.commissionIDs.isEmpty)
        XCTAssertTrue(state.daily.commissionProgress.isEmpty)
        XCTAssertTrue(state.daily.commissionClaimed.isEmpty)
        XCTAssertEqual(state.jobCounts, ["flyer": 3])
        XCTAssertEqual(state.courseLessonProgress, ["middle_school": 1])
        XCTAssertEqual(state.adventureDropProgress, ["shoal_walk": 1])
    }

    func testDecodePreservesUniversityEducationAndAllowsAttributeBackfill() throws {
        let json = """
        {
          "schemaVersion": 1,
          "createdAt": 0,
          "lastUpdatedAt": 0,
          "petName": "阿龟",
          "education": "university",
          "completedCourses": ["primary_school", "middle_school", "university"],
          "attributes": { "intelligence": 10, "physique": 10, "charm": 10 },
          "currency": 5000
        }
        """.data(using: .utf8)!
        var state = try JSONDecoder().decode(GameState.self, from: json)
        XCTAssertEqual(state.education, .university)
        XCTAssertEqual(state.completedCourses, ["primary_school", "middle_school", "university"])
        let at = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertFalse(GameRules.canStartCourse(state, id: "marine_studies", at: at))
        state.attributes.intelligence = 56
        XCTAssertTrue(GameRules.canStartCourse(state, id: "marine_studies", at: at))
    }
}
