import Foundation
import Observation

@Observable
final class SettingsStore {
    private(set) var settings: GameSettings
    @ObservationIgnored private let repository: SettingsRepository

    init(repository: SettingsRepository = UserDefaultsSettingsRepository()) {
        self.repository = repository
        settings = repository.load()
    }

    func setSoundEnabled(_ enabled: Bool) {
        guard settings.soundEnabled != enabled else { return }
        settings.soundEnabled = enabled
        repository.save(settings)
    }

    func setBGMEnabled(_ enabled: Bool) {
        guard settings.bgmEnabled != enabled else { return }
        settings.bgmEnabled = enabled
        repository.save(settings)
    }
}
