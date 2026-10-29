import Foundation
import Testing
@testable import pray

@MainActor
struct LiveActivityTests {

    private let loc = Localizer()

    @Test func sessionsAreRebuiltFromTheirIds() {
        #expect(Sessions.session(forId: "rosary.glorious", chapletLanguage: nil)?.id == "rosary.glorious")
        #expect(Sessions.session(forId: "pompeian.sorrowful", chapletLanguage: nil)?.id == "pompeian.sorrowful")
        #expect(Sessions.session(forId: "chaplet", chapletLanguage: .polish)?.steps.count == 64)
        // The Turkish chaplet skips the optional prayers, also when rebuilt for the Lock Screen
        #expect(Sessions.session(forId: "chaplet", chapletLanguage: .turkish)?.steps.count == 62)
        #expect(Sessions.session(forId: "unknown", chapletLanguage: nil) == nil)
    }

    @Test func stateShowsStepNameSectionAndBeads() {
        let session = Sessions.rosary(.joyfull)
        // Step 11 = second Hail Mary of the first decade (announcement 8, Our Father 9, Hail Mary 10…)
        let state = loc.liveActivityState(for: session, index: 11)
        #expect(state.stepTitle == loc.string("hail_mary", for: .rosary))
        #expect(state.section == loc.sectionTitle(.decade(1), in: session))
        #expect(state.section.hasPrefix("1. "))
        #expect(state.beadLabel == "2/10")
        #expect(state.beadTotal == 10)
        #expect(state.index == 11)
        #expect(state.count == 81)
        #expect(!state.isLast)
    }

    @Test func stateOnLastStepAndIndexIsClamped() {
        let session = Sessions.chaplet()
        let last = loc.liveActivityState(for: session, index: 500)
        #expect(last.index == session.steps.count - 1)
        #expect(last.isLast)
        #expect(last.section == loc.string("ui_ending"))
        #expect(loc.liveActivityState(for: session, index: -3).index == 0)
    }

    @Test func noPrayerTextIsSentToTheLockScreen() {
        let session = Sessions.rosary(.glorious)
        for index in session.steps.indices {
            let state = loc.liveActivityState(for: session, index: index)
            #expect(state.stepText == nil, "krok \(index)")
            #expect(!state.showsText)
            let body = loc.string(session.steps[index].bodyKey, for: session.domain)
            #expect(state.stepTitle != body || body.count < 40, "krok \(index)")
            #expect(state.stepTitle.count < 80, "krok \(index)")
        }
    }

    @Test func prayerTextIsSentOnlyWhenAskedFor() {
        let session = Sessions.chaplet(for: .polish)
        for index in session.steps.indices {
            let state = loc.liveActivityState(for: session, index: index, showsText: true)
            #expect(state.showsText)
            // Long prayers are split into parts – the first part is shown first
            let text = loc.string(session.steps[index].bodyKey, for: session.domain)
            #expect(state.stepText == PrayerTextParts.split(text).first)
        }
    }

    @Test func shortPrayersStayInOnePart() {
        let text = loc.string("hail_mary_prayer", for: .rosary)
        #expect(PrayerTextParts.split(text) == [text])
    }

    /// Every prayer text in every language: parts fit the Lock Screen, keep all words in order
    /// and break between words
    @Test func longPrayersAreSplitIntoReadableParts() throws {
        // The app's prayer file, read directly so the app's language settings are not touched
        let url = try #require(Bundle.main.url(forResource: "prayers", withExtension: "json"))
        let table = try JSONDecoder().decode([String: [String: String]].self, from: Data(contentsOf: url))
        #expect(table.count == AppLanguage.allCases.count)
        for (language, texts) in table {
            for (key, text) in texts where key.hasSuffix("_prayer") {
                let parts = PrayerTextParts.split(text)
                let expected = Int((Double(text.count) / Double(PrayerTextParts.maxLength)).rounded(.up))
                #expect(parts.allSatisfy { $0.count <= PrayerTextParts.maxLength }, "\(language) \(key)")
                #expect(parts.count >= expected && parts.count <= expected + 1, "\(language) \(key): \(parts.count)")
                #expect(parts.joined(separator: " ") == text.split(separator: " ").joined(separator: " "),
                        "\(language) \(key)")
            }
        }
    }

    @Test func stateCarriesTheRequestedTextPart() {
        let session = Sessions.rosary(.joyfull)
        // Step 1 is the Creed
        let index = session.steps.firstIndex { $0.bodyKey == "credo_prayer" } ?? 1
        let parts = PrayerTextParts.split(loc.string("credo_prayer", for: .rosary))
        #expect(parts.count > 1)
        let second = loc.liveActivityState(for: session, index: index, showsText: true, textPart: 1)
        #expect(second.textPart == 1)
        #expect(second.textPartCount == parts.count)
        #expect(second.stepText == parts[1])
        // Out of range parts are clamped; with the text hidden there are no parts
        #expect(loc.liveActivityState(for: session, index: index, showsText: true, textPart: 99).textPart == parts.count - 1)
        #expect(loc.liveActivityState(for: session, index: index).textPartCount == 1)
    }

    /// ActivityKit allows 4 KB for the whole activity. The longest prayer text in any language
    /// (the German Creed) has about 680 characters – a 700-character text with Polish letters
    /// (2 bytes each in UTF-8) has to fit with room to spare.
    @Test func longestPrayerTextFitsTheActivityLimit() throws {
        let session = Sessions.rosary(.glorious)
        let attributes = loc.liveActivityAttributes(for: session)
        var state = loc.liveActivityState(for: session, index: 1, showsText: true)
        state.stepText = String(repeating: "ż", count: 700)
        let size = try JSONEncoder().encode(state).count + JSONEncoder().encode(attributes).count
        #expect(size < 3_000, "\(size) B")
    }

    @Test func attributesCarryLocalizedLabelsAndTint() {
        let attributes = loc.liveActivityAttributes(for: Sessions.rosary(.sorrowful))
        #expect(attributes.sessionId == "rosary.sorrowful")
        #expect(attributes.prayerTitle.contains(loc.string(MysterySet.sorrowful.titleKey)))
        #expect(attributes.nextLabel == loc.string("ui_next"))
        #expect(attributes.finishHint == loc.string("ui_finish_in_app"))
        #expect(attributes.tintRed > attributes.tintBlue)   // sorrowful is red
    }

    @Test func lockScreenIsOffByDefault() {
        // Reads the real app defaults: unless the user turned it on, the key is absent (false)
        let stored = UserDefaults.standard.object(forKey: PrayerLiveActivity.enabledKey) as? Bool
        #expect(PrayerLiveActivity.isEnabled == (stored ?? false))
    }

    @Test func lockScreenTextsExistInEveryLanguage() {
        for key in ["ui_lock_screen", "ui_lock_screen_hint", "ui_live_activities_denied", "ui_finish_in_app",
                    "ui_show_text", "ui_hide_text", "ui_mark_prayed", "ui_mark_prayed_title",
                    "ui_mark_prayed_message", "ui_mark_prayed_confirm", "ui_outside_app",
                    "ui_add_prayer", "ui_delete_entry", "ui_delete_entry_title", "ui_delete_entry_message"] {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }
}
