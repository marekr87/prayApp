import Foundation
import Testing
@testable import pray

struct YearSummaryTests {
    private let calendar = Calendar(identifier: .gregorian)

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 20) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private func entry(_ id: String, _ date: Date, timeUnknown: Bool = false) -> PrayerLogEntry {
        PrayerLogEntry(date: date, sessionId: id, startedAt: date, timeUnknown: timeUnknown ? true : nil)
    }

    @Test func countsOnlyTheChosenYear() {
        let log = [
            entry("rosary.joyfull", date(2026, 3, 1)), entry("additions.joyfull", date(2026, 3, 2)),
            entry("chaplet", date(2026, 3, 3, 15)), entry("pompeian.glorious", date(2026, 3, 4)),
            entry("rose.abc", date(2026, 7, 1)), entry("rosary.sorrowful", date(2025, 12, 31)),
        ]
        let summary = YearSummary.make(year: 2026, log: log, intentions: [], calendar: calendar)
        #expect(summary.prayers == 5)
        #expect(summary.rosaries == 2 && summary.chaplets == 1 && summary.pompeianParts == 1 && summary.roseDecades == 1)
        #expect(summary.topMysteries == .joyfull)
        #expect(summary.busiestMonth == 3)
        #expect(summary.timeOfDay == .evening)
        #expect(summary.prayerDays == 5)
        #expect(summary.longestStreak == 4)
    }

    /// The longest run of days, with two prayers on one day counted once
    @Test func oneMonth() {
        let log = [entry("rosary.joyfull", date(2026, 3, 1)), entry("chaplet", date(2026, 3, 2)),
                   entry("chaplet", date(2026, 4, 1)), entry("rosary.joyfull", date(2025, 3, 5))]
        let march = YearSummary.make(year: 2026, month: 3, log: log, intentions: [], calendar: calendar)
        #expect(march.prayers == 2 && march.prayerDays == 2 && march.longestStreak == 2)
        #expect(march.busiestMonth == nil)
        #expect(YearSummary.make(year: 2026, month: 5, log: log, intentions: [], calendar: calendar).isEmpty)
    }

    @Test func monthBefore() {
        #expect(YearSummary.previousMonth(date(2027, 1, 3), calendar: calendar) == (2026, 12))
        #expect(YearSummary.isMonthSeason(date(2026, 11, 3), calendar: calendar))
        #expect(!YearSummary.isMonthSeason(date(2026, 11, 8), calendar: calendar))
        // In December and early January the year summary is shown instead
        #expect(!YearSummary.isMonthSeason(date(2027, 1, 3), calendar: calendar))
        for language in AppLanguage.allCases {
            #expect(Extras.has("ui_month_summary_home_hint", code: language.code) && Extras.has("ui_month", code: language.code))
        }
    }

    @Test func longestStreak() {
        let log = [date(2026, 1, 1), date(2026, 1, 2), date(2026, 1, 2, 8), date(2026, 1, 5),
                   date(2026, 1, 6), date(2026, 1, 7)].map { entry("chaplet", $0) }
        #expect(YearSummary.make(year: 2026, log: log, intentions: [], calendar: calendar).longestStreak == 3)
    }

    /// Prayers added afterwards without a time do not decide the time of day
    @Test func timeOfDayIgnoresUnknownTimes() {
        let log = [entry("chaplet", date(2026, 5, 1, 7)),
                   entry("chaplet", date(2026, 5, 2, 12), timeUnknown: true),
                   entry("chaplet", date(2026, 5, 3, 12), timeUnknown: true)]
        #expect(YearSummary.make(year: 2026, log: log, intentions: [], calendar: calendar).timeOfDay == .morning)
    }

    @Test func answeredIntentionsOfTheYear() {
        let intentions = [PrayerIntention(text: "a", answered: date(2026, 4, 1)),
                          PrayerIntention(text: "b", answered: date(2025, 4, 1)),
                          PrayerIntention(text: "c")]
        #expect(YearSummary.make(year: 2026, log: [], intentions: intentions, calendar: calendar).answeredIntentions == 1)
    }

    /// The invitation on the home screen: December to mid-January, about the ending/past year
    @Test func season() {
        #expect(YearSummary.isSeason(date(2026, 12, 1), calendar: calendar))
        #expect(YearSummary.isSeason(date(2027, 1, 15), calendar: calendar))
        #expect(!YearSummary.isSeason(date(2027, 1, 16), calendar: calendar))
        #expect(!YearSummary.isSeason(date(2026, 11, 30), calendar: calendar))
        #expect(YearSummary.seasonYear(date(2026, 12, 20), calendar: calendar) == 2026)
        #expect(YearSummary.seasonYear(date(2027, 1, 5), calendar: calendar) == 2026)
    }

    @Test func textsExistInEveryLanguage() {
        let keys = ["ui_year_summary", "ui_year_summary_title", "ui_year_summary_home_hint", "ui_year", "ui_year_empty",
                    "ui_year_prayers", "ui_year_rosaries", "ui_year_chaplets", "ui_year_pompeian", "ui_year_rose",
                    "ui_year_longest_streak", "ui_year_answered", "ui_year_top_mysteries", "ui_year_time_of_day",
                    "ui_year_busiest_month"] + YearSummary.TimeOfDay.allCases.map(\.titleKey)
        for key in keys {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }
}
