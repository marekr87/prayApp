import AVFoundation
import SwiftUI

// MARK: - Ambient sound while praying

/// A quiet background while praying, made on the device (no recordings): rain, wind or a soft
/// organ chord. Chosen in Settings; it plays while a prayer is open and mixes with other audio.
enum AmbientSound: String, CaseIterable, Identifiable {
    case off, rain, wind, organ

    static let storageKey = "ambientSound"
    var id: String { rawValue }
    var titleKey: String { "ui_ambient_\(rawValue)" }

    var symbol: String {
        switch self {
        case .off: "speaker.slash"
        case .rain: "cloud.rain"
        case .wind: "wind"
        case .organ: "music.note"
        }
    }

    static var chosen: AmbientSound {
        AmbientSound(rawValue: AppDefaults.store.string(forKey: storageKey) ?? "") ?? .off
    }
}

/// Generates the chosen sound sample by sample; the state of the filters is kept between calls.
nonisolated final class AmbientGenerator: @unchecked Sendable {
    let sound: AmbientSound
    private let sampleRate: Double
    private var time = 0.0
    private var seed: UInt64 = 0x9E37_79B9_7F4A_7C15
    // Low-pass filters of the noise
    private var low1: Float = 0, low2: Float = 0, low3: Float = 0

    init(sound: AmbientSound, sampleRate: Double) {
        self.sound = sound
        self.sampleRate = sampleRate
    }

    private func noise() -> Float {
        seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Float(Int64(bitPattern: seed >> 11) % 2_000_000) / 1_000_000 - 1
    }

    func next() -> Float {
        time += 1 / sampleRate
        switch sound {
        case .off:
            return 0
        case .rain:
            // Bright, even noise with a gentle swell – rain on a roof
            let white = noise()
            low1 += 0.35 * (white - low1)
            let swell = Float(0.8 + 0.2 * sin(2 * .pi * time / 9))
            return (white - low1) * 0.35 * swell + low1 * 0.25
        case .wind:
            // Deep noise rising and falling slowly
            let white = noise()
            low1 += 0.02 * (white - low1)
            low2 += 0.02 * (low1 - low2)
            let gust = Float(0.55 + 0.45 * sin(2 * .pi * time / 11) * sin(2 * .pi * time / 4.3))
            return low2 * 6 * gust
        case .organ:
            // A soft D major chord of pure tones with a slow breath
            let notes = [146.83, 220.0, 293.66, 369.99]
            let breath = 0.75 + 0.25 * sin(2 * .pi * time / 7)
            let tone = notes.enumerated().reduce(0.0) { sum, item in
                sum + sin(2 * .pi * item.element * time) / Double(item.offset + 2)
            }
            return Float(tone * breath * 0.22)
        }
    }
}

@MainActor
final class AmbientPlayer {
    static let shared = AmbientPlayer()

    private var engine: AVAudioEngine?
    private(set) var playing: AmbientSound = .off

    /// Starts the chosen sound (or stops it when "off" is chosen)
    func start(_ sound: AmbientSound = AmbientSound.chosen) {
        guard sound != playing else { return }
        stop()
        guard sound != .off else { return }
        let engine = AVAudioEngine()
        let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        let generator = AmbientGenerator(sound: sound, sampleRate: format.sampleRate)
        let source = AVAudioSourceNode(format: format) { _, _, frameCount, bufferList -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(bufferList)
            for frame in 0..<Int(frameCount) {
                let value = generator.next()
                for buffer in buffers {
                    buffer.mData?.assumingMemoryBound(to: Float.self)[frame] = value
                }
            }
            return noErr
        }
        engine.attach(source)
        engine.connect(source, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0.35
        // Mixed with other audio and with the reading voice
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        do {
            try engine.start()
            self.engine = engine
            playing = sound
        } catch {
            playing = .off
        }
    }

    func stop() {
        engine?.stop()
        engine = nil
        playing = .off
    }
}
