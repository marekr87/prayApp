import Foundation
import Testing
@testable import pray

struct ReviewPromptTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func asksOnlyAfterAWhileOfPrayer() {
        #expect(!ReviewPrompt.shouldAsk(prayerDays: 6, streak: 6, version: "1.5", lastVersion: nil, lastDate: nil, now: now))
        #expect(!ReviewPrompt.shouldAsk(prayerDays: 20, streak: 2, version: "1.5", lastVersion: nil, lastDate: nil, now: now))
        #expect(ReviewPrompt.shouldAsk(prayerDays: 7, streak: 3, version: "1.5", lastVersion: nil, lastDate: nil, now: now))
    }

    @Test func notTwiceInOneVersionNorTooOften() {
        let monthAgo = now.addingTimeInterval(-30 * 86_400)
        let yearAgo = now.addingTimeInterval(-365 * 86_400)
        #expect(!ReviewPrompt.shouldAsk(prayerDays: 50, streak: 10, version: "1.5", lastVersion: "1.5", lastDate: yearAgo, now: now))
        #expect(!ReviewPrompt.shouldAsk(prayerDays: 50, streak: 10, version: "1.6", lastVersion: "1.5", lastDate: monthAgo, now: now))
        #expect(ReviewPrompt.shouldAsk(prayerDays: 50, streak: 10, version: "1.6", lastVersion: "1.5", lastDate: yearAgo, now: now))
    }

    @Test func remembersTheRequest() throws {
        let defaults = try #require(UserDefaults(suiteName: "ReviewPromptTests"))
        defaults.removePersistentDomain(forName: "ReviewPromptTests")
        #expect(ReviewPrompt.shouldAsk(prayerDays: 10, streak: 5, defaults: defaults))
        ReviewPrompt.markAsked(defaults: defaults)
        #expect(!ReviewPrompt.shouldAsk(prayerDays: 10, streak: 5, defaults: defaults))
    }
}
