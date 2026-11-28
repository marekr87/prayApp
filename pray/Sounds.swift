import AVFoundation

// MARK: - Sound types

enum PrayerSound: Equatable {
    /// A soft click when moving to another prayer
    case click
    /// A gentle tone at the start of a decade
    case decadeStart
    /// A quiet church bell at the end of a decade
    case decadeEnd
    /// A short chord after finishing the whole prayer
    case finish

    /// Which sounds to play when moving between steps.
    /// Tones only when moving one step forward; going back and jumping from the list just click.
    static func forTransition(from old: PrayerStep, to new: PrayerStep) -> [PrayerSound] {
        guard new.id == old.id + 1 else { return [.click] }
        var sounds: [PrayerSound] = []
        if let decade = old.decade, new.decade != decade { sounds.append(.decadeEnd) }
        if let decade = new.decade, old.decade != decade { sounds.append(.decadeStart) }
        return sounds.isEmpty ? [.click] : sounds
    }
}

// MARK: - Playback

/// Prayer sounds, all generated in code (no audio files).
/// The “ambient” session mixes with music from other apps and goes silent with the mute switch.
@MainActor
final class SoundPlayer {
    static let shared = SoundPlayer()

    private let engine = AVAudioEngine()
    /// Clicks have their own player, so a click never cuts off a tone that is still sounding
    private let clickPlayer = AVAudioPlayerNode()
    private let tonePlayer = AVAudioPlayerNode()
    private let format: AVAudioFormat
    private var buffers: [PrayerSound: AVAudioPCMBuffer] = [:]
    private var isConfigured = false

    private init() {
        format = AVAudioFormat(standardFormatWithSampleRate: SoundSynth.sampleRate, channels: 1)!
    }

    func play(_ sounds: [PrayerSound]) {
        guard !sounds.isEmpty else { return }
        configureIfNeeded()
        if engine.isRunning {
            schedule(sounds)
            return
        }
        // The engine stops e.g. after changing headphones – then we start it again.
        // The session is activated asynchronously so as not to block the main thread;
        // the sounds play once activation finishes (only the latest request is kept).
        pendingSounds = sounds
        guard !isActivating else { return }
        isActivating = true
        Task {
            let success = await Self.activateSession()
            didActivateSession(success)
        }
    }

    func play(_ sound: PrayerSound) { play([sound]) }

    /// Gets the audio ready before the first sound: the session, the engine and the tones.
    /// Called shortly after a prayer opens, so the first click does not start everything
    /// in the middle of moving to the next card.
    func prepare() {
        configureIfNeeded()
        guard !engine.isRunning, !isActivating else { return }
        isActivating = true
        Task {
            let success = await Self.activateSession()
            didActivateSession(success)
        }
    }

    // MARK: Engine setup

    private var isActivating = false
    private var pendingSounds: [PrayerSound] = []

    private func configureIfNeeded() {
        guard !isConfigured else { return }
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        for player in [clickPlayer, tonePlayer] {
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
        }
        isConfigured = true
        prepareTones()
    }

    /// The tones are computed in the background as soon as sounds are first used,
    /// so the first bell does not have to be built at the end of a decade
    private func prepareTones() {
        Task.detached(priority: .utility) {
            let tones: [PrayerSound] = [.click, .decadeStart, .decadeEnd, .finish]
            let rendered = tones.map { ($0, SoundSynth.samples(for: $0)) }
            await MainActor.run {
                for (sound, samples) in rendered where self.buffers[sound] == nil {
                    self.buffers[sound] = self.makeBuffer(samples)
                }
            }
        }
    }

    /// Activates the audio session without blocking the main thread.
    /// On iOS 27+ uses the asynchronous API, on older versions calls `setActive` in the background.
    private nonisolated static func activateSession() async -> Bool {
        let session = AVAudioSession.sharedInstance()
        if #available(iOS 27.0, *) {
            return await withCheckedContinuation { continuation in
                session.activate { success, _ in continuation.resume(returning: success) }
            }
        }
        return await Task.detached {
            (try? AVAudioSession.sharedInstance().setActive(true)) != nil
        }.value
    }

    private func didActivateSession(_ success: Bool) {
        isActivating = false
        let sounds = pendingSounds
        pendingSounds = []
        guard success else { return }
        if !engine.isRunning {
            do { try engine.start() } catch { return }
        }
        // Nothing to play when the audio was only being prepared
        if !sounds.isEmpty { schedule(sounds) }
    }

    private func schedule(_ sounds: [PrayerSound]) {
        // A new sound interrupts the previous one (“interrupts”) instead of stopping the player first –
        // stopping waits for the audio thread and held up the card that was sliding in
        if sounds.contains(.click), let click = buffer(for: .click) {
            clickPlayer.scheduleBuffer(click, at: nil, options: .interrupts)
            if !clickPlayer.isPlaying { clickPlayer.play() }
        }
        let tones = sounds.filter { $0 != .click }.compactMap { buffer(for: $0) }
        guard let first = tones.first else { return }
        // A new tone interrupts the previous one so tones do not pile up when moving quickly
        tonePlayer.scheduleBuffer(first, at: nil, options: .interrupts)
        for tone in tones.dropFirst() { tonePlayer.scheduleBuffer(tone) }
        if !tonePlayer.isPlaying { tonePlayer.play() }
    }

    private func buffer(for sound: PrayerSound) -> AVAudioPCMBuffer? {
        if let cached = buffers[sound] { return cached }
        let buffer = makeBuffer(SoundSynth.samples(for: sound))
        buffers[sound] = buffer
        return buffer
    }

    private func makeBuffer(_ samples: [Float]) -> AVAudioPCMBuffer? {
        guard !samples.isEmpty,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { channel.update(from: $0.baseAddress!, count: samples.count) }
        return buffer
    }
}

// MARK: - Sound synthesis

/// Builds the sounds sample by sample. Kept apart from playback so the tests can check them.
nonisolated enum SoundSynth {
    static let sampleRate = 44_100.0

    static func samples(for sound: PrayerSound) -> [Float] {
        switch sound {
        case .click: click()
        // A single soft bell tone
        case .decadeStart: bell(notes: [(329.63, 0)])                                  // E4
        case .decadeEnd: churchBell()
        case .finish: bell(notes: [(261.63, 0), (329.63, 0.18), (392.00, 0.36)])     // C4 E4 G4
        }
    }

    /// A short wooden “bead” knock: two quickly fading partials and a tiny breath of noise.
    /// About as loud as the system keyboard click, and only about 70 ms long.
    static func click() -> [Float] {
        let length = 0.07
        let count = Int(length * sampleRate)
        var generator = SystemRandomNumberGenerator()
        return (0..<count).map { frame in
            let t = Double(frame) / sampleRate
            let attack = min(t / 0.001, 1)
            let body = sin(2 * .pi * 1_150 * t) * exp(-t * 75) + 0.45 * sin(2 * .pi * 2_650 * t) * exp(-t * 120)
            let noise = Double.random(in: -1...1, using: &generator) * exp(-t * 400) * 0.25
            return Float((body + noise) * attack * 0.32)
        }
    }

    /// A soft, bell-like tone: the fundamental with two weaker overtones and an exponential decay
    static func bell(notes: [(frequency: Double, delay: Double)]) -> [Float] {
        let noteLength = 1.4
        let total = (notes.map(\.delay).max() ?? 0) + noteLength
        let count = Int(total * sampleRate)
        // Lower tones sound quieter from the phone speaker, hence a slightly higher volume
        let volume = 0.24
        let attack = 0.012
        return (0..<count).map { frame in
            let time = Double(frame) / sampleRate
            var value = 0.0
            for note in notes where time >= note.delay {
                let t = time - note.delay
                guard t < noteLength else { continue }
                let envelope = min(t / attack, 1) * exp(-t * 2.8)
                let phase = 2 * Double.pi * note.frequency * t
                value += envelope * (sin(phase) + 0.15 * sin(2 * phase) + 0.03 * sin(3 * phase))
            }
            return Float(value * volume)
        }
    }

    /// A church bell heard from afar, as loud as the click: the strike note with the partials of a real bell
    /// (hum, tierce, quint, nominal…), each fading at its own pace – the high ones quickly,
    /// the low hum slowly – and a slight beating, as a cast bell has.
    static func churchBell() -> [Float] {
        let strike = 293.66                     // D4 – low, but still audible from the phone speaker
        let length = 3.0
        // (ratio to the strike note, loudness, decay per second)
        let partials: [(ratio: Double, level: Double, decay: Double)] = [
            (0.5, 0.55, 0.9),     // hum
            (1.0, 1.0, 1.4),      // prime
            (1.183, 0.45, 1.9),   // minor-third tierce – gives the bell its solemn colour
            (1.506, 0.30, 2.4),   // quint
            (2.0, 0.40, 2.8),     // nominal
            (2.514, 0.18, 3.6),
            (3.011, 0.10, 4.5),
        ]
        let count = Int(length * sampleRate)
        var generator = SystemRandomNumberGenerator()
        var out = [Double](repeating: 0, count: count)
        for frame in 0..<count {
            let t = Double(frame) / sampleRate
            let attack = min(t / 0.004, 1)
            var value = 0.0
            for partial in partials {
                let frequency = strike * partial.ratio
                // Two slightly different frequencies beat slowly, like the hum of a large bell
                let beat = 1 + 0.25 * sin(2 * .pi * 1.3 * t)
                value += partial.level * exp(-t * partial.decay) * sin(2 * .pi * frequency * t) * beat
            }
            // The clapper strike: a short, soft knock at the very beginning
            value += Double.random(in: -1...1, using: &generator) * exp(-t * 180) * 0.15
            // A gentle fade at the very end so the sound never stops abruptly
            let fadeOut = min((length - t) / 0.4, 1)
            out[frame] = value * attack * fadeOut
        }
        // As loud as the click
        let peak = out.map(abs).max() ?? 1
        let gain = 0.38 / max(peak, 0.0001)
        return out.map { Float($0 * gain) }
    }
}
