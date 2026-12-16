import XCTest
@testable import VirtualPet

nonisolated final class InMemorySettingsRepository: SettingsRepository {
    var settings: GameSettings
    private(set) var saveCount = 0

    init(_ settings: GameSettings = GameSettings()) {
        self.settings = settings
    }

    func load() -> GameSettings { settings }

    func save(_ settings: GameSettings) {
        self.settings = settings
        saveCount += 1
    }
}

final class SettingsStoreTests: XCTestCase {
    func testDefaultsAreOn() {
        let store = SettingsStore(repository: InMemorySettingsRepository())
        XCTAssertTrue(store.settings.soundEnabled)
        XCTAssertTrue(store.settings.bgmEnabled)
    }

    func testTogglesPersistImmediately() {
        let repo = InMemorySettingsRepository()
        let store = SettingsStore(repository: repo)

        store.setSoundEnabled(false)
        XCTAssertFalse(store.settings.soundEnabled)
        XCTAssertFalse(repo.settings.soundEnabled)
        XCTAssertTrue(repo.settings.bgmEnabled)
        XCTAssertEqual(repo.saveCount, 1)

        store.setBGMEnabled(false)
        XCTAssertFalse(repo.settings.bgmEnabled)
        XCTAssertEqual(repo.saveCount, 2)

        // 设置为相同值不重复落盘
        store.setBGMEnabled(false)
        store.setSoundEnabled(false)
        XCTAssertEqual(repo.saveCount, 2)
    }

    func testRestoredFromRepository() {
        let repo = InMemorySettingsRepository(GameSettings(soundEnabled: false, bgmEnabled: false))
        let store = SettingsStore(repository: repo)
        XCTAssertFalse(store.settings.soundEnabled)
        XCTAssertFalse(store.settings.bgmEnabled)
    }

    func testResetSaveKeepsSettings() {
        let clock = TestClock(Date(timeIntervalSince1970: 1_800_000_000))
        let store = GameStore(clock: clock, repository: InMemorySaveRepository(.empty))
        let settingsStore = SettingsStore(repository: InMemorySettingsRepository())
        XCTAssertTrue(store.completeOnboarding(name: "小龟"))
        settingsStore.setSoundEnabled(false)
        settingsStore.setBGMEnabled(false)

        XCTAssertTrue(store.resetSave())
        XCTAssertNil(store.state)
        XCTAssertFalse(settingsStore.settings.soundEnabled)
        XCTAssertFalse(settingsStore.settings.bgmEnabled)
    }

    func testUserDefaultsRepositoryRoundTrip() {
        let suite = "virtualpet.tests.settings.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let repo = UserDefaultsSettingsRepository(defaults: defaults)

        // 键不存在时默认开启
        XCTAssertEqual(repo.load(), GameSettings())

        repo.save(GameSettings(soundEnabled: false, bgmEnabled: true))
        let reloaded = UserDefaultsSettingsRepository(defaults: defaults).load()
        XCTAssertEqual(reloaded, GameSettings(soundEnabled: false, bgmEnabled: true))
        XCTAssertNotNil(defaults.object(forKey: UserDefaultsSettingsRepository.soundEnabledKey))
        XCTAssertNotNil(defaults.object(forKey: UserDefaultsSettingsRepository.bgmEnabledKey))
    }
}
