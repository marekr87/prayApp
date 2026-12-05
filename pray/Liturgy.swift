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
