import XCTest
@testable import VirtualPet

final class CoursePacingTests: XCTestCase {
    func testTuitionDiscountAppliesToAllCoursesAndRoundsDown() {
        let discountDate = TideDates.date(for: .tuition)
        XCTAssertEqual(TodayTide.tide(for: discountDate, calendar: TestCalendar.utc), .tuition)
        let originals = [100, 280, 1200, 20, 20, 25, 2400, 800, 800]
        let discounted = [75, 210, 900, 15, 15, 18, 1800, 600, 600]
        for (index, course) in CourseCatalog.courses.enumerated() {
            XCTAssertEqual(course.tuition, originals[index])
            XCTAssertEqual(
                GameRules.tuition(for: course, at: TideDates.base, calendar: TestCalendar.utc),
                originals[index]
            )
            XCTAssertEqual(
                GameRules.tuition(for: course, at: discountDate, calendar: TestCalendar.utc),
                discounted[index]
            )
        }
        XCTAssertEqual(TodayTide.tuition.displayText, "今日潮汐 · 学费 −25%")
    }

    func testStartCourseUsesDiscountedTuition() {
        let discountDate = TideDates.date(for: .tuition)
        var state = GameState(createdAt: discountDate, petName: "小龟", calendar: TestCalendar.utc)
        state.currency = 74
        XCTAssertFalse(
            GameRules.canStartCourse(state, id: "primary_school", at: discountDate, calendar: TestCalendar.utc)
        )
        XCTAssertEqual(
            GameRules.startCourse(&state, id: "primary_school", at: discountDate, calendar: TestCalendar.utc),
            .insufficientShells
        )
        state.currency = 75
        XCTAssertTrue(
            GameRules.canStartCourse(state, id: "primary_school", at: discountDate, calendar: TestCalendar.utc)
        )
        XCTAssertNil(
            GameRules.startCourse(&state, id: "primary_school", at: discountDate, calendar: TestCalendar.utc)
        )
        XCTAssertEqual(state.currency, 0)
        XCTAssertEqual(state.activity, .studying)
        XCTAssertEqual(state.activityID, "primary_school")
        XCTAssertEqual(state.activityEndAt, discountDate.addingTimeInterval(1800))

        var repeatState = GameState(createdAt: discountDate, petName: "小龟", calendar: TestCalendar.utc)
        repeatState.currency = 14
        XCTAssertEqual(
            GameRules.startCourse(&repeatState, id: "reading", at: discountDate, calendar: TestCalendar.utc),
            .insufficientShells
        )
        repeatState.currency = 15
        XCTAssertNil(
            GameRules.startCourse(&repeatState, id: "reading", at: discountDate, calendar: TestCalendar.utc)
        )
        XCTAssertEqual(repeatState.currency, 0)
        XCTAssertEqual(repeatState.daily.repeatableDone, ["reading"])
        XCTAssertFalse(
            GameRules.canStartCourse(repeatState, id: "reading", at: discountDate, calendar: TestCalendar.utc)
        )
    }

    func testRepeatableCourseDailyLimitAndResetAcrossDay() {
        let base = TideDates.base
        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        state.currency = 100
        XCTAssertTrue(GameRules.canStartCourse(state, id: "reading", at: base, calendar: TestCalendar.utc))
        XCTAssertNil(GameRules.startCourse(&state, id: "reading", at: base, calendar: TestCalendar.utc))
        XCTAssertEqual(state.daily.repeatableDone, ["reading"])
        XCTAssertEqual(state.currency, 80)

        let finish = base.addingTimeInterval(1800)
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertEqual(state.attributes.intelligence, 8)
        XCTAssertEqual(state.growthXp, 5)
        XCTAssertFalse(GameRules.canStartCourse(state, id: "reading", at: finish, calendar: TestCalendar.utc))
        XCTAssertEqual(
            GameRules.startCourse(&state, id: "reading", at: finish, calendar: TestCalendar.utc),
            .alreadyStudiedToday
        )
        XCTAssertTrue(
            GameRules.hasStudiedRepeatableToday(state, courseID: "reading", at: finish, calendar: TestCalendar.utc)
        )
        XCTAssertTrue(GameRules.canStartCourse(state, id: "swimming", at: finish, calendar: TestCalendar.utc))

        let nextDay = base.addingTimeInterval(86400)
        XCTAssertFalse(
            GameRules.hasStudiedRepeatableToday(state, courseID: "reading", at: nextDay, calendar: TestCalendar.utc)
        )
        XCTAssertTrue(GameRules.canStartCourse(state, id: "reading", at: nextDay, calendar: TestCalendar.utc))
        XCTAssertNil(GameRules.startCourse(&state, id: "reading", at: nextDay, calendar: TestCalendar.utc))
        XCTAssertEqual(state.daily.date, "2027-01-16")
        XCTAssertEqual(state.daily.commissionIDs, ["travel_day", "play_day"])
        XCTAssertEqual(state.daily.repeatableDone, ["reading"])
        XCTAssertEqual(state.currency, 60)
    }

    func testRepeatableTideDoublesAttributeGainNotGrowth() {
        let base = TideDates.base
        var reading = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        reading.currency = 100
        reading.attributes.intelligence = 10
        XCTAssertNil(GameRules.startCourse(&reading, id: "reading", at: base, calendar: TestCalendar.utc))
        GameRules.advance(&reading, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc)
        XCTAssertEqual(reading.attributes.intelligence, 18)
        XCTAssertEqual(reading.growthXp, 5)

        let swimmingDate = base.addingTimeInterval(86400)
        var swimming = GameState(createdAt: swimmingDate, petName: "小龟", calendar: TestCalendar.utc)
        swimming.currency = 100
        swimming.attributes.physique = 10
        XCTAssertNil(GameRules.startCourse(&swimming, id: "swimming", at: swimmingDate, calendar: TestCalendar.utc))
        GameRules.advance(&swimming, by: 1800, floor: 0, startingAt: swimmingDate, calendar: TestCalendar.utc)
        XCTAssertEqual(swimming.attributes.physique, 18)
        XCTAssertEqual(swimming.growthXp, 5)

        var nonTide = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        nonTide.currency = 100
        nonTide.attributes.physique = 10
        XCTAssertNil(GameRules.startCourse(&nonTide, id: "swimming", at: base, calendar: TestCalendar.utc))
        GameRules.advance(&nonTide, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc)
        XCTAssertEqual(nonTide.attributes.physique, 14)
        XCTAssertEqual(nonTide.growthXp, 5)

        var primary = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        primary.currency = 100
        XCTAssertNil(GameRules.startCourse(&primary, id: "primary_school", at: base, calendar: TestCalendar.utc))
        GameRules.advance(&primary, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc)
        XCTAssertEqual(primary.attributes.intelligence, 8)
        XCTAssertEqual(primary.growthXp, 10)

        let workDate = TideDates.date(for: .workShells)
        var workTide = GameState(createdAt: workDate, petName: "小龟", calendar: TestCalendar.utc)
        workTide.currency = 100
        workTide.attributes.intelligence = 10
        XCTAssertNil(GameRules.startCourse(&workTide, id: "reading", at: workDate, calendar: TestCalendar.utc))
        GameRules.advance(&workTide, by: 1800, floor: 0, startingAt: workDate, calendar: TestCalendar.utc)
        XCTAssertEqual(workTide.attributes.intelligence, 14)
        XCTAssertEqual(workTide.growthXp, 5)

        let musicDate = TideDates.date(for: .music)
        var music = GameState(createdAt: musicDate, petName: "小龟", calendar: TestCalendar.utc)
        music.currency = 100
        music.attributes.charm = 10
        XCTAssertNil(GameRules.startCourse(&music, id: "music", at: musicDate, calendar: TestCalendar.utc))
        GameRules.advance(&music, by: 1800, floor: 0, startingAt: musicDate, calendar: TestCalendar.utc)
        XCTAssertEqual(music.attributes.charm, 18)
        XCTAssertEqual(music.growthXp, 5)
    }

    func testRepeatableTideJudgedAtCompletionLocalDate() {
        let beforeMidnight = TideDates.base.addingTimeInterval(-29700)
        XCTAssertEqual(TodayTide.tide(for: beforeMidnight, calendar: TestCalendar.utc), .music)
        var state = GameState(createdAt: beforeMidnight, petName: "小龟", calendar: TestCalendar.utc)
        state.currency = 100
        XCTAssertNil(GameRules.startCourse(&state, id: "reading", at: beforeMidnight, calendar: TestCalendar.utc))
        XCTAssertEqual(state.daily.date, "2027-01-14")
        XCTAssertEqual(state.daily.repeatableDone, ["reading"])
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: beforeMidnight, calendar: TestCalendar.utc)
        XCTAssertEqual(state.attributes.intelligence, 8)
        XCTAssertEqual(state.growthXp, 5)
        XCTAssertEqual(state.daily.date, "2027-01-15")
        XCTAssertTrue(state.daily.repeatableDone.isEmpty)
    }

    func testAttributeMaxedTakesPrecedenceOverDailyLimit() {
        let base = TideDates.base
        var maxed = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        maxed.currency = 100
        maxed.attributes.intelligence = 100
        XCTAssertFalse(GameRules.canStartCourse(maxed, id: "reading", at: base, calendar: TestCalendar.utc))
        XCTAssertEqual(
            GameRules.startCourse(&maxed, id: "reading", at: base, calendar: TestCalendar.utc),
            .attributeMaxed
        )
        XCTAssertTrue(maxed.daily.repeatableDone.isEmpty)

        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        state.currency = 100
        state.attributes.intelligence = 98
        XCTAssertNil(GameRules.startCourse(&state, id: "reading", at: base, calendar: TestCalendar.utc))
        let finish = base.addingTimeInterval(1800)
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: base, calendar: TestCalendar.utc)
        XCTAssertEqual(state.attributes.intelligence, 100)
        XCTAssertEqual(state.daily.repeatableDone, ["reading"])
        XCTAssertFalse(GameRules.canStartCourse(state, id: "reading", at: finish, calendar: TestCalendar.utc))
        XCTAssertEqual(
            GameRules.startCourse(&state, id: "reading", at: finish, calendar: TestCalendar.utc),
            .attributeMaxed
        )
        XCTAssertTrue(GameRules.canStartCourse(state, id: "swimming", at: finish, calendar: TestCalendar.utc))
    }

    func testAlreadyStudiedTodayTakesPrecedenceOverInsufficientShells() {
        let base = TideDates.base
        var state = GameState(createdAt: base, petName: "小龟", calendar: TestCalendar.utc)
        state.daily.repeatableDone = ["reading"]
        state.currency = 0
        XCTAssertFalse(GameRules.canStartCourse(state, id: "reading", at: base, calendar: TestCalendar.utc))
        XCTAssertEqual(
            GameRules.startCourse(&state, id: "reading", at: base, calendar: TestCalendar.utc),
            .alreadyStudiedToday
        )
        XCTAssertEqual(state.currency, 0)
    }

    func testStoreDerivesTodayTideDiscountedTuitionAndStudiedToday() throws {
        let base = TideDates.base
        let clock = TestClock(base)
        let saved = GameState(createdAt: base, petName: "小龟")
        let store = GameStore(clock: clock, repository: InMemorySaveRepository(.loaded(saved)))
        XCTAssertEqual(store.todayTide, TodayTide.tide(for: base))
        let primary = try XCTUnwrap(CourseCatalog.course(id: "primary_school"))
        XCTAssertEqual(store.payableTuition(for: primary), GameRules.tuition(for: primary, at: base))
        XCTAssertFalse(store.hasStudiedToday(courseID: "reading"))
        XCTAssertTrue(store.startCourse(id: "reading"))
        XCTAssertTrue(store.hasStudiedToday(courseID: "reading"))

        var discountDate: Date?
        for offset in 0..<8 {
            let candidate = base.addingTimeInterval(Double(offset) * 86400)
            if TodayTide.tide(for: candidate) == .tuition {
                discountDate = candidate
                break
            }
        }
        clock.now = try XCTUnwrap(discountDate)
        XCTAssertEqual(store.todayTide, .tuition)
        XCTAssertEqual(store.payableTuition(for: primary), 75)
        XCTAssertFalse(store.hasStudiedToday(courseID: "reading"))
    }
}
