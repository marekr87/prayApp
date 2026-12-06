import Testing
@testable import pray

struct PrayerReaderTests {
    /// iOS has no Latin voice – the app explains this instead of reading
    @Test func latinHasNoVoice() {
        #expect(PrayerReader.voice(for: .latin) == nil)
    }

    @Test func readAloudTextsExistInEveryLanguage() {
        for key in ["ui_read_aloud", "ui_stop_reading", "ui_no_voice_title", "ui_no_voice_message", "ui_no_voice_latin_title", "ui_no_voice_latin_message", "guide_voice_t", "guide_voice_b"] {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }
}
