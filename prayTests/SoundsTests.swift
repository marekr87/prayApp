import Testing
@testable import pray

struct SoundsTests {

    /// Sounds for moving one step forward from the step with the given number
    private func forward(_ session: PrayerSession, from id: Int) -> [PrayerSound] {
        PrayerSound.forTransition(from: session.steps[id], to: session.steps[id + 1])
    }

    @Test func rosaryTonesAtDecadeBoundaries() {
        let session = Sessions.rosary(.glorious)
        var tones: [Int: [PrayerSound]] = [:]
        for id in 0..<(session.steps.count - 1) {
            let sounds = forward(session, from: id)
            if sounds != [.click] { tones[id] = sounds }
        }
        // Entering decade 1 after the introduction (step 8), decade boundaries, leaving decade 5 before the “Hail Holy Queen”
        #expect(tones == [
            7: [.decadeStart],
            21: [.decadeEnd, .decadeStart],
            35: [.decadeEnd, .decadeStart],
            49: [.decadeEnd, .decadeStart],
            63: [.decadeEnd, .decadeStart],
            77: [.decadeEnd],
        ])
    }

    @Test func chapletTonesAtDecadeBoundaries() {
        let session = Sessions.chaplet()
        let boundaries = (0..<(session.steps.count - 1)).filter { forward(session, from: $0) != [.click] }
        #expect(boundaries.count == 6)
        #expect(forward(session, from: boundaries.first!) == [.decadeStart])
        #expect(forward(session, from: boundaries.last!) == [.decadeEnd])
    }

    @Test func backwardAndJumpsOnlyClick() {
        let steps = Sessions.rosary(.joyfull).steps
        // Going back across a decade boundary
        #expect(PrayerSound.forTransition(from: steps[22], to: steps[21]) == [.click])
        // Jump from the step list to another decade
        #expect(PrayerSound.forTransition(from: steps[2], to: steps[40]) == [.click])
    }

    // MARK: Generated sounds

    private func peak(_ samples: [Float]) -> Float { samples.map(abs).max() ?? 0 }

    /// The click is a short knock – clearly audible, but over before the next swipe
    @Test func clickIsShortAndClearlyAudible() {
        let click = SoundSynth.samples(for: .click)
        let seconds = Double(click.count) / SoundSynth.sampleRate
        #expect(seconds > 0.03 && seconds < 0.1)
        #expect(peak(click) > 0.3)
        #expect(peak(click) < 1)
    }

    /// The end of a decade is a church bell: about three seconds, fading away
    @Test func decadeEndIsAChurchBell() {
        let bell = SoundSynth.samples(for: .decadeEnd)
        let rate = SoundSynth.sampleRate
        #expect(abs(Double(bell.count) / rate - 3.0) < 0.05)
        // As loud as the click
        #expect(abs(peak(bell) - peak(SoundSynth.samples(for: .click))) < 0.08)
        // Strong right after the strike, much softer after two seconds, silent at the end
        func loudness(at time: Double) -> Float {
            let start = Int(time * rate)
            return peak(Array(bell[start..<(start + 2_000)]))
        }
        #expect(loudness(at: 0.05) > 0.15)
        #expect(loudness(at: 2.0) < loudness(at: 0.05) / 2)
        #expect(peak(Array(bell.suffix(500))) < 0.02)
    }

    @Test func everyToneStaysBelowClipping() {
        for sound in [PrayerSound.click, .decadeStart, .decadeEnd, .finish] {
            let samples = SoundSynth.samples(for: sound)
            #expect(!samples.isEmpty, "\(sound)")
            #expect(peak(samples) < 1, "\(sound)")
        }
    }

    @Test func soundTextsExistInEveryLanguage() {
        for key in ["ui_sounds", "ui_sounds_hint"] {
            for language in AppLanguage.allCases {
                #expect(Extras.value(key, code: language.code)?.isEmpty == false, "\(key) [\(language.code)]")
            }
        }
    }
}
