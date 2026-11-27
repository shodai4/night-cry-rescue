import AVFoundation
import Foundation
import MediaPlayer

/// 音を流す。画面を消しても、ポケットの中でも続く。
/// 音源はアプリの中だけ。外へ取りに行かない。
@MainActor
final class SoundEngine: ObservableObject {
    @Published private(set) var soundID: SoundID?
    @Published private(set) var isPlaying = false
    @Published private(set) var isPaused = false
    @Published private(set) var endDate: Date?
    @Published private(set) var isFadingOut = false
    @Published var errorMessage: String?

    @Published var volume: Double {
        didSet {
            defaults.set(volume, forKey: Self.volumeKey)
            applyVolume()
        }
    }

    private var player: AVAudioPlayer?
    /// 切り替えの途中で、まだ薄く鳴っている前の音
    private var leftovers: [AVAudioPlayer] = []
    private var scheduleTask: Task<Void, Never>?
    private var currentGain: Float = 1
    private let defaults: UserDefaults
    private var observers: [NSObjectProtocol] = []

    static let volumeKey = "ncr.volume"
    /// 流しはじめの、ごく短い立ち上がり
    static let fadeIn: TimeInterval = 2.0
    /// 手で止めるときの余韻
    static let manualFadeOut: TimeInterval = 2.5

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.volume = defaults.object(forKey: Self.volumeKey) as? Double ?? 0.7
        configureRemoteCommands()
        observeAudioSession()
    }

    // MARK: - 再生

    func toggle(_ sound: RescueSound, minutes: Int?) {
        if isPlaying, soundID == sound.id {
            stop()
        } else if isPaused, soundID == sound.id {
            resume()
        } else {
            play(sound, minutes: minutes)
        }
    }

    func play(_ sound: RescueSound, minutes: Int?) {
        scheduleTask?.cancel()
        scheduleTask = nil
        // 前の音は、短く薄れさせながら重ねる（ぶつっと切らない）
        retireCurrent(fade: 0.45)
        isFadingOut = false
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)

            guard let url = Self.soundURL(for: sound) else {
                errorMessage = "音源が見つかりませんでした。"
                return
            }

            let player = try AVAudioPlayer(contentsOf: url)
            player.numberOfLoops = -1
            player.volume = 0
            player.prepareToPlay()
            guard player.play() else {
                errorMessage = "音を出せませんでした。"
                return
            }
            player.setVolume(Float(volume) * sound.gain, fadeDuration: Self.fadeIn)

            self.player = player
            currentGain = sound.gain
            soundID = sound.id
            isPlaying = true
            isPaused = false
            isFadingOut = false
            endDate = OffTimer.endDate(start: Date(), minutes: minutes)
            errorMessage = nil
            updateNowPlaying(sound)
            scheduleOffTimer()
        } catch {
            errorMessage = "音を出せませんでした。"
        }
    }

    /// 手で止める。少しずつ下げてから消す。
    func stop() {
        scheduleTask?.cancel()
        scheduleTask = nil
        guard let player else {
            finishStop()
            return
        }
        isFadingOut = true
        player.setVolume(0, fadeDuration: Self.manualFadeOut)
        scheduleTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(Self.manualFadeOut * 1_000_000_000))
            guard let self, !Task.isCancelled else { return }
            self.finishStop()
        }
    }

    func pause() {
        guard let player, isPlaying else { return }
        player.pause()
        isPlaying = false
        isPaused = true
        updateNowPlayingRate(0)
    }

    func resume() {
        guard let player, isPaused else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        player.play()
        isPlaying = true
        isPaused = false
        updateNowPlayingRate(1)
        if endDate == nil {
            scheduleTask?.cancel()
            scheduleTask = nil
        }
    }

    func isPlayingSound(_ id: SoundID) -> Bool {
        isPlaying && soundID == id
    }

    /// 音源はバンドルの Sounds フォルダ。念のため、平らに置かれた場合も探す。
    static func soundURL(for sound: RescueSound) -> URL? {
        Bundle.main.url(forResource: sound.fileName, withExtension: sound.fileExtension, subdirectory: "Sounds")
            ?? Bundle.main.url(forResource: sound.fileName, withExtension: sound.fileExtension)
    }

    func remainingSeconds(now: Date = Date()) -> TimeInterval? {
        OffTimer.remaining(endDate: endDate, now: now)
    }

    func clearError() {
        errorMessage = nil
    }

    // MARK: - オフタイマー

    private func scheduleOffTimer() {
        scheduleTask?.cancel()
        guard let end = endDate else { return }
        let fadeStart = OffTimer.fadeStartDate(end: end)
        scheduleTask = Task { [weak self] in
            let wait = fadeStart.timeIntervalSinceNow
            if wait > 0 {
                try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            }
            guard let self, !Task.isCancelled, self.player != nil else { return }
            self.beginFadeOut()
            try? await Task.sleep(nanoseconds: UInt64(OffTimer.fadeDuration * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self.finishStop()
        }
    }

    private func beginFadeOut() {
        isFadingOut = true
        player?.setVolume(0, fadeDuration: OffTimer.fadeDuration)
        updateNowPlayingRate(0)
    }

    private func finishStop() {
        player?.stop()
        player = nil
        cleanupLeftovers()
        isPlaying = false
        isPaused = false
        isFadingOut = false
        endDate = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// いまの音を、フェードさせながら手放す。すぐ止めないので、継ぎ目が鳴らない。
    private func retireCurrent(fade: TimeInterval) {
        guard let old = player else { return }
        old.setVolume(0, fadeDuration: fade)
        leftovers.append(old)
        let wait = UInt64((fade + 0.1) * 1_000_000_000)
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: wait)
            self?.cleanupLeftovers()
        }
        player = nil
        isPlaying = false
        isPaused = false
        endDate = nil
    }

    private func cleanupLeftovers() {
        for item in leftovers {
            item.stop()
        }
        leftovers.removeAll()
    }

    // MARK: - 音量

    private func applyVolume() {
        guard let player, !isFadingOut, player.isPlaying else { return }
        player.setVolume(Float(volume) * currentGain, fadeDuration: 0.3)
    }

    // MARK: - 割り込み（電話・アラーム・イヤホン抜き）

    private func observeAudioSession() {
        let center = NotificationCenter.default
        let session = AVAudioSession.sharedInstance()

        observers.append(
            center.addObserver(
                forName: AVAudioSession.interruptionNotification,
                object: session,
                queue: .main
            ) { [weak self] note in
                let info = note.userInfo
                Task { @MainActor in
                    self?.handleInterruption(info)
                }
            }
        )

        observers.append(
            center.addObserver(
                forName: AVAudioSession.routeChangeNotification,
                object: session,
                queue: .main
            ) { [weak self] note in
                guard
                    let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                    let reason = AVAudioSession.RouteChangeReason(rawValue: raw)
                else { return }
                Task { @MainActor in
                    // イヤホンが抜けたら、いきなり大音量にならないよう止める
                    if reason == .oldDeviceUnavailable {
                        self?.stop()
                    }
                }
            }
        )
    }

    private func handleInterruption(_ info: [AnyHashable: Any]?) {
        guard
            let raw = info?[AVAudioSessionInterruptionTypeKey] as? UInt,
            let type = AVAudioSession.InterruptionType(rawValue: raw)
        else { return }

        switch type {
        case .began:
            if isPlaying { pause() }
        case .ended:
            let rawOptions = info?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let options = AVAudioSession.InterruptionOptions(rawValue: rawOptions)
            if options.contains(.shouldResume) { resume() }
        @unknown default:
            break
        }
    }

    // MARK: - ロック画面

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = true
        center.pauseCommand.isEnabled = true
        center.stopCommand.isEnabled = true

        center.playCommand.addTarget { [weak self] _ -> MPRemoteCommandHandlerStatus in
            Task { @MainActor in self?.resume() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ -> MPRemoteCommandHandlerStatus in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.stopCommand.addTarget { [weak self] _ -> MPRemoteCommandHandlerStatus in
            Task { @MainActor in self?.stop() }
            return .success
        }
    }

    private func updateNowPlaying(_ sound: RescueSound) {
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: sound.title,
            MPMediaItemPropertyArtist: "よるレスキュー",
            MPNowPlayingInfoPropertyPlaybackRate: 1.0,
            MPNowPlayingInfoPropertyIsLiveStream: true,
        ]
    }

    private func updateNowPlayingRate(_ rate: Double) {
        guard var info = MPNowPlayingInfoCenter.default().nowPlayingInfo else { return }
        info[MPNowPlayingInfoPropertyPlaybackRate] = rate
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
