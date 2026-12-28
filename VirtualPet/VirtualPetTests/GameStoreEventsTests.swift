import XCTest
@testable import VirtualPet

final class GameStoreEventsTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    func testOnboardingAndFeedEmitSoundsAndToasts() {
        let store = GameStore(clock: TestClock(base), repository: InMemorySaveRepository(.empty))
        var sounds: [SoundEffect] = []
        store.onSound = { sounds.append($0) }
        XCTAssertTrue(store.completeOnboarding(name: "小龟"))
        XCTAssertTrue(store.buyConsumable(itemID: "seaweed_seed"))
        XCTAssertEqual(sounds, [.purchase])
        XCTAssertTrue(store.feed(itemID: "seaweed_seed"))
        XCTAssertEqual(sounds, [.purchase, .feed, .claim])
        XCTAssertEqual(store.toasts.map(\.text), [
            "点亮美食图鉴：海草种子",
            "新手任务「购买食品并喂食」完成：贝壳 +15"
        ])
        XCTAssertEqual(store.state?.onboarding.step, 1)
        XCTAssertEqual(store.state?.currency, 112)
    }

    func testTickEmitsJobCompletionEventsAndDailyClaim() {
        let clock = TestClock(base)
        let store = GameStore(
            clock: clock, repository: InMemorySaveRepository(.empty), random: StubRandomSource([20, 0])
        )
        var sounds: [SoundEffect] = []
        store.onSound = { sounds.append($0) }
        XCTAssertTrue(store.completeOnboarding(name: "小龟"))
        XCTAssertTrue(store.startJob(id: "flyer"))
        XCTAssertTrue(sounds.isEmpty)

        clock.now = base.addingTimeInterval(1800)
        store.tick()
        XCTAssertEqual(store.state?.currency, 125)
        XCTAssertEqual(store.state?.counters.work, 1)
        XCTAssertEqual(store.toasts.map(\.text), [
            "完成「发传单」：贝壳 +25，成长值 +8",
            "点亮职业图鉴：发传单"
        ])
        XCTAssertEqual(sounds, [.claim])

        store.toasts.forEach { store.dismissToast($0.id) }
        XCTAssertTrue(store.canClaimDailyTask("work_once"))
        XCTAssertTrue(store.claimDailyTask(id: "work_once"))
        XCTAssertEqual(store.state?.currency, 140)
        XCTAssertEqual(store.state?.growthXp, 13)
        XCTAssertEqual(store.toasts.map(\.text), ["领取「勤奋打工龟」奖励"])
        XCTAssertEqual(sounds, [.claim, .claim])

        let toastID = store.toasts[0].id
        store.dismissToast(toastID)
        XCTAssertTrue(store.toasts.isEmpty)
    }

    func testSickBeganAndCuredEmitToastAndSound() {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.lastUpdatedAt = base
        saved.stats.health = 31
        saved.stats.satiety = 10
        saved.stats.cleanliness = 80
        let clock = TestClock(base)
        let store = GameStore(clock: clock, repository: InMemorySaveRepository(.loaded(saved)))
        XCTAssertTrue(store.toasts.isEmpty)
        XCTAssertFalse(store.isSick)
        var sounds: [SoundEffect] = []
        store.onSound = { sounds.append($0) }

        clock.now = base.addingTimeInterval(3600)
        store.tick()
        XCTAssertTrue(store.isSick)
        XCTAssertEqual(store.state?.stats.health ?? 0, 27, accuracy: 0.0001)
        XCTAssertEqual(store.toasts.map(\.text), ["宠物生病了，需要照顾"])
        XCTAssertEqual(sounds, [.sick])

        store.toasts.forEach { store.dismissToast($0.id) }
        sounds = []
        XCTAssertTrue(store.buyConsumable(itemID: "cold_medicine"))
        XCTAssertEqual(store.toasts.count, 0)
        XCTAssertTrue(store.takeMedicine())
        XCTAssertFalse(store.isSick)
        XCTAssertEqual(store.state?.stats.health, 60)
        XCTAssertEqual(store.toasts.map(\.text), ["宠物康复了"])
        XCTAssertEqual(sounds, [.purchase, .heal])
    }

    func testBreedThroughStoreEmitsGenerationAndAchievementEvents() {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.growthXp = 900
        saved.education = .university
        let store = GameStore(clock: TestClock(base), repository: InMemorySaveRepository(.loaded(saved)))
        store.toasts.forEach { store.dismissToast($0.id) }
        var sounds: [SoundEffect] = []
        store.onSound = { sounds.append($0) }

        XCTAssertTrue(store.canBreed)
        XCTAssertFalse(store.breedNextGeneration(name: "  "))
        XCTAssertEqual(store.state?.generation, 1)
        XCTAssertTrue(store.breedNextGeneration(name: " 小豆 "))
        XCTAssertEqual(store.state?.generation, 2)
        XCTAssertEqual(store.state?.petName, "小豆")
        XCTAssertEqual(store.toasts.map(\.text), [
            "达成成就「第 2 代」",
            "第 2 代诞生"
        ])
        XCTAssertEqual(sounds, [.claim, .claim])
    }

    func testFailedIntentStillEmitsProgressEventsFromElapsedTime() {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.lastUpdatedAt = base
        saved.stats.health = 31
        saved.stats.satiety = 10
        saved.stats.cleanliness = 80
        let clock = TestClock(base)
        let store = GameStore(clock: clock, repository: InMemorySaveRepository(.loaded(saved)))
        store.toasts.forEach { store.dismissToast($0.id) }
        var sounds: [SoundEffect] = []
        store.onSound = { sounds.append($0) }

        clock.now = base.addingTimeInterval(3600)
        XCTAssertFalse(store.bath(itemID: "soap"))
        XCTAssertTrue(store.isSick)
        XCTAssertEqual(store.toasts.map(\.text), ["宠物生病了，需要照顾"])
        XCTAssertEqual(sounds, [.sick])
    }

    func testResetSaveClearsStateAndAllowsNewOnboarding() {
        let repo = InMemorySaveRepository(.empty)
        let store = GameStore(clock: TestClock(base), repository: repo)
        XCTAssertTrue(store.completeOnboarding(name: "小龟"))
        XCTAssertTrue(store.buyConsumable(itemID: "soap"))
        XCTAssertNotNil(store.state)
        XCTAssertTrue(store.resetSave())
        XCTAssertNil(store.state)
        XCTAssertTrue(store.toasts.isEmpty)
        guard case .empty = repo.load() else {
            return XCTFail("重置后仓库应为空")
        }
        XCTAssertTrue(store.completeOnboarding(name: "新龟"))
        XCTAssertEqual(store.state?.petName, "新龟")
        XCTAssertEqual(store.state?.currency, 100)
    }

    func testResetSaveFailureKeepsStateAndToastsError() {
        let repo = InMemorySaveRepository(.empty)
        let store = GameStore(clock: TestClock(base), repository: repo)
        XCTAssertTrue(store.completeOnboarding(name: "小龟"))
        XCTAssertTrue(store.buyConsumable(itemID: "soap"))
        store.toasts.forEach { store.dismissToast($0.id) }
        repo.failsClear = true

        XCTAssertFalse(store.resetSave())
        XCTAssertEqual(store.state?.petName, "小龟")
        XCTAssertEqual(store.state?.inventory["soap"], 1)
        XCTAssertEqual(store.toasts.map(\.text), ["存档重置失败"])
        guard case .loaded = repo.load() else {
            return XCTFail("清档失败后仓库应保留原存档")
        }

        repo.failsClear = false
        XCTAssertTrue(store.resetSave())
        XCTAssertNil(store.state)
        guard case .empty = repo.load() else {
            return XCTFail("重试成功后仓库应为空")
        }
    }

    func testBlockedStoreCannotResetOrMutate() {
        let repo = InMemorySaveRepository(.unsupportedVersion(2))
        let store = GameStore(clock: TestClock(base), repository: repo)
        XCTAssertTrue(store.isBlocked)
        XCTAssertNotNil(store.notice)
        XCTAssertFalse(store.resetSave())
        XCTAssertFalse(store.greet())
        XCTAssertFalse(store.completeOnboarding(name: "小龟"))
        XCTAssertNil(store.state)
    }

    func testHasClaimableTaskRewardTracksCompletionClaimAndReset() {
        let clock = TestClock(base)
        let store = GameStore(
            clock: clock, repository: InMemorySaveRepository(.empty), random: StubRandomSource([20, 0])
        )
        XCTAssertFalse(store.hasClaimableTaskReward)
        XCTAssertTrue(store.completeOnboarding(name: "小龟"))
        XCTAssertFalse(store.hasClaimableTaskReward)

        XCTAssertTrue(store.startJob(id: "flyer"))
        clock.now = base.addingTimeInterval(1800)
        store.tick()
        XCTAssertTrue(store.hasClaimableTaskReward)

        XCTAssertTrue(store.claimDailyTask(id: "work_once"))
        XCTAssertFalse(store.hasClaimableTaskReward)

        XCTAssertTrue(store.resetSave())
        XCTAssertFalse(store.hasClaimableTaskReward)
    }

    func testClaimCommissionAndWeeklyGoalEmitToastAndSound() {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.lastUpdatedAt = base
        // GameStore 按系统当前日历取日 / 周键：这里同样用默认日历推导，避免硬编码日期跨时区失效
        saved.daily = DailyState(
            date: GameRules.dayKey(for: base),
            commissionIDs: ["part_time"],
            commissionProgress: ["part_time": 2]
        )
        saved.weekly = WeeklyState(
            weekKey: GameRules.weekKey(for: base),
            progress: ["weekly_work": 15]
        )
        let store = GameStore(clock: TestClock(base), repository: InMemorySaveRepository(.loaded(saved)))
        store.toasts.forEach { store.dismissToast($0.id) }
        var sounds: [SoundEffect] = []
        store.onSound = { sounds.append($0) }

        XCTAssertTrue(store.hasClaimableTaskReward)
        XCTAssertTrue(store.canClaimCommission("part_time"))
        XCTAssertTrue(store.claimCommission(id: "part_time"))
        XCTAssertEqual(store.state?.currency, 130)
        XCTAssertEqual(store.state?.growthXp, 8)
        XCTAssertEqual(store.toasts.map(\.text), ["领取「兼职日」奖励"])
        XCTAssertEqual(sounds, [.claim])
        XCTAssertFalse(store.canClaimCommission("part_time"))
        XCTAssertTrue(store.hasClaimableTaskReward)

        store.toasts.forEach { store.dismissToast($0.id) }
        XCTAssertTrue(store.canClaimWeeklyGoal("weekly_work"))
        XCTAssertTrue(store.claimWeeklyGoal(id: "weekly_work"))
        XCTAssertEqual(store.state?.currency, 190)
        XCTAssertEqual(store.state?.growthXp, 23)
        XCTAssertEqual(store.toasts.map(\.text), ["领取「完成 15 次打工」奖励"])
        XCTAssertEqual(sounds, [.claim, .claim])
        XCTAssertFalse(store.hasClaimableTaskReward)
    }

    func testAdventureCompletedToastIncludesDropOnlyWhenPresent() {
        XCTAssertEqual(
            GameEvent.adventureCompleted(locationID: "shoal_walk", shells: 10, growth: 5, dropID: "").toastText,
            "「浅滩漫步」归来：贝壳 +10，成长值 +5"
        )
        XCTAssertEqual(
            GameEvent.adventureCompleted(
                locationID: "shoal_walk", shells: 10, growth: 5, dropID: "seaweed_seed"
            ).toastText,
            "「浅滩漫步」归来：贝壳 +10，成长值 +5，带回 海草种子"
        )
    }
}
