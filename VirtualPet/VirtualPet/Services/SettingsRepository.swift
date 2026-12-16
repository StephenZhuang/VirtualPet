import Foundation

/// 本地设置（独立于游戏存档，重置存档不清除）
nonisolated struct GameSettings: Equatable {
    var soundEnabled: Bool = true
    var bgmEnabled: Bool = true
}

nonisolated protocol SettingsRepository {
    func load() -> GameSettings
    func save(_ settings: GameSettings)
}

nonisolated struct UserDefaultsSettingsRepository: SettingsRepository {
    static let soundEnabledKey = "virtualpet.settings.soundEnabled"
    static let bgmEnabledKey = "virtualpet.settings.bgmEnabled"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> GameSettings {
        var settings = GameSettings()
        if defaults.object(forKey: Self.soundEnabledKey) != nil {
            settings.soundEnabled = defaults.bool(forKey: Self.soundEnabledKey)
        }
        if defaults.object(forKey: Self.bgmEnabledKey) != nil {
            settings.bgmEnabled = defaults.bool(forKey: Self.bgmEnabledKey)
        }
        return settings
    }

    func save(_ settings: GameSettings) {
        defaults.set(settings.soundEnabled, forKey: Self.soundEnabledKey)
        defaults.set(settings.bgmEnabled, forKey: Self.bgmEnabledKey)
    }
}
