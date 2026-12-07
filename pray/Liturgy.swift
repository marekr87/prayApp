import Foundation

/// Dates of the liturgical year, worked out on the device (no network).
enum Liturgy {
    /// Easter Sunday in the Gregorian calendar (the "anonymous Gregorian" computus)
    static func easter(year: Int, calendar: Calendar = .current) -> Date {
        let a = year % 19
        let b = year / 100, c = year % 100
        let d = b / 4, e = b % 4
        let f = (b + 8) / 25
        let g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4, k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let month = (h + l - 7 * m + 114) / 31
        let day = (h + l - 7 * m + 114) % 31 + 1
        return calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    /// Pentecost: the seventh Sunday after Easter
    static func pentecost(year: Int, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: 49, to: easter(year: year, calendar: calendar))!
    }

    /// From Easter Sunday to Pentecost – the Regina Caeli is prayed instead of the Angelus
    static func isEasterSeason(_ date: Date, calendar: Calendar = .current) -> Bool {
        let day = calendar.startOfDay(for: date)
        let year = calendar.component(.year, from: day)
        return day >= easter(year: year, calendar: calendar) && day <= pentecost(year: year, calendar: calendar)
    }
}

// MARK: - Seasons and feasts (the General Roman Calendar)

extension Liturgy {
    enum Season: String, CaseIterable {
        case advent, christmas, lent, triduum, easter, ordinary

        var titleKey: String { "lit_season_\(rawValue)" }

        /// The liturgical color of the season
        var color: (red: Double, green: Double, blue: Double) {
            switch self {
            case .advent, .lent: (0.48, 0.30, 0.66)    // violet
            case .christmas, .easter: (0.93, 0.78, 0.36) // white and gold
            case .triduum: (0.78, 0.18, 0.22)          // red
            case .ordinary: (0.30, 0.62, 0.38)         // green
            }
        }
    }

    /// Solemnities and feasts of the whole Church (no memorials of saints – they differ by country),
    /// and the solemnities of the country of the app language (for now Poland, from the calendar
    /// of the Polish Bishops' Conference)
    enum Feast: String, CaseIterable {
        case maryMotherOfGod, epiphany, baptismOfTheLord, presentation, stJoseph, annunciation,
             ashWednesday, palmSunday, holyThursday, goodFriday, holySaturday, easter, easterMonday, divineMercy,
             stAdalbert, ourLadyQueenOfPoland, stStanislaus,
             ascension, pentecost, trinity, corpusChristi, sacredHeart, peterAndPaul, transfiguration,
             assumption, ourLadyOfCzestochowa, nativityOfMary, ourLadyOfTheRosary, allSaints, allSouls, christTheKing,
             firstSundayOfAdvent, immaculateConception, christmas, stStephen

        var titleKey: String { "lit_\(rawValue)" }

        var isMarian: Bool {
            [.maryMotherOfGod, .annunciation, .assumption, .nativityOfMary, .ourLadyOfTheRosary, .immaculateConception,
             .ourLadyQueenOfPoland, .ourLadyOfCzestochowa]
                .contains(self)
        }

        /// The solemnities of Poland – shown with the Polish language
        static let polish: Set<Feast> = [.stAdalbert, .ourLadyQueenOfPoland, .stStanislaus, .ourLadyOfCzestochowa]

        /// The feasts of the calendar used with a language
        static func all(for language: AppLanguage) -> [Feast] {
            allCases.filter { !polish.contains($0) || language == .polish }
        }

        /// The day of the feast in a year. With Polish the Ascension is on Sunday, as in Poland.
        func date(in year: Int, language: AppLanguage = .english, calendar: Calendar = .current) -> Date {
            let easter = Liturgy.easter(year: year, calendar: calendar)
            func fixed(_ month: Int, _ day: Int) -> Date {
                calendar.date(from: DateComponents(year: year, month: month, day: day))!
            }
            func afterEaster(_ days: Int) -> Date { calendar.date(byAdding: .day, value: days, to: easter)! }
            let palmSunday = afterEaster(-7)
            let divineMercy = afterEaster(7)
            let ash = afterEaster(-46)
            /// A solemnity on a Sunday of Lent moves to the Monday
            func lentSunday(_ day: Date) -> Date {
                day > ash && day < palmSunday && calendar.component(.weekday, from: day) == 1
                    ? calendar.date(byAdding: .day, value: 1, to: day)! : day
            }
            switch self {
            case .maryMotherOfGod: return fixed(1, 1)
            case .epiphany: return fixed(1, 6)
            case .baptismOfTheLord: return Liturgy.baptismOfTheLord(year: year, calendar: calendar)
            case .presentation: return fixed(2, 2)
            case .stJoseph:
                // In Holy Week it moves to the Saturday before Palm Sunday
                let day = fixed(3, 19)
                if day >= palmSunday && day < easter { return calendar.date(byAdding: .day, value: -1, to: palmSunday)! }
                return lentSunday(day)
            case .annunciation:
                // In Holy Week or the Easter octave it moves to the Monday after Divine Mercy Sunday
                let day = fixed(3, 25)
                if day >= palmSunday && day <= divineMercy { return calendar.date(byAdding: .day, value: 1, to: divineMercy)! }
                return lentSunday(day)
            case .easterMonday: return afterEaster(1)
            case .stAdalbert:
                // In Holy Week or the Easter octave it moves to the Monday after Divine Mercy Sunday
                let day = fixed(4, 23)
                if day >= palmSunday && day <= divineMercy { return calendar.date(byAdding: .day, value: 1, to: divineMercy)! }
                return day
            case .ourLadyQueenOfPoland: return fixed(5, 3)
            case .stStanislaus: return fixed(5, 8)
            case .ourLadyOfCzestochowa: return fixed(8, 26)
            case .stStephen: return fixed(12, 26)
            case .ashWednesday: return afterEaster(-46)
            case .palmSunday: return afterEaster(-7)
            case .holyThursday: return afterEaster(-3)
            case .goodFriday: return afterEaster(-2)
            case .holySaturday: return afterEaster(-1)
            case .easter: return easter
            case .divineMercy: return afterEaster(7)
            case .ascension: return afterEaster(language == .polish ? 42 : 39)
            case .pentecost: return afterEaster(49)
            case .trinity: return afterEaster(56)
            case .corpusChristi: return afterEaster(60)
            case .sacredHeart: return afterEaster(68)
            case .peterAndPaul: return fixed(6, 29)
            case .transfiguration: return fixed(8, 6)
            case .assumption: return fixed(8, 15)
            case .nativityOfMary: return fixed(9, 8)
            case .ourLadyOfTheRosary: return fixed(10, 7)
            case .allSaints: return fixed(11, 1)
            case .allSouls: return fixed(11, 2)
            case .christTheKing:
                return calendar.date(byAdding: .day, value: -7, to: Liturgy.firstSundayOfAdvent(year: year, calendar: calendar))!
            case .firstSundayOfAdvent: return Liturgy.firstSundayOfAdvent(year: year, calendar: calendar)
            case .immaculateConception: return fixed(12, 8)
            case .christmas: return fixed(12, 25)
            }
        }
    }

    /// The fourth Sunday before Christmas (between 27 November and 3 December)
    static func firstSundayOfAdvent(year: Int, calendar: Calendar = .current) -> Date {
        let christmas = calendar.date(from: DateComponents(year: year, month: 12, day: 25))!
        let weekday = calendar.component(.weekday, from: christmas)  // 1 = Sunday
        let back = weekday == 1 ? 7 : weekday - 1                     // the Sunday before Christmas
        return calendar.date(byAdding: .day, value: -(back + 21), to: christmas)!
    }

    /// The Sunday after 6 January – it closes the Christmas season
    static func baptismOfTheLord(year: Int, calendar: Calendar = .current) -> Date {
        let epiphany = calendar.date(from: DateComponents(year: year, month: 1, day: 6))!
        let weekday = calendar.component(.weekday, from: epiphany)
        return calendar.date(byAdding: .day, value: 8 - weekday, to: epiphany)!
    }

    static func season(on date: Date, calendar: Calendar = .current) -> Season {
        let day = calendar.startOfDay(for: date)
        let year = calendar.component(.year, from: day)
        let easter = Liturgy.easter(year: year, calendar: calendar)
        let ash = calendar.date(byAdding: .day, value: -46, to: easter)!
        let holyThursday = calendar.date(byAdding: .day, value: -3, to: easter)!
        let pentecost = Liturgy.pentecost(year: year, calendar: calendar)
        let advent = firstSundayOfAdvent(year: year, calendar: calendar)
        let christmas = calendar.date(from: DateComponents(year: year, month: 12, day: 25))!

        if day <= baptismOfTheLord(year: year, calendar: calendar) || day >= christmas { return .christmas }
        if day >= advent { return .advent }
        if day >= ash && day < holyThursday { return .lent }
        if day >= holyThursday && day < easter { return .triduum }
        if day >= easter && day <= pentecost { return .easter }
        return .ordinary
    }

    /// The feasts of a day (usually none or one), in the calendar of a language
    static func feasts(on date: Date, language: AppLanguage = .english, calendar: Calendar = .current) -> [Feast] {
        let year = calendar.component(.year, from: date)
        return Feast.all(for: language).filter {
            calendar.isDate($0.date(in: year, language: language, calendar: calendar), inSameDayAs: date)
        }
    }

    /// The next feasts from a day on (today's included), in date order
    static func upcoming(from date: Date, count: Int, language: AppLanguage = .english,
                         calendar: Calendar = .current) -> [(feast: Feast, date: Date)] {
        let today = calendar.startOfDay(for: date)
        let year = calendar.component(.year, from: today)
        let all = [year, year + 1].flatMap { y in
            Feast.all(for: language).map { ($0, $0.date(in: y, language: language, calendar: calendar)) }
        }
        return all.filter { $0.1 >= today }.sorted { $0.1 < $1.1 }.prefix(count).map { (feast: $0.0, date: $0.1) }
    }

    /// The nine days before Divine Mercy Sunday: from Good Friday to the Saturday after Easter
    static func isDivineMercyNovena(_ date: Date, calendar: Calendar = .current) -> Bool {
        let day = calendar.startOfDay(for: date)
        let year = calendar.component(.year, from: day)
        let goodFriday = Feast.goodFriday.date(in: year, calendar: calendar)
        let lastDay = calendar.date(byAdding: .day, value: 6, to: Feast.easter.date(in: year, calendar: calendar))!
        return day >= goodFriday && day <= lastDay
    }
}
