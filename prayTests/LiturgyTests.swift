import Foundation
import Testing
@testable import pray

struct LiturgyTests {
    private let calendar = Calendar(identifier: .gregorian)

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    /// Known dates of Easter Sunday
    @Test(arguments: [(2024, 3, 31), (2025, 4, 20), (2026, 4, 5), (2027, 3, 28), (2028, 4, 16), (2038, 4, 25)])
    func easter(year: Int, month: Int, day: Int) {
        #expect(Liturgy.easter(year: year, calendar: calendar) == date(year, month, day))
    }

    @Test func pentecostIsFiftyDaysLater() {
        #expect(Liturgy.pentecost(year: 2026, calendar: calendar) == date(2026, 5, 24))
    }

    /// The Regina Caeli from Easter Sunday to Pentecost, inclusive
    @Test func easterSeason() {
        #expect(!Liturgy.isEasterSeason(date(2026, 4, 4, hour: 12), calendar: calendar))
        #expect(Liturgy.isEasterSeason(date(2026, 4, 5, hour: 12), calendar: calendar))
        #expect(Liturgy.isEasterSeason(date(2026, 5, 24, hour: 12), calendar: calendar))
        #expect(!Liturgy.isEasterSeason(date(2026, 5, 25, hour: 12), calendar: calendar))
        #expect(!Liturgy.isEasterSeason(date(2026, 12, 25, hour: 12), calendar: calendar))
    }

    /// The reminders start today if noon is still ahead, otherwise tomorrow
    @Test func angelusDates() {
        let morning = Reminders.angelusDates(hour: 12, minute: 0, now: date(2026, 12, 6, hour: 9), calendar: calendar)
        #expect(morning.count == Reminders.angelusDaysAhead)
        #expect(morning.first == date(2026, 12, 6, hour: 12))
        let afternoon = Reminders.angelusDates(hour: 12, minute: 0, now: date(2026, 12, 6, hour: 15), calendar: calendar)
        #expect(afternoon.first == date(2026, 12, 7, hour: 12))
        #expect(afternoon.count == Reminders.angelusDaysAhead)
    }

    @Test func angelusTextsExistInEveryLanguage() {
        for key in ["ui_angelus_reminder", "ui_angelus_hint", "notif_angelus_body", "notif_regina_body"] {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }
}
