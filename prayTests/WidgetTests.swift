import Foundation
import Testing
@testable import pray

@MainActor
struct WidgetTests {
    /// Links from the widget open the right screens; other links are ignored
    @Test func deepLinksOpenScreens() {
        #expect(DeepLink.routes(for: DeepLink.rosary(.luminous)) == [.rosaryMysteries, .rosary(.luminous)])
        #expect(DeepLink.routes(for: URL(string: "pray://rosary/unknown")!) == [.rosaryMysteries])
        #expect(DeepLink.routes(for: DeepLink.pompeian) == [.pompeian])
        #expect(DeepLink.routes(for: DeepLink.history) == [.history])
        #expect(DeepLink.routes(for: URL(string: "pray://somewhere")!) == [])
        #expect(DeepLink.routes(for: URL(string: "https://example.com")!) == nil)
    }

    /// The widget gets the mysteries for today and the next days, matching the app
    @Test func snapshotHasTheMysteriesOfTheComingDays() {
        let calendar = Calendar.current
        let now = Date.now
        let snapshot = TodayWidgetData.snapshot(app: AppState(), loc: Localizer(), now: now)
        #expect(snapshot.days.count == TodayWidgetData.daysAhead)
        #expect(snapshot.days.first?.date == calendar.startOfDay(for: now))
        for day in snapshot.days {
            #expect(day.mysterySet == MysterySet.forToday(day.date).rawValue)
            #expect(!day.mysteries.isEmpty)
        }
        #expect(!snapshot.widgetName.isEmpty && snapshot.widgetName != "ui_widget_name")
    }

    /// The snapshot survives the trip through JSON, as the widget reads it
    @Test func snapshotRoundTrips() throws {
        let snapshot = TodayWidgetData.snapshot(app: AppState(), loc: Localizer())
        let data = try JSONEncoder().encode(snapshot)
        #expect(try JSONDecoder().decode(TodaySnapshot.self, from: data) == snapshot)
    }

    @Test func widgetTextsExistInEveryLanguage() {
        for key in ["ui_widget_name", "ui_widget_description"] {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }
}
