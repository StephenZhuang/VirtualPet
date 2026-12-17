import AVFoundation
import Foundation

/// 音频播放：短音效（可复用播放器）+ BGM 循环；`.ambient` 会话（尊重静音键、与其他音频混音）
final class AudioController {
    private var sfxPlayers: [SoundEffect: AVAudioPlayer] = [:]
    private var bgmPlayer: AVAudioPlayer?
    private var soundEnabled = true
    private var bgmEnabled = true
    private var isSessionConfigured = false
    private var isForeground = true

    // MARK: - Settings

    func applySettings(_ settings: GameSettings) {
        soundEnabled = settings.soundEnabled
        let wasBGMEnabled = bgmEnabled
        bgmEnabled = settings.bgmEnabled
        if bgmEnabled {
            if !wasBGMEnabled || bgmPlayer == nil {
                startBGMIfNeeded()
            }
        } else {
            bgmPlayer?.stop()
        }
    }

    // MARK: - Playback

    func play(_ effect: SoundEffect) {
        guard soundEnabled else { return }
        configureSessionIfNeeded()
        if let player = sfxPlayers[effect] {
            player.currentTime = 0
            player.play()
            return
        }
        guard let url = Bundle.main.url(forResource: effect.resourceName, withExtension: "m4a"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.prepareToPlay()
        sfxPlayers[effect] = player
        player.play()
    }

    // MARK: - Lifecycle

    func handleBackground() {
        isForeground = false
        bgmPlayer?.pause()
    }

    func handleForeground() {
        isForeground = true
        if bgmEnabled {
            startBGMIfNeeded()
        }
    }

    // MARK: - BGM

    private func startBGMIfNeeded() {
        guard isForeground else { return }
        if bgmPlayer == nil {
            configureSessionIfNeeded()
            guard let url = Bundle.main.url(forResource: "bgm_main", withExtension: "m4a"),
                  let player = try? AVAudioPlayer(contentsOf: url) else { return }
            player.numberOfLoops = -1
            player.volume = 0.35
            player.prepareToPlay()
            bgmPlayer = player
        }
        bgmPlayer?.play()
    }

    private func configureSessionIfNeeded() {
        guard !isSessionConfigured else { return }
        isSessionConfigured = true
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        Task {
            try? await session.activate(options: [])
        }
    }
}
