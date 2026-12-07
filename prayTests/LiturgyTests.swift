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

    /// Known dates: First Sunday of Advent, Christ the King, Ash Wednesday, Corpus Christi, Baptism of the Lord
    @Test func movableFeasts() {
        #expect(Liturgy.firstSundayOfAdvent(year: 2026, calendar: calendar) == date(2026, 11, 29))
        #expect(Liturgy.firstSundayOfAdvent(year: 2027, calendar: calendar) == date(2027, 11, 28))
        #expect(Liturgy.firstSundayOfAdvent(year: 2022, calendar: calendar) == date(2022, 11, 27))  // Christmas on Sunday
        #expect(Liturgy.firstSundayOfAdvent(year: 2023, calendar: calendar) == date(2023, 12, 3))   // Christmas on Monday
        #expect(Liturgy.Feast.christTheKing.date(in: 2026, calendar: calendar) == date(2026, 11, 22))
        #expect(Liturgy.Feast.ashWednesday.date(in: 2026, calendar: calendar) == date(2026, 2, 18))
        #expect(Liturgy.Feast.corpusChristi.date(in: 2026, calendar: calendar) == date(2026, 6, 4))
        #expect(Liturgy.Feast.divineMercy.date(in: 2026, calendar: calendar) == date(2026, 4, 12))
        #expect(Liturgy.baptismOfTheLord(year: 2026, calendar: calendar) == date(2026, 1, 11))
        #expect(Liturgy.baptismOfTheLord(year: 2019, calendar: calendar) == date(2019, 1, 13))  // 6 January on Sunday
    }

    @Test func seasons() {
        let season = { (y: Int, m: Int, d: Int) in Liturgy.season(on: self.date(y, m, d, hour: 12), calendar: self.calendar) }
        #expect(season(2026, 1, 5) == .christmas)
        #expect(season(2026, 1, 12) == .ordinary)
        #expect(season(2026, 2, 18) == .lent)
        #expect(season(2026, 4, 2) == .triduum)
        #expect(season(2026, 4, 5) == .easter)
        #expect(season(2026, 5, 24) == .easter)
        #expect(season(2026, 5, 25) == .ordinary)
        #expect(season(2026, 11, 29) == .advent)
        #expect(season(2026, 12, 25) == .christmas)
    }

    @Test func feastsOfADayAndUpcoming() {
        #expect(Liturgy.feasts(on: date(2026, 12, 8, hour: 12), calendar: calendar) == [.immaculateConception])
        #expect(Liturgy.feasts(on: date(2026, 12, 9, hour: 12), calendar: calendar).isEmpty)
        let next = Liturgy.upcoming(from: date(2026, 12, 6), count: 4, calendar: calendar)
        #expect(next.map(\.feast) == [.immaculateConception, .christmas, .stStephen, .maryMotherOfGod])
        #expect(next.last?.date == date(2027, 1, 1))
    }

    /// From Good Friday to the Saturday before Divine Mercy Sunday
    @Test func divineMercyNovena() {
        #expect(!Liturgy.isDivineMercyNovena(date(2026, 4, 2, hour: 12), calendar: calendar))
        #expect(Liturgy.isDivineMercyNovena(date(2026, 4, 3, hour: 12), calendar: calendar))
        #expect(Liturgy.isDivineMercyNovena(date(2026, 4, 11, hour: 12), calendar: calendar))
        #expect(!Liturgy.isDivineMercyNovena(date(2026, 4, 12, hour: 12), calendar: calendar))
    }

    @Test func liturgyTextsExistInEveryLanguage() {
        let keys = Liturgy.Season.allCases.map(\.titleKey) + Liturgy.Feast.allCases.map(\.titleKey)
            + ["ui_liturgy", "ui_liturgy_today", "ui_liturgy_upcoming", "ui_liturgy_suggested", "ui_liturgy_hint",
               "lit_tip_mercy_novena", "lit_tip_friday", "lit_tip_october", "lit_tip_may", "lit_tip_angelus", "lit_tip_regina"]
        for key in keys {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }

    @Test func angelusTextsExistInEveryLanguage() {
        for key in ["ui_angelus_reminder", "ui_angelus_hint", "notif_angelus_body", "notif_regina_body"] {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }

    /// The second days of the feasts, in every language
    @Test func easterMondayAndSaintStephen() {
        #expect(Liturgy.feasts(on: date(2026, 4, 6, hour: 12), calendar: calendar) == [.easterMonday])
        #expect(Liturgy.feasts(on: date(2026, 12, 26, hour: 12), calendar: calendar) == [.stStephen])
    }

    /// In Polish: the calendar of the Church in Poland
    @Test func polishCalendar() {
        // The Ascension on Sunday (2026: 17 May instead of Thursday 14 May)
        #expect(Liturgy.feasts(on: date(2026, 5, 17, hour: 12), language: .polish, calendar: calendar) == [.ascension])
        #expect(Liturgy.feasts(on: date(2026, 5, 14, hour: 12), language: .polish, calendar: calendar).isEmpty)
        #expect(Liturgy.feasts(on: date(2026, 5, 14, hour: 12), language: .english, calendar: calendar) == [.ascension])
        // The patrons of Poland – only in Polish
        #expect(Liturgy.feasts(on: date(2026, 5, 3, hour: 12), language: .polish, calendar: calendar) == [.ourLadyQueenOfPoland])
        #expect(Liturgy.feasts(on: date(2026, 5, 3, hour: 12), language: .german, calendar: calendar).isEmpty)
        #expect(Liturgy.feasts(on: date(2026, 8, 26, hour: 12), language: .polish, calendar: calendar) == [.ourLadyOfCzestochowa])
        #expect(Liturgy.feasts(on: date(2026, 5, 8, hour: 12), language: .polish, calendar: calendar) == [.stStanislaus])
        #expect(Liturgy.feasts(on: date(2026, 4, 23, hour: 12), language: .polish, calendar: calendar) == [.stAdalbert])
        // 2025: 23 April in the Easter octave – moved to the Monday after Divine Mercy Sunday
        #expect(Liturgy.Feast.stAdalbert.date(in: 2025, language: .polish, calendar: calendar) == date(2025, 4, 28))
    }

    /// Solemnities moved by the rules of the calendar
    @Test func transferredSolemnities() {
        // 2024: 25 March in Holy Week – the Annunciation on 8 April
        #expect(Liturgy.Feast.annunciation.date(in: 2024, calendar: calendar) == date(2024, 4, 8))
        // 2035: Easter 25 March – Saint Joseph (19 March, Monday of Holy Week) on Saturday 17 March
        #expect(Liturgy.Feast.stJoseph.date(in: 2035, calendar: calendar) == date(2035, 3, 17))
        // 2028: 19 March is a Sunday of Lent – Monday 20 March
        #expect(Liturgy.Feast.stJoseph.date(in: 2028, calendar: calendar) == date(2028, 3, 20))
        #expect(Liturgy.Feast.annunciation.date(in: 2026, calendar: calendar) == date(2026, 3, 25))
    }
}
