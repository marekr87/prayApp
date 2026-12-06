import Foundation
import Testing
@testable import pray

@MainActor
struct IntentionsTests {
    /// Intentions survive saving and loading
    @Test func intentionsRoundTrip() {
        let name = "IntentionsTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let saved = [PrayerIntention(text: "For Mom's health"), PrayerIntention(text: "Peace", answered: .now)]
        PrayerIntention.saveAll(saved, to: defaults)
        #expect(PrayerIntention.loadAll(from: defaults) == saved)
    }

    /// Older history entries (without an intention) still load
    @Test func oldLogEntriesStillDecode() throws {
        let json = #"[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","date":0,"sessionId":"chaplet"}]"#
        let entries = try JSONDecoder().decode([PrayerLogEntry].self, from: Data(json.utf8))
        #expect(entries.first?.intention == nil && entries.first?.intentionId == nil)
    }

    /// The choice for a prayer is kept until cleared, and a deleted intention is forgotten everywhere
    @Test func choiceIsKeptPerPrayerAndForgottenOnDelete() {
        let id = UUID()
        let first = "test.intention.a.\(UUID().uuidString)", second = "test.intention.b.\(UUID().uuidString)"
        defer { IntentionChoice.clear(first); IntentionChoice.clear(second) }
        IntentionChoice.choose(id, for: first)
        IntentionChoice.choose(id, for: second)
        #expect(IntentionChoice.chosen(for: first) == id)
        IntentionChoice.choose(nil, for: first)
        #expect(IntentionChoice.chosen(for: first) == nil)
        IntentionChoice.forgetEverywhere(id)
        #expect(IntentionChoice.chosen(for: second) == nil)
    }

    /// Adding trims the words and ignores empty ones; the newest is first
    @Test func addingAndRemoving() {
        let app = AppState()
        let before = app.intentions
        defer { app.intentions = before }
        app.addIntention("   ")
        #expect(app.intentions == before)
        app.addIntention("  For peace  ")
        let added = try! #require(app.intentions.first)
        #expect(added.text == "For peace" && added.answered == nil)
        app.updateIntention(added.id) { $0.answered = .now }
        #expect(app.intentions.first?.answered != nil)
        app.removeIntention(added.id)
        #expect(!app.intentions.contains { $0.id == added.id })
    }

    @Test func intentionTextsExistInEveryLanguage() {
        let keys = ["ui_intentions", "ui_intention", "ui_intention_none", "ui_intention_add", "ui_intention_new",
                    "ui_intention_edit", "ui_intention_placeholder", "ui_intentions_active", "ui_intentions_answered",
                    "ui_intentions_hint", "ui_intentions_empty", "ui_intentions_home_hint", "ui_intention_mark_answered",
                    "ui_intention_mark_active", "ui_intention_prayers", "ui_in_intention", "ui_intention_delete",
                    "ui_intention_delete_title", "ui_intention_delete_message"]
        for key in keys {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }
}
