import XCTest
@testable import VirtualPet

final class GameStoreTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    func testEmptyRepositoryStartsWithoutStateAndRequiresValidName() {
        let repo = InMemorySaveRepository(.empty)
        let store = GameStore(clock: TestClock(base), repository: repo)
        XCTAssertNil(store.state)
        XCTAssertFalse(store.completeOnboarding(name: "   "))
        XCTAssertNil(store.state)
        XCTAssertTrue(repo.savedStates.isEmpty)
        XCTAssertTrue(store.completeOnboarding(name: " 团团 "))
        XCTAssertEqual(store.state?.petName, "团团")
        XCTAssertEqual(store.state?.currency, 100)
        XCTAssertEqual(store.state?.lastUpdatedAt, base)
        XCTAssertEqual(repo.savedStates.last?.petName, "团团")
    }

    func testLoadAppliesOfflineSettlementAndPersists() {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.lastUpdatedAt = base
        let repo = InMemorySaveRepository(.loaded(saved))
        let clock = TestClock(base.addingTimeInterval(3600))
        let store = GameStore(clock: clock, repository: repo)
        XCTAssertEqual(store.state?.stats.satiety ?? 0, 76, accuracy: 0.0001)
        XCTAssertEqual(store.state?.stats.mood ?? 0, 77, accuracy: 0.0001)
        XCTAssertEqual(store.state?.lastUpdatedAt, clock.now)
        XCTAssertEqual(repo.savedStates.last?.lastUpdatedAt, clock.now)
    }

    func testTickAdvancesOnlineWithoutFloorAndPersists() {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.lastUpdatedAt = base
        saved.stats.satiety = 5
        let repo = InMemorySaveRepository(.loaded(saved))
        let clock = TestClock(base)
        let store = GameStore(clock: clock, repository: repo)
        clock.now = base.addingTimeInterval(3600)
        store.tick()
        XCTAssertEqual(store.state?.stats.satiety ?? 0, 1, accuracy: 0.0001)
        XCTAssertEqual(store.state?.lastUpdatedAt, clock.now)
        XCTAssertEqual(repo.savedStates.last?.lastUpdatedAt, clock.now)
    }

    func testClockRollbackOnTickResetsTimestampWithoutDecay() {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.lastUpdatedAt = base.addingTimeInterval(3600)
        let repo = InMemorySaveRepository(.loaded(saved))
        let clockEarlier = TestClock(base)
        let store = GameStore(clock: clockEarlier, repository: repo)
        XCTAssertEqual(store.state?.stats, PetStats())
        XCTAssertEqual(store.state?.lastUpdatedAt, base)
        clockEarlier.now = base.addingTimeInterval(-10)
        store.tick()
        XCTAssertEqual(store.state?.stats, PetStats())
        XCTAssertEqual(store.state?.lastUpdatedAt, base.addingTimeInterval(-10))
    }

    func testClockRollbackOnTickRefreshesDailyState() {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.lastUpdatedAt = base
        saved.daily.taskProgress["feed_twice"] = 1
        let repo = InMemorySaveRepository(.loaded(saved))
        let clock = TestClock(base)
        let store = GameStore(clock: clock, repository: repo)
        let earlier = base.addingTimeInterval(-86400)
        clock.now = earlier
        store.tick()
        XCTAssertEqual(store.state?.lastUpdatedAt, earlier)
        XCTAssertEqual(store.state?.stats, PetStats())
        XCTAssertEqual(store.state?.daily.date, GameRules.dayKey(for: earlier))
        XCTAssertEqual(store.state?.daily.commissionIDs, DailyCommissionCatalog.commissionIDs(for: earlier))
        XCTAssertTrue(store.state?.daily.taskProgress.isEmpty ?? false)
    }

    func testForegroundUsesOfflineFloorWhileTickUsesOnlineRules() {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.lastUpdatedAt = base
        saved.stats.satiety = 12
        let repo = InMemorySaveRepository(.loaded(saved))
        let clock = TestClock(base)
        let store = GameStore(clock: clock, repository: repo)
        clock.now = base.addingTimeInterval(3600)
        store.handleForeground()
        XCTAssertEqual(store.state?.stats.satiety ?? 0, 10, accuracy: 0.0001)
        XCTAssertEqual(store.state?.lastUpdatedAt, clock.now)
        XCTAssertEqual(repo.savedStates.last?.stats.satiety ?? 0, 10, accuracy: 0.0001)
    }

    func testTickIsIgnoredWhileInBackgroundUntilForegroundSettles() {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.lastUpdatedAt = base
        saved.stats.satiety = 12
        let repo = InMemorySaveRepository(.loaded(saved))
        let clock = TestClock(base)
        let store = GameStore(clock: clock, repository: repo)
        store.handleBackground()
        clock.now = base.addingTimeInterval(3600)
        store.tick()
        XCTAssertEqual(store.state?.stats, saved.stats)
        XCTAssertEqual(store.state?.lastUpdatedAt, base)
        store.handleForeground()
        XCTAssertEqual(store.state?.stats.satiety ?? 0, 10, accuracy: 0.0001)
        XCTAssertEqual(store.state?.lastUpdatedAt, clock.now)
        XCTAssertEqual(repo.savedStates.last?.stats.satiety ?? 0, 10, accuracy: 0.0001)
    }

    func testCareAndPurchaseIntentsFlowThroughRules() {
        let repo = InMemorySaveRepository(.empty)
        let clock = TestClock(base)
        let store = GameStore(clock: clock, repository: repo)
        XCTAssertTrue(store.completeOnboarding(name: "小龟"))
        XCTAssertTrue(store.buyConsumable(itemID: "soap"))
        XCTAssertEqual(store.state?.currency, 94)
        XCTAssertTrue(store.bath(itemID: "soap"))
        XCTAssertEqual(store.state?.stats.cleanliness, 100)
        XCTAssertEqual(store.state?.growthXp, 10)
        XCTAssertFalse(store.bath(itemID: "soap"))
        XCTAssertEqual(store.state?.growthXp, 10)

        XCTAssertTrue(store.greet())
        XCTAssertEqual(store.state?.growthXp, 12)
        XCTAssertTrue(store.buyDecoration(itemID: "shell_wind_chime"))
        XCTAssertFalse(store.buyDecoration(itemID: "shell_wind_chime"))
        XCTAssertEqual(store.state?.ownedDecorations, ["shell_wind_chime"])
        XCTAssertTrue(store.sleep())
        XCTAssertEqual(store.state?.activity, .sleeping)
        XCTAssertFalse(store.greet())
        XCTAssertTrue(store.wake())
        XCTAssertEqual(store.state?.growthXp, 15)
    }

    func testCorruptedAndUnsupportedSaveHandling() {
        let corruptedRepo = InMemorySaveRepository(.corrupted(backupURL: nil))
        let corruptedStore = GameStore(clock: TestClock(base), repository: corruptedRepo)
        XCTAssertNil(corruptedStore.state)
        XCTAssertFalse(corruptedStore.isBlocked)
        XCTAssertNotNil(corruptedStore.notice)
        corruptedStore.clearNotice()
        XCTAssertNil(corruptedStore.notice)

        let blockedRepo = InMemorySaveRepository(.unsupportedVersion(2))
        let blockedStore = GameStore(clock: TestClock(base), repository: blockedRepo)
        XCTAssertNil(blockedStore.state)
        XCTAssertTrue(blockedStore.isBlocked)
        XCTAssertFalse(blockedStore.completeOnboarding(name: "小龟"))
        XCTAssertNil(blockedStore.state)
        XCTAssertTrue(blockedRepo.savedStates.isEmpty)
    }

    func testMutateAdvancesOnlineTimeBeforeFailedActionAndPersists() {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.lastUpdatedAt = base
        let repo = InMemorySaveRepository(.loaded(saved))
        let clock = TestClock(base)
        let store = GameStore(clock: clock, repository: repo)
        clock.now = base.addingTimeInterval(3600)
        XCTAssertFalse(store.bath(itemID: "soap")) // 无库存，动作失败
        XCTAssertEqual(store.state?.stats.satiety ?? 0, 76, accuracy: 0.0001)
        XCTAssertEqual(store.state?.stats.cleanliness ?? 0, 77, accuracy: 0.0001)
        XCTAssertEqual(store.state?.growthXp, 0)
        XCTAssertEqual(store.state?.lastUpdatedAt, clock.now)
        XCTAssertEqual(repo.savedStates.last?.lastUpdatedAt, clock.now)
    }

    func testForegroundRestoresTickAfterOnboarding() {
        let repo = InMemorySaveRepository(.empty)
        let clock = TestClock(base)
        let store = GameStore(clock: clock, repository: repo)
        store.handleBackground()
        store.handleForeground()
        XCTAssertTrue(store.completeOnboarding(name: "小龟"))
        clock.now = base.addingTimeInterval(3600)
        store.tick()
        XCTAssertEqual(store.state?.stats.satiety ?? 0, 76, accuracy: 0.0001)
        XCTAssertEqual(store.state?.lastUpdatedAt, clock.now)
    }

    func testMutateResetsTimestampOnClockRollbackWithoutDecay() {
        let repo = InMemorySaveRepository(.empty)
        let clock = TestClock(base)
        let store = GameStore(clock: clock, repository: repo)
        XCTAssertTrue(store.completeOnboarding(name: "小龟"))
        clock.now = base.addingTimeInterval(-10)
        XCTAssertTrue(store.greet())
        XCTAssertEqual(store.state?.stats.satiety, 80)
        XCTAssertEqual(store.state?.stats.mood, 85)
        XCTAssertEqual(store.state?.growthXp, 2)
        XCTAssertEqual(store.state?.lastUpdatedAt, clock.now)
    }

    func testSaveFailureShowsToastOnceUntilSaveSucceedsAgain() {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.lastUpdatedAt = base
        let repo = InMemorySaveRepository(.loaded(saved))
        let clock = TestClock(base)
        let store = GameStore(clock: clock, repository: repo)
        repo.failsSave = true
        clock.now = base.addingTimeInterval(10)
        store.tick()
        XCTAssertEqual(store.toasts.filter { $0.text == "存档保存失败" }.count, 1)

        clock.now = base.addingTimeInterval(20)
        store.tick()
        XCTAssertEqual(store.toasts.filter { $0.text == "存档保存失败" }.count, 1)

        repo.failsSave = false
        clock.now = base.addingTimeInterval(30)
        store.tick()
        repo.failsSave = true
        clock.now = base.addingTimeInterval(40)
        store.tick()
        XCTAssertEqual(store.toasts.filter { $0.text == "存档保存失败" }.count, 2)
    }

    func testTickThrottlesPersistWithoutEvents() {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.lastUpdatedAt = base
        let repo = InMemorySaveRepository(.loaded(saved))
        let clock = TestClock(base)
        let store = GameStore(clock: clock, repository: repo)
        let savedCountAfterLoad = repo.savedStates.count

        for second in 1...9 {
            clock.now = base.addingTimeInterval(TimeInterval(second))
            store.tick()
        }
        XCTAssertEqual(repo.savedStates.count, savedCountAfterLoad)
        XCTAssertEqual(store.state?.lastUpdatedAt, base.addingTimeInterval(9))

        clock.now = base.addingTimeInterval(10)
        store.tick()
        XCTAssertEqual(repo.savedStates.count, savedCountAfterLoad + 1)
        XCTAssertEqual(repo.savedStates.last?.lastUpdatedAt, clock.now)
    }

    func testTickPersistsImmediatelyWhenProgressEventsOccur() {
        let repo = InMemorySaveRepository(.empty)
        let clock = TestClock(base)
        let store = GameStore(
            clock: clock, repository: repo, random: StubRandomSource([20, 0])
        )
        XCTAssertTrue(store.completeOnboarding(name: "小龟"))
        XCTAssertTrue(store.startJob(id: "flyer"))
        let savedCountBefore = repo.savedStates.count

        clock.now = base.addingTimeInterval(1800)
        store.tick()
        XCTAssertEqual(repo.savedStates.count, savedCountBefore + 1)
        XCTAssertEqual(repo.savedStates.last?.counters.work, 1)
    }

    func testStoreExposesBatchMaxCountsAndStartsWithChosenCount() {
        let saved = GameState(createdAt: base, petName: "小龟")
        let store = GameStore(clock: TestClock(base), repository: InMemorySaveRepository(.loaded(saved)))
        XCTAssertEqual(store.maxJobCount(id: "flyer"), 3)
        XCTAssertEqual(store.maxJobCount(id: "nope"), 0)
        XCTAssertEqual(store.maxAdventureCount(id: "shoal_walk"), 6)
        XCTAssertEqual(store.maxCourseCount(id: "primary_school"), 1)
        XCTAssertEqual(store.maxCourseCount(id: "middle_school"), 0)
        XCTAssertFalse(store.canCancelRemainingActivity)

        XCTAssertFalse(store.startJob(id: "flyer", count: 0))
        XCTAssertEqual(store.state?.activity, .idle)
        XCTAssertEqual(store.state?.activityTotalCount, 0)
        XCTAssertEqual(store.state?.activityRemainingCount, 0)
        XCTAssertFalse(store.startJob(id: "flyer", count: 4))
        XCTAssertEqual(store.state?.activity, .idle)
        XCTAssertEqual(store.state?.activityTotalCount, 0)
        XCTAssertEqual(store.state?.activityRemainingCount, 0)

        XCTAssertTrue(store.startJob(id: "flyer", count: 3))
        XCTAssertEqual(store.state?.activity, .working)
        XCTAssertEqual(store.state?.activityID, "flyer")
        XCTAssertEqual(store.state?.activityEndAt, base.addingTimeInterval(1800))
        XCTAssertEqual(store.state?.activityTotalCount, 3)
        XCTAssertEqual(store.state?.activityRemainingCount, 2)
        XCTAssertTrue(store.canCancelRemainingActivity)
        XCTAssertFalse(store.startJob(id: "flyer"))
        XCTAssertEqual(store.state?.activityTotalCount, 3)
        XCTAssertEqual(store.state?.activityRemainingCount, 2)
    }

    func testStoreBatchCourseAndAdventureCounts() {
        let store = GameStore(clock: TestClock(base), repository: InMemorySaveRepository(.empty))
        XCTAssertTrue(store.completeOnboarding(name: "小龟"))
        XCTAssertEqual(store.maxAdventureCount(id: "shoal_walk"), 6)
        XCTAssertTrue(store.startAdventure(id: "shoal_walk", count: 2))
        XCTAssertEqual(store.state?.activity, .adventuring)
        XCTAssertEqual(store.state?.activityID, "shoal_walk")
        XCTAssertEqual(store.state?.activityEndAt, base.addingTimeInterval(1800))
        XCTAssertEqual(store.state?.activityTotalCount, 2)
        XCTAssertEqual(store.state?.activityRemainingCount, 1)
        XCTAssertTrue(store.canCancelRemainingActivity)

        var saved = GameState(createdAt: base, petName: "小龟")
        saved.education = .primary
        saved.attributes.intelligence = 16
        saved.currency = 280
        let courseStore = GameStore(
            clock: TestClock(base), repository: InMemorySaveRepository(.loaded(saved))
        )
        XCTAssertEqual(courseStore.maxCourseCount(id: "middle_school"), 2)
        XCTAssertTrue(courseStore.startCourse(id: "middle_school", count: 2))
        XCTAssertEqual(courseStore.state?.activity, .studying)
        XCTAssertEqual(courseStore.state?.activityID, "middle_school")
        XCTAssertEqual(courseStore.state?.activityEndAt, base.addingTimeInterval(1800))
        XCTAssertEqual(courseStore.state?.activityTotalCount, 2)
        XCTAssertEqual(courseStore.state?.activityRemainingCount, 1)
        XCTAssertEqual(courseStore.maxCourseCount(id: "middle_school"), 0)
    }

    func testStoreCancelRemainingActivityEmitsToastAndPersists() {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.activity = .working
        saved.activityID = "flyer"
        saved.activityEndAt = base.addingTimeInterval(1800)
        saved.activityTotalCount = 3
        saved.activityRemainingCount = 2
        saved.lastUpdatedAt = base
        let repo = InMemorySaveRepository(.loaded(saved))
        let store = GameStore(clock: TestClock(base), repository: repo)
        var sounds: [SoundEffect] = []
        store.onSound = { sounds.append($0) }
        XCTAssertTrue(store.canCancelRemainingActivity)
        let savedCountBefore = repo.savedStates.count

        XCTAssertTrue(store.cancelRemainingActivity())
        XCTAssertEqual(store.state?.activity, .working)
        XCTAssertEqual(store.state?.activityID, "flyer")
        XCTAssertEqual(store.state?.activityEndAt, base.addingTimeInterval(1800))
        XCTAssertEqual(store.state?.activityTotalCount, 1)
        XCTAssertEqual(store.state?.activityRemainingCount, 0)
        XCTAssertEqual(store.toasts.map(\.text), ["已取消剩余 2 次「发传单」"])
        XCTAssertTrue(sounds.isEmpty)
        XCTAssertEqual(repo.savedStates.count, savedCountBefore + 1)
        XCTAssertEqual(repo.savedStates.last?.activityTotalCount, 1)
        XCTAssertEqual(repo.savedStates.last?.activityRemainingCount, 0)

        XCTAssertFalse(store.canCancelRemainingActivity)
        XCTAssertFalse(store.cancelRemainingActivity())
        XCTAssertEqual(store.toasts.count, 1)
    }

    func testStoreTickAdvancesBatchAndPersists() {
        let repo = InMemorySaveRepository(.empty)
        let clock = TestClock(base)
        let store = GameStore(clock: clock, repository: repo)
        XCTAssertTrue(store.completeOnboarding(name: "小龟"))
        XCTAssertEqual(store.maxJobCount(id: "flyer"), 3)
        XCTAssertTrue(store.startJob(id: "flyer", count: 3))
        XCTAssertEqual(store.state?.activityTotalCount, 3)
        XCTAssertEqual(store.state?.activityRemainingCount, 2)

        clock.now = base.addingTimeInterval(1800)
        let savedCountBefore = repo.savedStates.count
        store.tick()
        XCTAssertEqual(store.state?.activity, .working)
        XCTAssertEqual(store.state?.activityID, "flyer")
        XCTAssertEqual(store.state?.activityEndAt, base.addingTimeInterval(3600))
        XCTAssertEqual(store.state?.activityTotalCount, 3)
        XCTAssertEqual(store.state?.activityRemainingCount, 1)
        XCTAssertEqual(store.state?.currency, 125)
        XCTAssertEqual(store.state?.growthXp, 8)
        XCTAssertEqual(store.state?.counters.work, 1)
        XCTAssertEqual(repo.savedStates.count, savedCountBefore + 1)
        XCTAssertTrue(store.toasts.contains { $0.text.hasPrefix("完成「发传单」") })

        clock.now = base.addingTimeInterval(3600)
        store.tick()
        XCTAssertEqual(store.state?.activity, .working)
        XCTAssertEqual(store.state?.activityEndAt, base.addingTimeInterval(5400))
        XCTAssertEqual(store.state?.activityRemainingCount, 0)
        XCTAssertEqual(store.state?.counters.work, 2)

        clock.now = base.addingTimeInterval(5400)
        store.tick()
        XCTAssertEqual(store.state?.activity, .idle)
        XCTAssertNil(store.state?.activityID)
        XCTAssertNil(store.state?.activityEndAt)
        XCTAssertEqual(store.state?.activityTotalCount, 0)
        XCTAssertEqual(store.state?.activityRemainingCount, 0)
        XCTAssertEqual(store.state?.counters.work, 3)
        XCTAssertEqual(store.state?.jobCounts["flyer"], 3)
        XCTAssertEqual(store.state?.stats.energy ?? 1, 0, accuracy: 0.0001)
        XCTAssertEqual(store.toasts.filter { $0.text.hasPrefix("完成「发传单」") }.count, 3)
        XCTAssertEqual(repo.savedStates.last?.counters.work, 3)
        XCTAssertEqual(repo.savedStates.last?.activityTotalCount, 0)
        XCTAssertEqual(repo.savedStates.last?.activityRemainingCount, 0)
    }

    func testStoreCancelAfterUnitCompletionTargetsQueuedRemaining() {
        let repo = InMemorySaveRepository(.empty)
        let clock = TestClock(base)
        let store = GameStore(clock: clock, repository: repo)
        XCTAssertTrue(store.completeOnboarding(name: "小龟"))
        XCTAssertTrue(store.startJob(id: "flyer", count: 3))
        clock.now = base.addingTimeInterval(1800)
        store.tick()
        XCTAssertEqual(store.state?.activityRemainingCount, 1)
        XCTAssertTrue(store.canCancelRemainingActivity)

        XCTAssertTrue(store.cancelRemainingActivity())
        XCTAssertEqual(store.state?.activityEndAt, base.addingTimeInterval(3600))
        XCTAssertEqual(store.state?.activityTotalCount, 2)
        XCTAssertEqual(store.state?.activityRemainingCount, 0)
        XCTAssertEqual(store.toasts.last?.text, "已取消剩余 1 次「发传单」")

        clock.now = base.addingTimeInterval(3600)
        store.tick()
        XCTAssertEqual(store.state?.activity, .idle)
        XCTAssertEqual(store.state?.activityTotalCount, 0)
        XCTAssertEqual(store.state?.activityRemainingCount, 0)
        XCTAssertEqual(store.state?.counters.work, 2)
        XCTAssertEqual(store.state?.currency, 150)
    }

    func testStoreCancelRemainingFailsWhenBatchAlreadyFinishedByTime() {
        let repo = InMemorySaveRepository(.empty)
        let clock = TestClock(base)
        let store = GameStore(clock: clock, repository: repo)
        XCTAssertTrue(store.completeOnboarding(name: "小龟"))
        XCTAssertTrue(store.startJob(id: "flyer", count: 2))
        clock.now = base.addingTimeInterval(5400)
        XCTAssertFalse(store.cancelRemainingActivity())
        XCTAssertEqual(store.state?.activity, .idle)
        XCTAssertNil(store.state?.activityID)
        XCTAssertEqual(store.state?.activityTotalCount, 0)
        XCTAssertEqual(store.state?.activityRemainingCount, 0)
        XCTAssertEqual(store.state?.counters.work, 2)
        XCTAssertEqual(store.state?.currency, 150)
        XCTAssertEqual(store.state?.growthXp, 16)
        XCTAssertFalse(store.toasts.contains { $0.text.hasPrefix("已取消剩余") })
        XCTAssertEqual(store.toasts.filter { $0.text.hasPrefix("完成「发传单」") }.count, 2)
    }
}
