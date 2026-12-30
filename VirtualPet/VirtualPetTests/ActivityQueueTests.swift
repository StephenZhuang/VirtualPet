import XCTest
@testable import VirtualPet

final class ActivityQueueTests: XCTestCase {
    private let utc = TestCalendar.utc
    private var neutral: Date { TideDates.date(for: .music) }

    private func makeState() -> GameState {
        GameState(createdAt: TideDates.base, petName: "小龟", calendar: TestCalendar.utc)
    }

    private func makeBusyState(
        kind: ActivityState = .working,
        id: String = "flyer",
        count: Int = 1,
        at time: Date? = nil
    ) -> GameState {
        let start = time ?? neutral
        var state = GameState(createdAt: start, petName: "小龟", calendar: utc)
        state.lastUpdatedAt = start
        switch kind {
        case .working:
            XCTAssertNil(GameRules.startJob(&state, id: id, at: start, count: count, calendar: utc))
        case .studying:
            XCTAssertNil(GameRules.startCourse(&state, id: id, at: start, count: count, calendar: utc))
        case .adventuring:
            XCTAssertNil(GameRules.startAdventure(&state, id: id, at: start, count: count, calendar: utc))
        case .idle, .sleeping:
            break
        }
        return state
    }

    private func decodeState(_ json: String) throws -> GameState {
        try JSONDecoder().decode(GameState.self, from: Data(json.utf8))
    }

    // MARK: - 预约校验：基础状态与原因

    func testReservationStatusRejectsWhenNotOccupiedOrQueueFull() {
        let idle = makeState()
        let idleStatus = GameRules.reservationStatus(
            kind: .working, id: "flyer", state: idle, at: neutral, calendar: utc
        )
        XCTAssertEqual(idleStatus.maxCount, 0)
        XCTAssertEqual(idleStatus.blockReason, .notBusy)

        var sleeping = makeState()
        sleeping.activity = .sleeping
        let sleepingStatus = GameRules.reservationStatus(
            kind: .studying, id: "reading", state: sleeping, at: neutral, calendar: utc
        )
        XCTAssertEqual(sleepingStatus.maxCount, 0)
        XCTAssertEqual(sleepingStatus.blockReason, .notBusy)

        var full = makeBusyState()
        full.activityQueue = [
            QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 1),
            QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 2),
            QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 3)
        ]
        let fullStatus = GameRules.reservationStatus(
            kind: .working, id: "flyer", state: full, at: neutral, calendar: utc
        )
        XCTAssertEqual(fullStatus.maxCount, 0)
        XCTAssertEqual(fullStatus.blockReason, .queueFull)

        XCTAssertEqual(ReservationBlockReason.notBusy.title, "忙碌中")
        XCTAssertEqual(ReservationBlockReason.queueFull.title, "预约已满")
        XCTAssertEqual(ReservationBlockReason.queueBlocked.title, "预约受阻")
        XCTAssertEqual(ReservationBlockReason.sick.title, "生病中")
        XCTAssertEqual(ReservationBlockReason.requirementNotMet.title, "未达门槛")
        XCTAssertEqual(ReservationBlockReason.insufficientEnergy.title, "精力不足")
        XCTAssertEqual(ReservationBlockReason.insufficientShells.title, "贝壳不足")
        XCTAssertEqual(ReservationBlockReason.alreadyCompleted.title, "已完成")
        XCTAssertEqual(ReservationBlockReason.attributeMaxed.title, "已满级")
        XCTAssertEqual(ReservationBlockReason.alreadyStudiedToday.title, "今日已上")
        XCTAssertEqual(ReservationBlockReason.invalidCount.title, "次数不足")
        XCTAssertEqual(ReservationBlockReason.unknownItem.title, "活动不存在")

        XCTAssertEqual(GameRules.reservationFailureReason(for: .conditionNotMet), "生病中")
        XCTAssertEqual(GameRules.reservationFailureReason(for: .requirementNotMet), "未达门槛")
        XCTAssertEqual(GameRules.reservationFailureReason(for: .insufficientEnergy), "精力不足")
        XCTAssertEqual(GameRules.reservationFailureReason(for: .insufficientShells), "贝壳不足")
        XCTAssertEqual(GameRules.reservationFailureReason(for: .alreadyCompleted), "已完成")
        XCTAssertEqual(GameRules.reservationFailureReason(for: .attributeMaxed), "已满级")
        XCTAssertEqual(GameRules.reservationFailureReason(for: .alreadyStudiedToday), "今日已上")
        XCTAssertEqual(GameRules.reservationFailureReason(for: .invalidCount), "次数不足")
        XCTAssertEqual(GameRules.reservationFailureReason(for: .unknownItem), "活动不存在")
        XCTAssertEqual(GameRules.reservationFailureReason(for: .reservationNotFound), "活动不存在")
        XCTAssertEqual(GameRules.reservationFailureReason(for: .queueFull), "预约已满")
        XCTAssertEqual(GameRules.reservationFailureReason(for: .queueBlocked), "预约受阻")
        XCTAssertEqual(GameRules.reservationFailureReason(for: .notIdle), "条件不满足")
    }

    func testReservationStatusProjectsCurrentActivityAndQueuedItems() {
        let busy = makeBusyState()
        let solo = GameRules.reservationStatus(
            kind: .working, id: "flyer", state: busy, at: neutral, calendar: utc
        )
        XCTAssertNil(solo.blockReason)
        XCTAssertEqual(solo.maxCount, 2)

        var lowEnergy = makeBusyState()
        lowEnergy.stats.energy = 55
        let low = GameRules.reservationStatus(
            kind: .working, id: "flyer", state: lowEnergy, at: neutral, calendar: utc
        )
        XCTAssertNil(low.blockReason)
        XCTAssertEqual(low.maxCount, 1)

        var queued = lowEnergy
        queued.activityQueue = [QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 1)]
        let blocked = GameRules.reservationStatus(
            kind: .working, id: "flyer", state: queued, at: neutral, calendar: utc
        )
        XCTAssertEqual(blocked.blockReason, .insufficientEnergy)
        XCTAssertEqual(blocked.maxCount, 0)
    }

    func testReservationStatusReasonsAtProjectedState() {
        var sick = makeBusyState()
        sick.stats.health = 20
        XCTAssertEqual(
            GameRules.reservationStatus(kind: .working, id: "flyer", state: sick, at: neutral, calendar: utc)
                .blockReason,
            .sick
        )

        let busy = makeBusyState()
        XCTAssertEqual(
            GameRules.reservationStatus(kind: .working, id: "waiter", state: busy, at: neutral, calendar: utc)
                .blockReason,
            .requirementNotMet
        )
        XCTAssertEqual(
            GameRules.reservationStatus(kind: .working, id: "nope", state: busy, at: neutral, calendar: utc)
                .blockReason,
            .unknownItem
        )
        XCTAssertEqual(
            GameRules.reservationStatus(kind: .idle, id: "flyer", state: busy, at: neutral, calendar: utc)
                .blockReason,
            .unknownItem
        )

        var lowEnergy = makeBusyState()
        lowEnergy.stats.energy = 30
        XCTAssertEqual(
            GameRules.reservationStatus(kind: .working, id: "flyer", state: lowEnergy, at: neutral, calendar: utc)
                .blockReason,
            .insufficientEnergy
        )

        var broke = makeBusyState()
        broke.currency = 0
        XCTAssertEqual(
            GameRules.reservationStatus(
                kind: .studying, id: "primary_school", state: broke, at: neutral, calendar: utc
            ).blockReason,
            .insufficientShells
        )

        var graduate = makeBusyState()
        graduate.education = .primary
        XCTAssertEqual(
            GameRules.reservationStatus(
                kind: .studying, id: "primary_school", state: graduate, at: neutral, calendar: utc
            ).blockReason,
            .alreadyCompleted
        )

        var maxed = makeBusyState()
        maxed.attributes.intelligence = 100
        XCTAssertEqual(
            GameRules.reservationStatus(kind: .studying, id: "reading", state: maxed, at: neutral, calendar: utc)
                .blockReason,
            .attributeMaxed
        )

        var studied = makeBusyState()
        studied.daily.repeatableDone = ["reading"]
        XCTAssertEqual(
            GameRules.reservationStatus(kind: .studying, id: "reading", state: studied, at: neutral, calendar: utc)
                .blockReason,
            .alreadyStudiedToday
        )

        var blockedQueue = makeBusyState()
        blockedQueue.activityQueue = [QueuedActivity(kind: .working, id: "waiter", count: 1)]
        XCTAssertEqual(
            GameRules.reservationStatus(
                kind: .working, id: "flyer", state: blockedQueue, at: neutral, calendar: utc
            ).blockReason,
            .queueBlocked
        )
    }

    func testReservationStatusMaxCountUsesProjectedState() {
        var middle = makeBusyState()
        middle.education = .primary
        middle.attributes.intelligence = 16
        middle.currency = 1000

        let course = GameRules.reservationStatus(
            kind: .studying, id: "middle_school", state: middle, at: neutral, calendar: utc
        )
        XCTAssertNil(course.blockReason)
        XCTAssertEqual(course.maxCount, 2)

        let repeatable = GameRules.reservationStatus(
            kind: .studying, id: "reading", state: middle, at: neutral, calendar: utc
        )
        XCTAssertNil(repeatable.blockReason)
        XCTAssertEqual(repeatable.maxCount, 1)

        let adventure = GameRules.reservationStatus(
            kind: .adventuring, id: "shoal_walk", state: middle, at: neutral, calendar: utc
        )
        XCTAssertNil(adventure.blockReason)
        XCTAssertEqual(adventure.maxCount, 4)

        var queued = middle
        queued.activityQueue = [QueuedActivity(kind: .studying, id: "middle_school", count: 2)]
        XCTAssertEqual(
            GameRules.reservationStatus(
                kind: .studying, id: "middle_school", state: queued, at: neutral, calendar: utc
            ).blockReason,
            .alreadyCompleted
        )

        var withReadingQueue = makeBusyState()
        withReadingQueue.activityQueue = [QueuedActivity(kind: .studying, id: "reading", count: 1)]
        XCTAssertEqual(
            GameRules.reservationStatus(
                kind: .studying, id: "reading", state: withReadingQueue, at: neutral, calendar: utc
            ).blockReason,
            .alreadyStudiedToday
        )
    }

    func testReservationStatusProjectsTuitionTideAtStartTime() {
        let tuitionDay = TideDates.date(for: .tuition)
        let start = tuitionDay.addingTimeInterval(-1800)
        var state = makeBusyState(kind: .adventuring, id: "shoal_walk", at: start)
        state.currency = 70
        let onTuitionDay = GameRules.reservationStatus(
            kind: .studying, id: "primary_school", state: state, at: start, calendar: utc
        )
        XCTAssertNil(onTuitionDay.blockReason)
        XCTAssertEqual(onTuitionDay.maxCount, 1)

        let regularDay = TideDates.date(for: .careGrowth)
        let regularStart = regularDay.addingTimeInterval(-1800)
        var regular = makeBusyState(kind: .adventuring, id: "shoal_walk", at: regularStart)
        regular.currency = 70
        let onRegularDay = GameRules.reservationStatus(
            kind: .studying, id: "primary_school", state: regular, at: regularStart, calendar: utc
        )
        XCTAssertEqual(onRegularDay.blockReason, .insufficientShells)
    }

    func testReservationStatusRepeatableCourseUsesProjectedDay() {
        let dayStart = utc.startOfDay(for: TideDates.base)
        let late = dayStart.addingTimeInterval(23 * 3600 + 50 * 60)
        var lateState = makeState()
        lateState.lastUpdatedAt = late
        lateState.activity = .studying
        lateState.activityID = "reading"
        lateState.activityEndAt = late.addingTimeInterval(1800)
        lateState.activityTotalCount = 1
        lateState.activityRemainingCount = 0
        lateState.currency = 100
        lateState.daily.date = GameRules.dayKey(for: late, calendar: utc)
        lateState.daily.repeatableDone = ["reading"]

        let nextDay = GameRules.reservationStatus(
            kind: .studying, id: "reading", state: lateState, at: late, calendar: utc
        )
        XCTAssertNil(nextDay.blockReason)
        XCTAssertEqual(nextDay.maxCount, 1)

        let morning = dayStart.addingTimeInterval(8 * 3600)
        var sameDay = lateState
        sameDay.lastUpdatedAt = morning
        sameDay.activityEndAt = morning.addingTimeInterval(1800)
        sameDay.daily.date = GameRules.dayKey(for: morning, calendar: utc)
        let sameResult = GameRules.reservationStatus(
            kind: .studying, id: "reading", state: sameDay, at: morning, calendar: utc
        )
        XCTAssertEqual(sameResult.blockReason, .alreadyStudiedToday)
    }

    // MARK: - 预约入队

    func testReserveActivityAppendsQueueWithoutCostOrSideEffects() {
        var state = makeBusyState()
        let originalEndAt = state.activityEndAt
        let log = GameEventLog()
        XCTAssertNil(
            GameRules.reserveActivity(
                &state, kind: .studying, id: "reading", at: neutral, count: 1, calendar: utc, log: log
            )
        )
        XCTAssertEqual(state.activityQueue, [QueuedActivity(kind: .studying, id: "reading", count: 1)])
        XCTAssertEqual(state.currency, 100)
        XCTAssertTrue(state.daily.repeatableDone.isEmpty)
        XCTAssertEqual(state.activity, .working)
        XCTAssertEqual(state.activityID, "flyer")
        XCTAssertEqual(state.activityEndAt, originalEndAt)
        XCTAssertEqual(state.activityTotalCount, 1)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertEqual(log.events, [.activityReserved(title: "阅读课", count: 1)])

        let log2 = GameEventLog()
        XCTAssertNil(
            GameRules.reserveActivity(
                &state, kind: .adventuring, id: "shoal_walk", at: neutral, count: 2, calendar: utc, log: log2
            )
        )
        XCTAssertEqual(
            state.activityQueue,
            [
                QueuedActivity(kind: .studying, id: "reading", count: 1),
                QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 2)
            ]
        )
        XCTAssertEqual(state.currency, 100)
        XCTAssertTrue(state.daily.repeatableDone.isEmpty)
        XCTAssertEqual(state.activity, .working)
        XCTAssertEqual(log2.events, [.activityReserved(title: "浅滩漫步", count: 2)])

        XCTAssertEqual(
            GameRules.reserveActivity(
                &state, kind: .adventuring, id: "shoal_walk", at: neutral, count: 0, calendar: utc
            ),
            .invalidCount
        )
        XCTAssertEqual(
            GameRules.reserveActivity(
                &state, kind: .adventuring, id: "shoal_walk", at: neutral, count: 3, calendar: utc
            ),
            .invalidCount
        )
        XCTAssertEqual(
            GameRules.reserveActivity(
                &state, kind: .adventuring, id: "shoal_walk", at: neutral, count: 5, calendar: utc
            ),
            .invalidCount
        )
        XCTAssertEqual(state.activityQueue.count, 2)
    }

    func testReserveAllowsDuplicateAndCurrentActivityEntries() {
        var state = makeBusyState()
        XCTAssertNil(
            GameRules.reserveActivity(&state, kind: .working, id: "flyer", at: neutral, count: 1, calendar: utc)
        )
        XCTAssertEqual(
            GameRules.reservationStatus(kind: .working, id: "flyer", state: state, at: neutral, calendar: utc)
                .maxCount,
            1
        )
        XCTAssertEqual(
            GameRules.reserveActivity(&state, kind: .working, id: "flyer", at: neutral, count: 2, calendar: utc),
            .invalidCount
        )
        XCTAssertNil(
            GameRules.reserveActivity(&state, kind: .working, id: "flyer", at: neutral, count: 1, calendar: utc)
        )
        XCTAssertEqual(
            state.activityQueue,
            [
                QueuedActivity(kind: .working, id: "flyer", count: 1),
                QueuedActivity(kind: .working, id: "flyer", count: 1)
            ]
        )
    }

    func testReserveActivityValidationErrorsLeaveStateUnchanged() {
        var idle = makeState()
        XCTAssertEqual(
            GameRules.reserveActivity(&idle, kind: .working, id: "flyer", at: neutral, calendar: utc),
            .notBusy
        )
        var sleeping = makeState()
        sleeping.activity = .sleeping
        XCTAssertEqual(
            GameRules.reserveActivity(&sleeping, kind: .working, id: "flyer", at: neutral, calendar: utc),
            .notBusy
        )

        var full = makeBusyState()
        full.activityQueue = [
            QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 1),
            QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 1),
            QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 1)
        ]
        let fullSnapshot = full
        XCTAssertEqual(
            GameRules.reserveActivity(&full, kind: .working, id: "flyer", at: neutral, calendar: utc),
            .queueFull
        )
        XCTAssertEqual(full, fullSnapshot)

        var blocked = makeBusyState()
        blocked.activityQueue = [QueuedActivity(kind: .working, id: "waiter", count: 1)]
        let blockedSnapshot = blocked
        XCTAssertEqual(
            GameRules.reserveActivity(&blocked, kind: .working, id: "flyer", at: neutral, calendar: utc),
            .queueBlocked
        )
        XCTAssertEqual(blocked, blockedSnapshot)

        var sick = makeBusyState()
        sick.stats.health = 20
        XCTAssertEqual(
            GameRules.reserveActivity(&sick, kind: .working, id: "flyer", at: neutral, calendar: utc),
            .conditionNotMet
        )

        var unknown = makeBusyState()
        XCTAssertEqual(
            GameRules.reserveActivity(&unknown, kind: .working, id: "nope", at: neutral, calendar: utc),
            .unknownItem
        )
        XCTAssertEqual(
            GameRules.reserveActivity(&unknown, kind: .idle, id: "flyer", at: neutral, calendar: utc),
            .unknownItem
        )
        XCTAssertEqual(
            GameRules.reserveActivity(&unknown, kind: .working, id: "nope", at: neutral, count: 0, calendar: utc),
            .unknownItem
        )
        XCTAssertEqual(
            GameRules.reserveActivity(&unknown, kind: .working, id: "waiter", at: neutral, calendar: utc),
            .requirementNotMet
        )

        var lowEnergy = makeBusyState()
        lowEnergy.stats.energy = 30
        XCTAssertEqual(
            GameRules.reserveActivity(&lowEnergy, kind: .working, id: "flyer", at: neutral, calendar: utc),
            .insufficientEnergy
        )

        var broke = makeBusyState()
        broke.currency = 0
        XCTAssertEqual(
            GameRules.reserveActivity(
                &broke, kind: .studying, id: "primary_school", at: neutral, calendar: utc
            ),
            .insufficientShells
        )

        var graduate = makeBusyState()
        graduate.education = .primary
        XCTAssertEqual(
            GameRules.reserveActivity(
                &graduate, kind: .studying, id: "primary_school", at: neutral, calendar: utc
            ),
            .alreadyCompleted
        )

        var maxed = makeBusyState()
        maxed.attributes.intelligence = 100
        XCTAssertEqual(
            GameRules.reserveActivity(&maxed, kind: .studying, id: "reading", at: neutral, calendar: utc),
            .attributeMaxed
        )

        var studied = makeBusyState()
        studied.daily.repeatableDone = ["reading"]
        XCTAssertEqual(
            GameRules.reserveActivity(&studied, kind: .studying, id: "reading", at: neutral, calendar: utc),
            .alreadyStudiedToday
        )

        XCTAssertTrue(idle.activityQueue.isEmpty)
        XCTAssertTrue(sleeping.activityQueue.isEmpty)
        XCTAssertTrue(sick.activityQueue.isEmpty)
        XCTAssertTrue(unknown.activityQueue.isEmpty)
        XCTAssertTrue(lowEnergy.activityQueue.isEmpty)
        XCTAssertTrue(broke.activityQueue.isEmpty)
        XCTAssertTrue(graduate.activityQueue.isEmpty)
        XCTAssertTrue(maxed.activityQueue.isEmpty)
        XCTAssertTrue(studied.activityQueue.isEmpty)
    }

    // MARK: - 确定性投影

    func testProjectQueueSimulatesLowerBoundShellsDropsAndTime() {
        var state = makeBusyState()
        state.currency = 0
        state.activityQueue = [QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 2)]
        let original = state

        let projection = GameRules.projectQueue(state, at: neutral, calendar: utc)
        XCTAssertFalse(projection.blocked)
        XCTAssertEqual(projection.time, neutral.addingTimeInterval(5400))
        XCTAssertEqual(projection.state.activity, .idle)
        XCTAssertNil(projection.state.activityID)
        XCTAssertNil(projection.state.activityEndAt)
        XCTAssertEqual(projection.state.activityTotalCount, 0)
        XCTAssertEqual(projection.state.activityRemainingCount, 0)
        XCTAssertTrue(projection.state.activityQueue.isEmpty)
        XCTAssertEqual(projection.state.currency, 25 + 8 + 8)
        XCTAssertEqual(projection.state.growthXp, 8 + 5 + 5)
        XCTAssertEqual(projection.state.counters.work, 1)
        XCTAssertEqual(projection.state.counters.adventure, 2)
        XCTAssertEqual(projection.state.inventory["seaweed_seed"], 1)
        XCTAssertNil(projection.state.adventureDropProgress["shoal_walk"])
        XCTAssertEqual(state, original)
    }

    func testProjectQueueFlagsBlockedWhenQueuedItemCannotStart() {
        var state = makeBusyState()
        state.activityQueue = [QueuedActivity(kind: .working, id: "waiter", count: 1)]
        let projection = GameRules.projectQueue(state, at: neutral, calendar: utc)
        XCTAssertTrue(projection.blocked)
        XCTAssertEqual(projection.time, neutral.addingTimeInterval(1800))
        XCTAssertEqual(projection.state.activity, .idle)
        XCTAssertNil(projection.state.activityID)
        XCTAssertEqual(projection.state.activityTotalCount, 0)
        XCTAssertEqual(projection.state.activityRemainingCount, 0)
        XCTAssertTrue(projection.state.activityQueue.isEmpty)
        XCTAssertEqual(projection.state.currency, 125)

        var missingEnd = makeBusyState()
        missingEnd.activityEndAt = nil
        missingEnd.activityQueue = [QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 1)]
        let missingProjection = GameRules.projectQueue(missingEnd, at: neutral, calendar: utc)
        XCTAssertTrue(missingProjection.blocked)
        XCTAssertEqual(missingProjection.state.activity, .idle)
        XCTAssertTrue(missingProjection.state.activityQueue.isEmpty)
    }

    // MARK: - 取消预约

    func testCancelReservationRemovesOnlyTargetEntry() {
        var state = makeBusyState()
        state.activityQueue = [
            QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 1),
            QueuedActivity(kind: .working, id: "flyer", count: 2),
            QueuedActivity(kind: .studying, id: "reading", count: 1)
        ]
        let log = GameEventLog()
        XCTAssertNil(GameRules.cancelReservation(&state, at: 1, log: log))
        XCTAssertEqual(
            state.activityQueue,
            [
                QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 1),
                QueuedActivity(kind: .studying, id: "reading", count: 1)
            ]
        )
        XCTAssertEqual(log.events, [.activityReservationCancelled(title: "发传单")])
        XCTAssertEqual(state.activity, .working)
        XCTAssertEqual(state.activityID, "flyer")
        XCTAssertEqual(state.currency, 100)

        XCTAssertEqual(GameRules.cancelReservation(&state, at: 2), .reservationNotFound)
        XCTAssertEqual(GameRules.cancelReservation(&state, at: -1), .reservationNotFound)
        XCTAssertEqual(state.activityQueue.count, 2)

        var idle = makeState()
        XCTAssertEqual(GameRules.cancelReservation(&idle, at: 0), .notBusy)
        var sleeping = makeState()
        sleeping.activity = .sleeping
        XCTAssertEqual(GameRules.cancelReservation(&sleeping, at: 0), .notBusy)
    }

    // MARK: - 自动开始

    func testAutoStartStartsHeadAfterBatchCompletes() {
        var state = makeBusyState()
        state.activityQueue = [QueuedActivity(kind: .studying, id: "reading", count: 1)]
        let log = GameEventLog()
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: neutral, calendar: utc, log: log)
        XCTAssertEqual(state.activity, .studying)
        XCTAssertEqual(state.activityID, "reading")
        XCTAssertEqual(state.activityEndAt, neutral.addingTimeInterval(3600))
        XCTAssertEqual(state.activityTotalCount, 1)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertTrue(state.activityQueue.isEmpty)
        XCTAssertEqual(state.currency, 105)
        XCTAssertEqual(state.daily.repeatableDone, ["reading"])
        XCTAssertEqual(
            log.events,
            [
                .jobCompleted(jobID: "flyer", shells: 25, growth: 8),
                .activityQueueStarted(title: "阅读课")
            ]
        )

        let log2 = GameEventLog()
        GameRules.advance(
            &state, by: 1800, floor: 0, startingAt: neutral.addingTimeInterval(1800), calendar: utc, log: log2
        )
        XCTAssertEqual(state.activity, .idle)
        XCTAssertNil(state.activityID)
        XCTAssertTrue(state.activityQueue.isEmpty)
        XCTAssertEqual(state.currency, 105)
        XCTAssertEqual(log2.events, [.courseCompleted(courseID: "reading", growth: 5)])
    }

    func testAutoStartCarriesCountAndChainsMultipleQueuedItems() {
        var state = makeBusyState()
        state.stats = PetStats(satiety: 100, cleanliness: 100, mood: 100, energy: 100, health: 100)
        state.activityQueue = [
            QueuedActivity(kind: .working, id: "flyer", count: 2),
            QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 1)
        ]
        let log = GameEventLog()
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: neutral, calendar: utc, log: log)
        XCTAssertEqual(state.activity, .working)
        XCTAssertEqual(state.activityID, "flyer")
        XCTAssertEqual(state.activityTotalCount, 2)
        XCTAssertEqual(state.activityRemainingCount, 1)
        XCTAssertEqual(state.activityEndAt, neutral.addingTimeInterval(3600))
        XCTAssertEqual(state.activityQueue, [QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 1)])
        XCTAssertEqual(
            log.events,
            [
                .jobCompleted(jobID: "flyer", shells: 25, growth: 8),
                .activityQueueStarted(title: "发传单")
            ]
        )

        let log2 = GameEventLog()
        GameRules.advance(
            &state, by: 3600, floor: 0, startingAt: neutral.addingTimeInterval(1800), calendar: utc, log: log2
        )
        XCTAssertEqual(state.activity, .adventuring)
        XCTAssertEqual(state.activityID, "shoal_walk")
        XCTAssertEqual(state.activityTotalCount, 1)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertEqual(state.activityEndAt, neutral.addingTimeInterval(7200))
        XCTAssertTrue(state.activityQueue.isEmpty)
        XCTAssertEqual(
            log2.events,
            [
                .jobCompleted(jobID: "flyer", shells: 25, growth: 8),
                .jobCompleted(jobID: "flyer", shells: 25, growth: 8),
                .activityQueueStarted(title: "浅滩漫步")
            ]
        )
    }

    func testAutoStartFailureClearsWholeQueueAndStaysIdle() {
        var state = makeBusyState()
        state.currency = 50
        state.activityQueue = [
            QueuedActivity(kind: .studying, id: "primary_school", count: 1),
            QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 1)
        ]
        let log = GameEventLog()
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: neutral, calendar: utc, log: log)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertNil(state.activityID)
        XCTAssertNil(state.activityEndAt)
        XCTAssertEqual(state.activityTotalCount, 0)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertTrue(state.activityQueue.isEmpty)
        XCTAssertEqual(state.currency, 75)
        XCTAssertTrue(state.daily.repeatableDone.isEmpty)
        XCTAssertEqual(
            log.events,
            [
                .jobCompleted(jobID: "flyer", shells: 25, growth: 8),
                .activityQueueFailed(title: "小学课程", reason: "贝壳不足")
            ]
        )

        var fragile = makeBusyState()
        fragile.stats = PetStats(satiety: 15, cleanliness: 15, mood: 80, energy: 80, health: 32)
        fragile.activityQueue = [QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 1)]
        let sickLog = GameEventLog()
        GameRules.advance(&fragile, by: 1800, floor: 0, startingAt: neutral, calendar: utc, log: sickLog)
        XCTAssertEqual(fragile.activity, .idle)
        XCTAssertTrue(fragile.activityQueue.isEmpty)
        XCTAssertEqual(fragile.currency, 125)
        XCTAssertEqual(
            sickLog.events,
            [
                .jobCompleted(jobID: "flyer", shells: 25, growth: 8),
                .activityQueueFailed(title: "浅滩漫步", reason: "生病中")
            ]
        )

        var weak = makeBusyState()
        weak.stats.energy = 60
        weak.activityQueue = [QueuedActivity(kind: .working, id: "flyer", count: 3)]
        let countLog = GameEventLog()
        GameRules.advance(&weak, by: 1800, floor: 0, startingAt: neutral, calendar: utc, log: countLog)
        XCTAssertEqual(weak.activity, .idle)
        XCTAssertTrue(weak.activityQueue.isEmpty)
        XCTAssertEqual(weak.currency, 125)
        XCTAssertEqual(weak.activityTotalCount, 0)
        XCTAssertEqual(
            countLog.events,
            [
                .jobCompleted(jobID: "flyer", shells: 25, growth: 8),
                .activityQueueFailed(title: "发传单", reason: "次数不足")
            ]
        )
    }

    func testAutoStartCourseChargesTuitionAtActualStartTide() {
        let tuitionDay = TideDates.date(for: .tuition)
        let start = tuitionDay.addingTimeInterval(-1800)
        var state = makeBusyState(at: start)
        state.currency = 70
        state.activityQueue = [QueuedActivity(kind: .studying, id: "primary_school", count: 1)]
        let log = GameEventLog()
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: start, calendar: utc, log: log)
        XCTAssertEqual(state.activity, .studying)
        XCTAssertEqual(state.activityID, "primary_school")
        XCTAssertEqual(state.activityEndAt, tuitionDay.addingTimeInterval(1800))
        XCTAssertEqual(state.activityTotalCount, 1)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertTrue(state.activityQueue.isEmpty)
        XCTAssertEqual(state.currency, 20)
        XCTAssertEqual(
            log.events,
            [
                .jobCompleted(jobID: "flyer", shells: 25, growth: 8),
                .activityQueueStarted(title: "小学课程")
            ]
        )
    }

    func testCancelRemainingDoesNotAffectQueue() {
        var state = makeBusyState(count: 3)
        state.activityQueue = [QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 1)]
        let cancelLog = GameEventLog()
        XCTAssertNil(GameRules.cancelRemainingActivity(&state, log: cancelLog))
        XCTAssertEqual(state.activityTotalCount, 1)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertEqual(state.activityQueue, [QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 1)])
        XCTAssertEqual(cancelLog.events, [.activityRemainingCancelled(title: "发传单", remaining: 2)])

        let log = GameEventLog()
        GameRules.advance(&state, by: 1800, floor: 0, startingAt: neutral, calendar: utc, log: log)
        XCTAssertEqual(state.activity, .adventuring)
        XCTAssertEqual(state.activityID, "shoal_walk")
        XCTAssertEqual(state.activityEndAt, neutral.addingTimeInterval(3600))
        XCTAssertEqual(state.activityTotalCount, 1)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertTrue(state.activityQueue.isEmpty)
        XCTAssertEqual(
            log.events,
            [
                .jobCompleted(jobID: "flyer", shells: 25, growth: 8),
                .activityQueueStarted(title: "浅滩漫步")
            ]
        )
    }

    // MARK: - 离线自动执行

    func testOfflineSettlementAutoExecutesQueue() {
        var state = makeBusyState()
        state.activityQueue = [QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 2)]
        let partialLog = GameEventLog()
        GameRules.settleOffline(
            &state, at: neutral.addingTimeInterval(3600), calendar: utc,
            random: StubRandomSource([12, 12, 1]), log: partialLog
        )
        XCTAssertEqual(state.activity, .adventuring)
        XCTAssertEqual(state.activityID, "shoal_walk")
        XCTAssertEqual(state.activityEndAt, neutral.addingTimeInterval(5400))
        XCTAssertEqual(state.activityTotalCount, 2)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertTrue(state.activityQueue.isEmpty)
        XCTAssertEqual(state.currency, 100 + 25 + 12)
        XCTAssertEqual(state.growthXp, 8 + 5)
        XCTAssertEqual(state.counters.adventure, 1)
        XCTAssertEqual(state.adventureDropProgress["shoal_walk"], 1)
        XCTAssertEqual(state.lastUpdatedAt, neutral.addingTimeInterval(3600))
        XCTAssertEqual(
            partialLog.events,
            [
                .jobCompleted(jobID: "flyer", shells: 25, growth: 8),
                .activityQueueStarted(title: "浅滩漫步"),
                .adventureCompleted(locationID: "shoal_walk", shells: 12, growth: 5, dropID: "")
            ]
        )

        let log = GameEventLog()
        GameRules.settleOffline(
            &state, at: neutral.addingTimeInterval(7200), calendar: utc,
            random: StubRandomSource([12, 1]), log: log
        )
        XCTAssertEqual(state.activity, .idle)
        XCTAssertNil(state.activityID)
        XCTAssertNil(state.activityEndAt)
        XCTAssertEqual(state.activityTotalCount, 0)
        XCTAssertEqual(state.activityRemainingCount, 0)
        XCTAssertTrue(state.activityQueue.isEmpty)
        XCTAssertEqual(state.currency, 100 + 25 + 12 + 12)
        XCTAssertEqual(state.growthXp, 8 + 5 + 5)
        XCTAssertEqual(state.counters.work, 1)
        XCTAssertEqual(state.counters.adventure, 2)
        XCTAssertEqual(state.inventory["soap"], 1)
        XCTAssertNil(state.adventureDropProgress["shoal_walk"])
        XCTAssertEqual(state.lastUpdatedAt, neutral.addingTimeInterval(7200))
        XCTAssertEqual(
            log.events,
            [.adventureCompleted(locationID: "shoal_walk", shells: 12, growth: 5, dropID: "soap")]
        )
    }

    func testOfflineAutoStartFailureClearsQueueAndIdles() {
        var state = makeBusyState()
        state.currency = 0
        state.activityQueue = [QueuedActivity(kind: .studying, id: "primary_school", count: 1)]
        let log = GameEventLog()
        GameRules.settleOffline(&state, at: neutral.addingTimeInterval(3600), calendar: utc, log: log)
        XCTAssertEqual(state.activity, .idle)
        XCTAssertNil(state.activityID)
        XCTAssertTrue(state.activityQueue.isEmpty)
        XCTAssertEqual(state.currency, 25)
        XCTAssertEqual(state.lastUpdatedAt, neutral.addingTimeInterval(3600))
        XCTAssertEqual(
            log.events,
            [
                .jobCompleted(jobID: "flyer", shells: 25, growth: 8),
                .activityQueueFailed(title: "小学课程", reason: "贝壳不足")
            ]
        )
    }

    // MARK: - 存档兼容与传承

    func testDecodeNormalizesActivityQueue() throws {
        let missing = try decodeState("{}")
        XCTAssertEqual(missing.activityQueue, [])

        let idle = try decodeState(
            #"{"activity":"idle","activityQueue":[{"kind":"working","id":"flyer","count":1}]}"#
        )
        XCTAssertEqual(idle.activityQueue, [])

        let sleeping = try decodeState(
            #"{"activity":"sleeping","activityQueue":[{"kind":"working","id":"flyer","count":1}]}"#
        )
        XCTAssertEqual(sleeping.activityQueue, [])

        let mixed = try decodeState(#"""
        {
          "activity": "working",
          "activityID": "flyer",
          "activityQueue": [
            {"kind": "working", "id": "flyer", "count": 0},
            {"kind": "sleeping", "id": "flyer", "count": 1},
            {"kind": "bogus", "id": "flyer", "count": 2},
            {"kind": "working", "id": "nope", "count": 1},
            {"kind": "studying", "id": "reading", "count": 2},
            {"kind": "adventuring", "id": "shoal_walk", "count": -3},
            {"kind": "studying", "id": "primary_school", "count": 1}
          ]
        }
        """#)
        XCTAssertEqual(
            mixed.activityQueue,
            [
                QueuedActivity(kind: .working, id: "flyer", count: 1),
                QueuedActivity(kind: .studying, id: "reading", count: 2),
                QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 1)
            ]
        )

        let missingFields = try JSONDecoder().decode(QueuedActivity.self, from: Data("{}".utf8))
        XCTAssertEqual(missingFields, QueuedActivity(kind: .idle, id: "", count: 1))
        let unknownKind = try JSONDecoder().decode(
            QueuedActivity.self, from: Data(#"{"kind":"bogus","id":"flyer","count":0}"#.utf8)
        )
        XCTAssertEqual(unknownKind, QueuedActivity(kind: .idle, id: "flyer", count: 1))

        var state = makeBusyState()
        state.activityQueue = [
            QueuedActivity(kind: .studying, id: "reading", count: 2),
            QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 1)
        ]
        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(GameState.self, from: data)
        XCTAssertEqual(decoded, state)
        XCTAssertEqual(decoded.activityQueue.count, 2)
    }

    func testBreedAndInitialStateClearQueue() {
        let initial = GameRules.makeInitialState(name: "小龟", now: TideDates.base, calendar: utc)
        XCTAssertEqual(initial?.activityQueue, [])

        var state = makeState()
        state.growthXp = 800
        state.education = .university
        state.activityQueue = [QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 1)]
        XCTAssertNil(GameRules.breedNextGeneration(&state, name: "小贝", at: TideDates.base, calendar: utc))
        XCTAssertEqual(state.activityQueue, [])
    }

    // MARK: - 事件文案与静音

    func testQueueEventsToastTextAndSilence() {
        XCTAssertEqual(GameEvent.activityReserved(title: "发传单", count: 1).toastText, "已预约「发传单」")
        XCTAssertEqual(GameEvent.activityReserved(title: "发传单", count: 2).toastText, "已预约「发传单」×2")
        XCTAssertEqual(GameEvent.activityReservationCancelled(title: "发传单").toastText, "已取消预约「发传单」")
        XCTAssertEqual(GameEvent.activityQueueStarted(title: "阅读课").toastText, "已开始预约的「阅读课」")
        XCTAssertEqual(
            GameEvent.activityQueueFailed(title: "小学课程", reason: "贝壳不足").toastText,
            "预约的「小学课程」未能开始（贝壳不足），预约已取消"
        )
        XCTAssertNil(GameEvent.activityReserved(title: "发传单", count: 1).soundEffect)
        XCTAssertNil(GameEvent.activityReservationCancelled(title: "发传单").soundEffect)
        XCTAssertNil(GameEvent.activityQueueStarted(title: "阅读课").soundEffect)
        XCTAssertNil(GameEvent.activityQueueFailed(title: "小学课程", reason: "贝壳不足").soundEffect)
    }
}

final class ActivityQueueStoreTests: XCTestCase {
    private var neutral: Date { TideDates.date(for: .music) }

    private func makeBusySave(at time: Date) -> GameState {
        var state = GameState(createdAt: time, petName: "小龟", calendar: TestCalendar.utc)
        state.lastUpdatedAt = time
        XCTAssertNil(GameRules.startJob(&state, id: "flyer", at: time, calendar: TestCalendar.utc))
        return state
    }

    func testStoreReserveAndCancelIntentsEmitToastsWithoutSound() {
        let time = neutral
        let repo = InMemorySaveRepository(.loaded(makeBusySave(at: time)))
        let store = GameStore(clock: TestClock(time), repository: repo)
        store.toasts.forEach { store.dismissToast($0.id) }
        var sounds: [SoundEffect] = []
        store.onSound = { sounds.append($0) }

        XCTAssertTrue(store.canReserve(kind: .working, id: "flyer"))
        XCTAssertEqual(store.maxReserveCount(kind: .working, id: "flyer"), 2)
        XCTAssertNil(store.reservationStatus(kind: .working, id: "flyer").blockReason)
        XCTAssertEqual(store.reservationStatus(kind: .working, id: "waiter").blockReason, .requirementNotMet)

        XCTAssertTrue(store.reserveJob(id: "flyer", count: 2))
        XCTAssertEqual(store.state?.activityQueue, [QueuedActivity(kind: .working, id: "flyer", count: 2)])
        XCTAssertEqual(store.toasts.map(\.text), ["已预约「发传单」×2"])
        XCTAssertTrue(sounds.isEmpty)
        XCTAssertEqual(
            repo.savedStates.last?.activityQueue, [QueuedActivity(kind: .working, id: "flyer", count: 2)]
        )

        XCTAssertTrue(store.cancelReservation(at: 0))
        XCTAssertEqual(store.state?.activityQueue, [])
        XCTAssertEqual(store.toasts.map(\.text), ["已预约「发传单」×2", "已取消预约「发传单」"])
        XCTAssertTrue(sounds.isEmpty)

        XCTAssertFalse(store.cancelReservation(at: 0))
        XCTAssertEqual(store.toasts.count, 2)
    }

    func testStoreReserveBlockedWhenNotBusy() {
        let time = neutral
        var saved = GameState(createdAt: time, petName: "小龟", calendar: TestCalendar.utc)
        saved.lastUpdatedAt = time
        let store = GameStore(clock: TestClock(time), repository: InMemorySaveRepository(.loaded(saved)))
        store.toasts.forEach { store.dismissToast($0.id) }

        XCTAssertFalse(store.canReserve(kind: .working, id: "flyer"))
        XCTAssertEqual(store.reservationStatus(kind: .working, id: "flyer").blockReason, .notBusy)
        XCTAssertFalse(store.reserveJob(id: "flyer"))
        XCTAssertTrue(store.state?.activityQueue.isEmpty ?? false)
        XCTAssertTrue(store.toasts.isEmpty)
    }

    func testStoreTickAutoStartsQueuedActivity() {
        let time = neutral
        var saved = makeBusySave(at: time)
        saved.activityQueue = [QueuedActivity(kind: .adventuring, id: "shoal_walk", count: 1)]
        let clock = TestClock(time)
        let store = GameStore(clock: clock, repository: InMemorySaveRepository(.loaded(saved)))
        store.toasts.forEach { store.dismissToast($0.id) }
        var sounds: [SoundEffect] = []
        store.onSound = { sounds.append($0) }

        clock.now = time.addingTimeInterval(1800)
        store.tick()
        XCTAssertEqual(store.state?.activity, .adventuring)
        XCTAssertEqual(store.state?.activityID, "shoal_walk")
        XCTAssertEqual(store.state?.activityEndAt, time.addingTimeInterval(3600))
        XCTAssertEqual(store.state?.activityTotalCount, 1)
        XCTAssertEqual(store.state?.activityRemainingCount, 0)
        XCTAssertEqual(store.state?.activityQueue, [])
        XCTAssertEqual(
            store.toasts.map(\.text),
            [
                "完成「发传单」：贝壳 +25，成长值 +8",
                "已开始预约的「浅滩漫步」",
                "点亮职业图鉴：发传单"
            ]
        )
        XCTAssertEqual(sounds, [.claim])
    }

    func testStoreTickAutoStartFailureEmitsReasonToast() {
        let time = neutral
        var saved = makeBusySave(at: time)
        saved.currency = 0
        saved.activityQueue = [QueuedActivity(kind: .studying, id: "primary_school", count: 1)]
        let clock = TestClock(time)
        let store = GameStore(clock: clock, repository: InMemorySaveRepository(.loaded(saved)))
        store.toasts.forEach { store.dismissToast($0.id) }
        var sounds: [SoundEffect] = []
        store.onSound = { sounds.append($0) }

        clock.now = time.addingTimeInterval(1800)
        store.tick()
        XCTAssertEqual(store.state?.activity, .idle)
        XCTAssertTrue(store.state?.activityQueue.isEmpty ?? false)
        XCTAssertEqual(store.state?.currency, 25)
        XCTAssertEqual(
            store.toasts.map(\.text),
            [
                "完成「发传单」：贝壳 +25，成长值 +8",
                "预约的「小学课程」未能开始（贝壳不足），预约已取消",
                "点亮职业图鉴：发传单"
            ]
        )
        XCTAssertEqual(sounds, [.claim])
    }
}
