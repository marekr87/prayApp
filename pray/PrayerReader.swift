import AVFoundation
import MediaPlayer
import Observation

/// Reads the prayers aloud with a voice of the system – on the device, without the internet.
/// After a step is read, the prayer moves on by itself, so one can pray without looking.
@MainActor
@Observable
final class PrayerReader: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = PrayerReader()

    private let synthesizer = AVSpeechSynthesizer()
    /// Called when a text has been read to the end (not when reading was stopped)
    private var onFinish: (() -> Void)?
    /// The text being read now. The end of an earlier one (stopped when moving on by hand)
    /// must not count as the end of this one – it would move the prayer on step after step.
    private var current: ObjectIdentifier?

    /// The buttons of the Lock Screen, Control Center, headphones and the car while reading aloud
    enum Command { case pause, resume, next, previous }
    private var onCommand: ((Command) -> Void)?

    override init() {
        super.init()
        synthesizer.delegate = self
        let center = MPRemoteCommandCenter.shared()
        func handle(_ command: MPRemoteCommand, _ action: Command) {
            command.addTarget { [weak self] _ in
                guard let self, let onCommand = self.onCommand else { return .noActionableNowPlayingItem }
                onCommand(action)
                return .success
            }
        }
        handle(center.pauseCommand, .pause)
        handle(center.playCommand, .resume)
        handle(center.togglePlayPauseCommand, .pause)
        handle(center.nextTrackCommand, .next)
        handle(center.previousTrackCommand, .previous)
    }

    /// While reading aloud, the prayer shows as playing on the Lock Screen and in Control Center
    /// (also with the screen locked – the reading goes on in the background)
    func showNowPlaying(prayer: String, step: String, index: Int, count: Int, onCommand: @escaping (Command) -> Void) {
        self.onCommand = onCommand
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: step,
            MPMediaItemPropertyAlbumTitle: prayer,
            MPMediaItemPropertyArtist: "Pray",
            MPNowPlayingInfoPropertyPlaybackQueueIndex: index,
            MPNowPlayingInfoPropertyPlaybackQueueCount: count,
            MPNowPlayingInfoPropertyPlaybackRate: 1.0,
        ]
    }

    /// Reading has ended – the prayer is no longer shown as playing
    func clearNowPlaying() {
        onCommand = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    /// The best installed voice for a language: the user's region first, then the highest quality.
    /// Latin has no voice in iOS.
    nonisolated static func voice(for language: AppLanguage) -> AVSpeechSynthesisVoice? {
        guard language != .latin else { return nil }
        let voices = AVSpeechSynthesisVoice.speechVoices().filter {
            $0.language.lowercased().hasPrefix(language.code + "-") || $0.language.lowercased() == language.code
        }
        let region = Locale.current.region?.identifier
        return voices.max { lhs, rhs in
            let left = (lhs.language.hasSuffix(region ?? "?") ? 10 : 0) + lhs.quality.rawValue
            let right = (rhs.language.hasSuffix(region ?? "?") ? 10 : 0) + rhs.quality.rawValue
            return left < right
        }
    }

    /// Reads a text; `then` runs after the last word
    func read(_ text: String, in language: AppLanguage, then: @escaping () -> Void) {
        guard let voice = Self.voice(for: language) else { return }
        onFinish = nil
        current = nil
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        // Spoken prayer even with the silent switch on; other audio gets quieter meanwhile
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice
        // A calm pace, a little slower than speech – faster or slower as set in the accessibility settings
        let chosen = UserDefaults.standard.object(forKey: AccessibilityKeys.speechRate) as? Double ?? 1
        let rate = AVSpeechUtteranceDefaultSpeechRate * 0.92 * Float(chosen.clamped(to: AccessibilityKeys.speechRateRange))
        utterance.rate = min(max(rate, AVSpeechUtteranceMinimumSpeechRate), AVSpeechUtteranceMaximumSpeechRate)
        utterance.postUtteranceDelay = 0.6
        onFinish = then
        current = ObjectIdentifier(utterance)
        synthesizer.speak(utterance)
    }

    func stop() {
        onFinish = nil
        current = nil
        guard synthesizer.isSpeaking else { return }
        synthesizer.stopSpeaking(at: .immediate)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let finished = ObjectIdentifier(utterance)
        Task { @MainActor in
            // Only the end of the text being read now moves the prayer on
            guard finished == self.current else { return }
            self.current = nil
            let next = self.onFinish
            self.onFinish = nil
            next?()
        }
    }
}
