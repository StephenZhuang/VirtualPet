import AVFoundation
import Foundation

/// 音频播放：短音效（可复用播放器）+ BGM 循环；`.ambient` 会话（尊重静音键、与其他音频混音）
final class AudioController: @unchecked Sendable {
    // AVAudioPlayer 的 play() / prepareToPlay() 会同步启动音频硬件，主线程调用触发运行时 Hang Risk 诊断，故全部操作收敛到后台串行队列
    private let queue = DispatchQueue(label: "com.onsoft.VirtualPet.audio", qos: .userInitiated)
    private var sfxPlayers: [SoundEffect: AVAudioPlayer] = [:]
    private var bgmPlayer: AVAudioPlayer?
    private var soundEnabled = true
    private var bgmEnabled = true
    private var isSessionConfigured = false
    private var isForeground = true

    // MARK: - Settings

    func applySettings(_ settings: GameSettings) {
        queue.async { [self] in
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
    }

    // MARK: - Playback

    func play(_ effect: SoundEffect) {
        queue.async { [self] in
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
    }

    // MARK: - Lifecycle

    func handleBackground() {
        queue.async { [self] in
            isForeground = false
            bgmPlayer?.pause()
        }
    }

    func handleForeground() {
        queue.async { [self] in
            isForeground = true
            if bgmEnabled {
                startBGMIfNeeded()
            }
        }
    }

    // MARK: - BGM（以下私有方法仅在 queue 上调用）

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
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        } catch {
            return
        }
        isSessionConfigured = true
        Task {
            try? await session.activate(options: [])
        }
    }
}
