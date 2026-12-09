import Foundation
import Testing
@testable import pray

struct AmbientTests {
    @Test(arguments: [AmbientSound.rain, .wind, .organ])
    func soundStaysInRangeAndIsNotSilent(sound: AmbientSound) {
        let generator = AmbientGenerator(sound: sound, sampleRate: 44_100)
        let samples = (0..<44_100).map { _ in generator.next() }
        #expect(samples.allSatisfy { abs($0) <= 1 })
        let loudness = samples.map { abs($0) }.reduce(0, +) / Float(samples.count)
        #expect(loudness > 0.01 && loudness < 0.6)
    }

    @Test func textsExistInEveryLanguage() {
        for key in ["ui_ambient", "ui_ambient_hint"] + AmbientSound.allCases.map(\.titleKey) {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }
}
