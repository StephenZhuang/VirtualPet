import XCTest
@testable import VirtualPet

final class QuestTests: XCTestCase {
    func testCommissionCatalogAndDeterministicDailySelection() {
        XCTAssertEqual(DailyCommissionCatalog.commissions.map(\.id), [
            "part_time", "study_day", "travel_day", "feast_day", "clean_day", "play_day"
        ])
        XCTAssertEqual(DailyCommissionCatalog.commissions.map(\.name), [
            "兼职日", "进修日", "远行日", "饱餐日", "清爽日", "玩耍日"
        ])
        XCTAssertEqual(DailyCommissionCatalog.commissions.map(\.target), [2, 2, 1, 3, 2, 2])
        XCTAssertEqual(DailyCommissionCatalog.commissions.map(\.rewardShells), [30, 25, 40, 15, 15, 15])
        XCTAssertEqual(DailyCommissionCatalog.commissions.map(\.rewardGrowth), [8, 8, 10, 5, 5, 5])
        XCTAssertEqual(DailyCommissionCatalog.commissions.map(\.action), [
            .work, .study, .adventure, .feed, .bath, .play
        ])
        XCTAssertEqual(DailyCommissionCatalog.commission(id: "part_time")?.detail, "完成 2 次打工")
        XCTAssertNil(DailyCommissionCatalog.commission(id: "nope"))

        XCTAssertEqual(WeeklyGoalCatalog.goals.map(\.id), ["weekly_work", "weekly_study", "weekly_adventure"])
        XCTAssertEqual(WeeklyGoalCatalog.goals.map(\.name), ["完成 15 次打工", "完成 10 次学习", "完成 3 次冒险"])
        XCTAssertEqual(WeeklyGoalCatalog.goals.map(\.target), [15, 10, 3])
        XCTAssertEqual(WeeklyGoalCatalog.goals.map(\.rewardShells), [60, 40, 40])
        XCTAssertEqual(WeeklyGoalCatalog.goals.map(\.rewardGrowth), [15, 15, 10])
        XCTAssertEqual(WeeklyGoalCatalog.goals.map(\.action), [.work, .study, .adventure])
        XCTAssertNil(WeeklyGoalCatalog.goal(id: "nope"))

        let base = TideDates.base
        XCTAssertEqual(
            DailyCommissionCatalog.commissionIDs(for: base, calendar: TestCalendar.utc),
            ["study_day", "clean_day"]
        )
        XCTAssertEqual(
            DailyCommissionCatalog.commissionIDs(for: base.addingTimeInterval(-86400), calendar: TestCalendar.utc),
            ["part_time", "feast_day"]
        )
        XCTAssertEqual(
            DailyCommissionCatalog.commissionIDs(for: base.addingTimeInterval(86400), calendar: TestCalendar.utc),
            ["travel_day", "play_day"]
        )
        XCTAssertEqual(
            DailyCommissionCatalog.commissionIDs(for: base.addingTimeInterval(3600), calendar: TestCalendar.utc),
            DailyCommissionCatalog.commissionIDs(for: base, calendar: TestCalendar.utc)
        )
        for offset in 0..<14 {
            let ids = DailyCommissionCatalog.commissionIDs(
                for: base.addingTimeInterval(Double(offset) * 86400), calendar: TestCalendar.utc
            )
            XCTAssertEqual(ids.count, 2)
            XCTAssertNotEqual(ids[0], ids[1])
            XCTAssertTrue(ids.allSatisfy { DailyCommissionCatalog.commission(id: $0) != nil })
        }
    }

    func testDailyRefreshResetsCommissionsAndBackfillsLegacyIDs() {
        let base = TideDates.base
        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        state.daily = DailyState(
            date: "2027-01-15",
            taskProgress: ["work_once": 1],
            taskClaimed: ["feed_twice"],
            repeatableDone: ["reading"],
            commissionIDs: ["study_day", "clean_day"],
            commissionProgress: ["study_day": 1],
            commissionClaimed: ["clean_day"]
        )
        let snapshot = state.daily
        GameRules.refreshDailyIfNeeded(&state, at: base.addingTimeInterval(3600), calendar: TestCalendar.utc)
        XCTAssertEqual(state.daily, snapshot)

        let tomorrow = base.addingTimeInterval(86400)
        GameRules.refreshDailyIfNeeded(&state, at: tomorrow, calendar: TestCalendar.utc)
        XCTAssertEqual(state.daily.date, "2027-01-16")
        XCTAssertEqual(state.daily.commissionIDs, ["travel_day", "play_day"])
        XCTAssertTrue(state.daily.taskProgress.isEmpty)
        XCTAssertTrue(state.daily.taskClaimed.isEmpty)
        XCTAssertTrue(state.daily.repeatableDone.isEmpty)
        XCTAssertTrue(state.daily.commissionProgress.isEmpty)
        XCTAssertTrue(state.daily.commissionClaimed.isEmpty)

        var legacy = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        legacy.daily = DailyState(
            date: "2027-01-15",
            taskProgress: ["feed_twice": 1],
            taskClaimed: ["work_once"],
            repeatableDone: ["reading"]
        )
        XCTAssertTrue(legacy.daily.commissionIDs.isEmpty)
        GameRules.refreshDailyIfNeeded(&legacy, at: base, calendar: TestCalendar.utc)
        XCTAssertEqual(legacy.daily.commissionIDs, ["study_day", "clean_day"])
        XCTAssertEqual(legacy.daily.taskProgress, ["feed_twice": 1])
        XCTAssertEqual(legacy.daily.taskClaimed, ["work_once"])
        XCTAssertEqual(legacy.daily.repeatableDone, ["reading"])
        let backfilled = legacy.daily
        GameRules.refreshDailyIfNeeded(&legacy, at: base, calendar: TestCalendar.utc)
        XCTAssertEqual(legacy.daily, backfilled)

        var unknown = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        unknown.daily = DailyState(
            date: "2027-01-15",
            taskProgress: ["feed_twice": 1],
            commissionIDs: ["study_day", "ghost_day"],
            commissionProgress: ["study_day": 1]
        )
        GameRules.refreshDailyIfNeeded(&unknown, at: base, calendar: TestCalendar.utc)
        XCTAssertEqual(unknown.daily.commissionIDs, ["study_day", "clean_day"])
        XCTAssertEqual(unknown.daily.taskProgress, ["feed_twice": 1])
        XCTAssertEqual(unknown.daily.commissionProgress, ["study_day": 1])

        var duplicated = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        duplicated.daily = DailyState(date: "2027-01-15", commissionIDs: ["study_day", "study_day"])
        GameRules.refreshDailyIfNeeded(&duplicated, at: base, calendar: TestCalendar.utc)
        XCTAssertEqual(duplicated.daily.commissionIDs, ["study_day", "clean_day"])
    }

    func testWeeklyRefreshResetsOnMondayAndKeepsWithinWeek() {
        let base = TideDates.base
        let monday = base.addingTimeInterval(-374400)
        let sundayLate = base.addingTimeInterval(2 * 86400 + 15 * 3600)
        let nextMonday = base.addingTimeInterval(64 * 3600)
        XCTAssertEqual(GameRules.weekKey(for: monday, calendar: TestCalendar.utc), "2027-01-11")
        XCTAssertEqual(GameRules.weekKey(for: sundayLate, calendar: TestCalendar.utc), "2027-01-11")
        XCTAssertEqual(GameRules.weekKey(for: nextMonday, calendar: TestCalendar.utc), "2027-01-18")

        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        XCTAssertEqual(state.weekly, WeeklyState(weekKey: "2027-01-11"))
        state.weekly.progress["weekly_work"] = 3
        state.weekly.claimed = ["weekly_study"]
        GameRules.refreshWeeklyIfNeeded(&state, at: sundayLate, calendar: TestCalendar.utc)
        XCTAssertEqual(state.weekly.progress, ["weekly_work": 3])
        XCTAssertEqual(state.weekly.claimed, ["weekly_study"])
        GameRules.refreshWeeklyIfNeeded(&state, at: nextMonday, calendar: TestCalendar.utc)
        XCTAssertEqual(state.weekly, WeeklyState(weekKey: "2027-01-18"))

        var evaluated = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        evaluated.weekly.progress["weekly_work"] = 2
        GameRules.evaluateProgress(&evaluated, at: nextMonday, calendar: TestCalendar.utc)
        XCTAssertEqual(evaluated.weekly, WeeklyState(weekKey: "2027-01-18"))
    }

    func testCommissionProgressAccumulatesAllActionsAndCaps() {
        let base = TideDates.base
        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        state.daily.commissionIDs = DailyCommissionCatalog.commissions.map(\.id)
        state.inventory = ["seaweed_seed": 10, "soap": 5, "ball": 5]

        for _ in 0..<4 {
            state.stats.satiety = 10
            XCTAssertNil(GameRules.feed(&state, itemID: "seaweed_seed", at: base, calendar: TestCalendar.utc))
        }
        XCTAssertEqual(state.daily.commissionProgress["feast_day"], 3)

        for _ in 0..<3 {
            state.stats.cleanliness = 10
            XCTAssertNil(GameRules.bath(&state, itemID: "soap", at: base, calendar: TestCalendar.utc))
        }
        XCTAssertEqual(state.daily.commissionProgress["clean_day"], 2)

        for _ in 0..<3 {
            state.stats.energy = 80
            XCTAssertNil(GameRules.play(&state, itemID: "ball", at: base, calendar: TestCalendar.utc))
        }
        XCTAssertEqual(state.daily.commissionProgress["play_day"], 2)

        state.stats = PetStats()
        for _ in 0..<2 {
            state.stats.energy = 100
            XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: base, calendar: TestCalendar.utc))
            GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc)
        }
        XCTAssertEqual(state.daily.commissionProgress["part_time"], 2)

        XCTAssertNil(GameRules.startCourse(&state, id: "primary_school", at: base, calendar: TestCalendar.utc))
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc)
        XCTAssertNil(GameRules.startCourse(&state, id: "reading", at: base, calendar: TestCalendar.utc))
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc)
        XCTAssertEqual(state.daily.commissionProgress["study_day"], 2)
        XCTAssertEqual(state.currency, 30)

        state.stats.energy = 80
        XCTAssertNil(GameRules.startAdventure(&state, id: "shoal_walk", at: base, calendar: TestCalendar.utc))
        GameRules.advance(
            &state, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc,
            random: StubRandomSource([10])
        )
        XCTAssertEqual(state.daily.commissionProgress["travel_day"], 1)
        XCTAssertEqual(state.daily.commissionProgress, [
            "part_time": 2, "study_day": 2, "travel_day": 1,
            "feast_day": 3, "clean_day": 2, "play_day": 2
        ])
        for commission in DailyCommissionCatalog.commissions {
            XCTAssertTrue(GameRules.canClaimCommission(state, id: commission.id))
        }
    }

    func testWeeklyProgressAccumulatesAndClaims() {
        let base = TideDates.base
        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        state.currency = 5000
        state.attributes = PetAttributes(intelligence: 24, physique: 12, charm: 12)

        var cursor = base
        for _ in 0..<15 {
            state.stats = PetStats()
            XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: cursor, calendar: TestCalendar.utc))
            GameRules.advance(&state, by: 1800, floor: 0, startingAt: cursor, calendar: TestCalendar.utc)
            cursor = cursor.addingTimeInterval(1800)
        }
        let courseIDs = [
            "primary_school",
            "middle_school", "middle_school",
            "university", "university", "university", "university",
            "reading", "swimming", "music"
        ]
        for id in courseIDs {
            state.stats = PetStats()
            XCTAssertNil(GameRules.startCourse(&state, id: id, at: cursor, calendar: TestCalendar.utc))
            GameRules.advance(&state, by: 1800, floor: 0, startingAt: cursor, calendar: TestCalendar.utc)
            cursor = cursor.addingTimeInterval(1800)
        }
        for _ in 0..<3 {
            state.stats = PetStats()
            XCTAssertNil(GameRules.startAdventure(&state, id: "shoal_walk", at: cursor, calendar: TestCalendar.utc))
            GameRules.advance(
                &state, by: 1800, floor: 0, startingAt: cursor, calendar: TestCalendar.utc,
                random: StubRandomSource([10])
            )
            cursor = cursor.addingTimeInterval(1800)
        }

        XCTAssertEqual(state.weekly.weekKey, "2027-01-11")
        XCTAssertEqual(state.weekly.progress, [
            "weekly_work": 15, "weekly_study": 10, "weekly_adventure": 3
        ])
        XCTAssertEqual(state.daily.date, "2027-01-15")

        let beforeCurrency = state.currency
        let beforeGrowth = state.growthXp
        XCTAssertNil(GameRules.claimWeeklyGoal(&state, id: "weekly_work", at: cursor, calendar: TestCalendar.utc))
        XCTAssertEqual(state.currency, beforeCurrency + 60)
        XCTAssertEqual(state.growthXp, beforeGrowth + 15)
        XCTAssertEqual(state.weekly.claimed, ["weekly_work"])
        XCTAssertFalse(GameRules.canClaimWeeklyGoal(state, id: "weekly_work"))
        XCTAssertEqual(
            GameRules.claimWeeklyGoal(&state, id: "weekly_work", at: cursor, calendar: TestCalendar.utc),
            .alreadyClaimed
        )
        XCTAssertEqual(
            GameRules.claimWeeklyGoal(&state, id: "nope", at: cursor, calendar: TestCalendar.utc),
            .unknownItem
        )
        XCTAssertNil(GameRules.claimWeeklyGoal(&state, id: "weekly_study", at: cursor, calendar: TestCalendar.utc))
        XCTAssertEqual(state.currency, beforeCurrency + 100)
        XCTAssertEqual(state.growthXp, beforeGrowth + 30)
        XCTAssertNil(
            GameRules.claimWeeklyGoal(&state, id: "weekly_adventure", at: cursor, calendar: TestCalendar.utc)
        )
        XCTAssertEqual(state.currency, beforeCurrency + 140)
        XCTAssertEqual(state.growthXp, beforeGrowth + 40)

        var partial = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        partial.weekly.progress["weekly_work"] = 14
        XCTAssertFalse(GameRules.canClaimWeeklyGoal(partial, id: "weekly_work"))
        XCTAssertEqual(
            GameRules.claimWeeklyGoal(&partial, id: "weekly_work", at: base, calendar: TestCalendar.utc),
            .taskNotComplete
        )
    }

    func testCommissionClaimValidationAndEvents() {
        let base = TideDates.base
        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        state.daily = DailyState(
            date: "2027-01-15",
            commissionIDs: ["part_time", "feast_day"],
            commissionProgress: ["part_time": 2]
        )
        XCTAssertEqual(
            GameRules.claimCommission(&state, id: "nope", at: base, calendar: TestCalendar.utc),
            .unknownItem
        )
        XCTAssertEqual(
            GameRules.claimCommission(&state, id: "study_day", at: base, calendar: TestCalendar.utc),
            .unknownItem
        )
        XCTAssertFalse(GameRules.canClaimCommission(state, id: "feast_day"))
        XCTAssertEqual(
            GameRules.claimCommission(&state, id: "feast_day", at: base, calendar: TestCalendar.utc),
            .taskNotComplete
        )
        XCTAssertTrue(GameRules.canClaimCommission(state, id: "part_time"))
        XCTAssertTrue(GameRules.hasClaimableCommission(state))

        let log = GameEventLog()
        let snapshot = state
        XCTAssertNil(GameRules.claimCommission(&state, id: "part_time", at: base, calendar: TestCalendar.utc, log: log))
        XCTAssertEqual(state.currency, 130)
        XCTAssertEqual(state.growthXp, 8)
        XCTAssertEqual(state.daily.commissionClaimed, ["part_time"])
        XCTAssertFalse(GameRules.canClaimCommission(state, id: "part_time"))
        XCTAssertEqual(
            GameRules.claimCommission(&state, id: "part_time", at: base, calendar: TestCalendar.utc),
            .alreadyClaimed
        )
        GameRules.recordProgressEvents(before: snapshot, after: state, at: base, log: log)
        XCTAssertEqual(log.events, [.commissionClaimed(commissionID: "part_time")])
        XCTAssertEqual(GameEvent.commissionClaimed(commissionID: "part_time").toastText, "领取「兼职日」奖励")
        XCTAssertEqual(GameEvent.commissionClaimed(commissionID: "part_time").soundEffect, .claim)
    }

    func testCommissionAndWeeklyRefreshThroughHooksAndEvaluateProgress() {
        let base = TideDates.base
        let jan14 = base.addingTimeInterval(-86400)
        let jan15 = base
        let nextMonday = base.addingTimeInterval(64 * 3600)
        var state = GameState(createdAt: jan14, petName: "小龟", calendar: TestCalendar.utc)
        XCTAssertEqual(state.daily.commissionIDs, ["part_time", "feast_day"])
        XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: jan14, calendar: TestCalendar.utc))
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: jan14, calendar: TestCalendar.utc)
        XCTAssertEqual(state.daily.commissionProgress["part_time"], 1)
        XCTAssertEqual(state.weekly.progress["weekly_work"], 1)
        XCTAssertEqual(state.daily.date, "2027-01-14")

        GameRules.incrementCommissionProgress(&state, action: .work, at: jan15, calendar: TestCalendar.utc)
        XCTAssertEqual(state.daily.date, "2027-01-15")
        XCTAssertEqual(state.daily.commissionIDs, ["study_day", "clean_day"])
        XCTAssertTrue(state.daily.commissionProgress.isEmpty)
        XCTAssertEqual(state.weekly.progress["weekly_work"], 1)

        state.weekly.claimed = ["weekly_study"]
        XCTAssertEqual(
            GameRules.claimWeeklyGoal(&state, id: "weekly_study", at: nextMonday, calendar: TestCalendar.utc),
            .taskNotComplete
        )
        XCTAssertEqual(state.weekly.weekKey, "2027-01-18")
        XCTAssertTrue(state.weekly.claimed.isEmpty)
        XCTAssertTrue(state.weekly.progress.isEmpty)
        GameRules.incrementWeeklyProgress(&state, action: .work, at: nextMonday, calendar: TestCalendar.utc)
        XCTAssertEqual(state.weekly.weekKey, "2027-01-18")
        XCTAssertEqual(state.weekly.progress["weekly_work"], 1)
    }

    func testCommissionAndWeeklyRewardsIgnoreTideAndHomeBonuses() {
        let tideDate = TideDates.date(for: .workShells)
        var state = GameState(createdAt: tideDate, petName: "小龟", calendar: TestCalendar.utc)
        state.homeLevel = 5
        state.daily = DailyState(
            date: GameRules.dayKey(for: tideDate, calendar: TestCalendar.utc),
            commissionIDs: ["part_time"],
            commissionProgress: ["part_time": 2]
        )
        state.weekly = WeeklyState(
            weekKey: GameRules.weekKey(for: tideDate, calendar: TestCalendar.utc),
            progress: ["weekly_work": 15]
        )
        XCTAssertNil(GameRules.claimCommission(&state, id: "part_time", at: tideDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.currency, 130)
        XCTAssertEqual(state.growthXp, 8)
        XCTAssertNil(GameRules.claimWeeklyGoal(&state, id: "weekly_work", at: tideDate, calendar: TestCalendar.utc))
        XCTAssertEqual(state.currency, 190)
        XCTAssertEqual(state.growthXp, 23)
    }

    func testHasClaimableTaskCombinesAllThreeSources() {
        let base = TideDates.base
        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        XCTAssertFalse(GameRules.hasClaimableTask(state))

        state.daily.taskProgress["work_once"] = 1
        XCTAssertTrue(GameRules.hasClaimableTask(state))
        state.daily.taskClaimed = ["work_once"]
        XCTAssertFalse(GameRules.hasClaimableTask(state))

        state.daily.commissionIDs = ["part_time"]
        state.daily.commissionProgress["part_time"] = 2
        XCTAssertTrue(GameRules.hasClaimableCommission(state))
        XCTAssertFalse(GameRules.hasClaimableWeeklyGoal(state))
        XCTAssertTrue(GameRules.hasClaimableTask(state))
        state.daily.commissionClaimed = ["part_time"]
        XCTAssertFalse(GameRules.hasClaimableTask(state))

        state.weekly.progress["weekly_adventure"] = 3
        XCTAssertTrue(GameRules.hasClaimableWeeklyGoal(state))
        XCTAssertTrue(GameRules.hasClaimableTask(state))
        state.weekly.claimed = ["weekly_adventure"]
        XCTAssertFalse(GameRules.hasClaimableTask(state))
    }

    func testWeeklyGoalClaimRecordProgressEvents() {
        let base = TideDates.base
        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        state.weekly.progress["weekly_work"] = 15
        let snapshot = state
        let log = GameEventLog()
        XCTAssertNil(
            GameRules.claimWeeklyGoal(&state, id: "weekly_work", at: base, calendar: TestCalendar.utc, log: log)
        )
        GameRules.recordProgressEvents(before: snapshot, after: state, at: base, log: log)
        XCTAssertEqual(log.events, [.weeklyGoalClaimed(goalID: "weekly_work")])
        XCTAssertEqual(GameEvent.weeklyGoalClaimed(goalID: "weekly_work").toastText, "领取「完成 15 次打工」奖励")
        XCTAssertEqual(GameEvent.weeklyGoalClaimed(goalID: "weekly_work").soundEffect, .claim)
    }

    func testFailedCareActionsDoNotAdvanceCommissionProgress() {
        let base = TideDates.base
        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        state.daily.commissionIDs = ["feast_day", "clean_day", "play_day"]
        state.stats.satiety = 95
        state.inventory = ["seaweed_seed": 1]
        XCTAssertEqual(
            GameRules.feed(&state, itemID: "seaweed_seed", at: base, calendar: TestCalendar.utc),
            .conditionNotMet
        )
        state.stats.satiety = 10
        XCTAssertNil(GameRules.feed(&state, itemID: "seaweed_seed", at: base, calendar: TestCalendar.utc))
        XCTAssertEqual(state.daily.commissionProgress["feast_day"], 1)

        state.stats.cleanliness = 10
        XCTAssertEqual(
            GameRules.bath(&state, itemID: "seaweed_seed", at: base, calendar: TestCalendar.utc),
            .unknownItem
        )
        XCTAssertEqual(
            GameRules.bath(&state, itemID: "soap", at: base, calendar: TestCalendar.utc),
            .itemMissing
        )
        XCTAssertNil(state.daily.commissionProgress["clean_day"])

        state.stats.energy = 5
        XCTAssertEqual(
            GameRules.play(&state, itemID: "ball", at: base, calendar: TestCalendar.utc),
            .conditionNotMet
        )
        XCTAssertNil(state.daily.commissionProgress["play_day"])
        XCTAssertEqual(state.daily.commissionProgress, ["feast_day": 1])
    }

    func testClaimCommissionRefreshesAcrossDay() {
        let base = TideDates.base
        let jan14 = base.addingTimeInterval(-86400)
        var state = GameState(createdAt: jan14, petName: "小龟", calendar: TestCalendar.utc)
        state.daily.commissionProgress["part_time"] = 2
        XCTAssertTrue(GameRules.canClaimCommission(state, id: "part_time"))
        XCTAssertEqual(
            GameRules.claimCommission(&state, id: "part_time", at: base, calendar: TestCalendar.utc),
            .unknownItem
        )
        XCTAssertEqual(state.daily.date, "2027-01-15")
        XCTAssertEqual(state.daily.commissionIDs, ["study_day", "clean_day"])
        XCTAssertTrue(state.daily.commissionProgress.isEmpty)
        XCTAssertTrue(state.daily.commissionClaimed.isEmpty)
        XCTAssertEqual(state.currency, 100)
    }
}
