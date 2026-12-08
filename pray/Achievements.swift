import SwiftUI

// MARK: - Achievement definition

struct Achievement: Identifiable, Hashable {
    let id: String
    let symbol: String
    let tint: Color
    let titleKey: String
    /// Description; "%d" is replaced with the target value
    let descKey: String
    let target: Int
    /// Show the number on the badge (tiered achievements)
    var showsTarget = false
}

struct AchievementStatus: Hashable {
    let achievement: Achievement
    /// Progress 0…target
    let value: Int
    let unlockedAt: Date?

    var isUnlocked: Bool { unlockedAt != nil }
    var fraction: Double { Double(value) / Double(max(achievement.target, 1)) }
}

// MARK: - List and evaluation (everything is derived from the prayer log)

enum Achievements {
    private static let gold = Color(red: 0.95, green: 0.74, blue: 0.30)
    private static let violet = Color(red: 0.55, green: 0.45, blue: 0.95)
    private static let rose = Color(red: 0.88, green: 0.45, blue: 0.64)
    private static let flame = Color(red: 0.96, green: 0.52, blue: 0.25)
    private static let sky = Color(red: 0.35, green: 0.65, blue: 0.95)
    private static let night = Color(red: 0.32, green: 0.36, blue: 0.78)
    private static let mint = Color(red: 0.30, green: 0.75, blue: 0.62)

    /// Streak thresholds (prayer days in a row)
    static let streakTargets = [3, 7, 14, 30, 50, 100, 365]
    /// Thresholds for the total number of prayer days
    static let prayerDayTargets = [10, 50, 100, 200, 365, 500, 1000]
    static let rosaryTargets = [10, 25, 50, 100, 250, 500, 1000]
    static let chapletTargets = [10, 50, 100]
    static let angelusTargets = [30, 100]
    static let intentionTargets = [10, 50]
    static let litanyTargets = [10, 50]

    /// Tiered achievements: one per threshold, id in the form "prefix_threshold"
    private static func tiered(_ prefix: String, _ targets: [Int], symbol: String, tint: Color,
                               titleKey: String, descKey: String) -> [Achievement] {
        targets.map {
            Achievement(id: "\(prefix)_\($0)", symbol: symbol, tint: tint,
                        titleKey: titleKey, descKey: descKey, target: $0, showsTarget: true)
        }
    }

    static let all: [Achievement] = [
        Achievement(id: "first", symbol: "sparkles", tint: gold,
                    titleKey: "ach_first", descKey: "ach_first_desc", target: 1),
    ]
    + tiered("rosary", rosaryTargets, symbol: "circle.hexagongrid.fill", tint: violet,
             titleKey: "ach_rosary", descKey: "ach_rosary_desc")
    + [
        Achievement(id: "all_mysteries", symbol: "square.grid.2x2.fill", tint: sky,
                    titleKey: "ach_all_mysteries", descKey: "ach_all_mysteries_desc", target: 4),
        Achievement(id: "full_day", symbol: "sun.max.fill", tint: gold,
                    titleKey: "ach_full_day", descKey: "ach_full_day_desc", target: 4),
        Achievement(id: "october", symbol: "leaf.fill", tint: flame,
                    titleKey: "ach_october", descKey: "ach_october_desc", target: 10),

        Achievement(id: "chaplet_first", symbol: "drop.fill", tint: SessionInfo.chapletTint,
                    titleKey: "ach_chaplet_first", descKey: "ach_chaplet_first_desc", target: 1),
        Achievement(id: "chaplet_hour", symbol: "clock.fill", tint: SessionInfo.chapletTint,
                    titleKey: "ach_chaplet_hour", descKey: "ach_chaplet_hour_desc", target: 1),
        Achievement(id: "chaplet_novena", symbol: "9.circle.fill", tint: SessionInfo.chapletTint,
                    titleKey: "ach_chaplet_novena", descKey: "ach_chaplet_novena_desc", target: 9),
    ]
    + tiered("chaplet", chapletTargets, symbol: "drop.circle.fill", tint: SessionInfo.chapletTint,
             titleKey: "ach_chaplets", descKey: "ach_chaplets_desc")
    + tiered("streak", streakTargets, symbol: "flame.fill", tint: flame,
             titleKey: "ach_streak", descKey: "ach_streak_desc")
    + tiered("days", prayerDayTargets, symbol: "calendar.badge.checkmark", tint: mint,
             titleKey: "ach_days", descKey: "ach_days_desc")
    + [
        Achievement(id: "pompeian_27", symbol: "hands.sparkles.fill", tint: rose,
                    titleKey: "ach_pompeian_27", descKey: "ach_pompeian_27_desc", target: 27),
        Achievement(id: "pompeian_54", symbol: "rosette", tint: rose,
                    titleKey: "ach_pompeian_54", descKey: "ach_pompeian_54_desc", target: 54),

        Achievement(id: "rose_month", symbol: Sessions.roseSymbol, tint: Sessions.roseTint,
                    titleKey: "ach_rose_month", descKey: "ach_rose_month_desc", target: 30),
        Achievement(id: "rose_cycle", symbol: "circle.dotted.circle", tint: Sessions.roseTint,
                    titleKey: "ach_rose_cycle", descKey: "ach_rose_cycle_desc", target: 20),

        Achievement(id: "morning", symbol: "sunrise.fill", tint: sky,
                    titleKey: "ach_morning", descKey: "ach_morning_desc", target: 1),
        Achievement(id: "evening", symbol: "moon.stars.fill", tint: night,
                    titleKey: "ach_evening", descKey: "ach_evening_desc", target: 1),
        Achievement(id: "trio", symbol: "square.stack.3d.up.fill", tint: gold,
                    titleKey: "ach_trio", descKey: "ach_trio_desc", target: 3),
        Achievement(id: "night_watch", symbol: "moon.fill", tint: night,
                    titleKey: "ach_night_watch", descKey: "ach_night_watch_desc", target: 1),

        Achievement(id: "angelus_first", symbol: "bell.fill", tint: gold,
                    titleKey: "ach_angelus_first", descKey: "ach_angelus_first_desc", target: 1),
        Achievement(id: "angelus_noon", symbol: "sun.max.circle.fill", tint: gold,
                    titleKey: "ach_angelus_noon", descKey: "ach_angelus_noon_desc", target: 1),
    ]
    + tiered("angelus", angelusTargets, symbol: "bell.badge.fill", tint: gold,
             titleKey: "ach_angelus", descKey: "ach_angelus_desc")
    + [
        Achievement(id: "may", symbol: "camera.macro", tint: sky,
                    titleKey: "ach_may", descKey: "ach_may_desc", target: 10),
        Achievement(id: "first_saturdays", symbol: "5.circle.fill", tint: sky,
                    titleKey: "ach_first_saturdays", descKey: "ach_first_saturdays_desc", target: 5),
        Achievement(id: "first_fridays", symbol: "heart.fill", tint: rose,
                    titleKey: "ach_first_fridays", descKey: "ach_first_fridays_desc", target: 9),
        Achievement(id: "christmas", symbol: "star.fill", tint: gold,
                    titleKey: "ach_christmas", descKey: "ach_christmas_desc", target: 1),
        Achievement(id: "easter", symbol: "sun.horizon.fill", tint: gold,
                    titleKey: "ach_easter", descKey: "ach_easter_desc", target: 1),

        Achievement(id: "intention_first", symbol: "heart.text.square.fill", tint: mint,
                    titleKey: "ach_intention_first", descKey: "ach_intention_first_desc", target: 1),
    ]
    + tiered("intentions", intentionTargets, symbol: "heart.text.square.fill", tint: mint,
             titleKey: "ach_intentions", descKey: "ach_intentions_desc")
    + [
        Achievement(id: "litany_first", symbol: "list.star", tint: Litany.tint,
                    titleKey: "ach_litany_first", descKey: "ach_litany_first_desc", target: 1),
    ]
    + tiered("litanies", litanyTargets, symbol: "list.star", tint: Litany.tint,
             titleKey: "ach_litanies", descKey: "ach_litanies_desc")
    + [
        Achievement(id: "viacrucis_first", symbol: WayOfTheCross.symbol, tint: WayOfTheCross.tint,
                    titleKey: "ach_viacrucis_first", descKey: "ach_viacrucis_first_desc", target: 1),
        Achievement(id: "good_friday", symbol: "hourglass", tint: WayOfTheCross.tint,
                    titleKey: "ach_good_friday", descKey: "ach_good_friday_desc", target: 1),
    ]
    // The seasonal challenges (Challenges): completed in any year
    + Challenge.Kind.allCases.map { kind in
        Achievement(id: kind.achievementId, symbol: kind.symbol, tint: kind.tint,
                    titleKey: kind.titleKey, descKey: "ach_challenge_desc", target: 1)
    }

    static let byId: [String: Achievement] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    /// Achievements of the Living Rosary – also shown and shared for each rose separately
    static let roseIds = ["rose_month", "rose_cycle"]

    // Identifiers of the tiered achievements, built once instead of for every log entry
    private static let prayerDayIds = prayerDayTargets.map { "days_\($0)" }
    private static let streakIds = streakTargets.map { "streak_\($0)" }
    private static let rosaryIds = rosaryTargets.map { "rosary_\($0)" }
    private static let chapletIds = chapletTargets.map { "chaplet_\($0)" }
    private static let angelusIds = angelusTargets.map { "angelus_\($0)" }
    private static let intentionIds = intentionTargets.map { "intentions_\($0)" }
    private static let litanyIds = litanyTargets.map { "litanies_\($0)" }

    /// The achievements of version 1.4, when cards came with the collection. Every achievement
    /// brings bonus cards, and the cards are drawn again from the whole log on every change – so an
    /// achievement added later and counted backwards would shuffle the cards already collected.
    /// The later ones therefore bring cards only when earned after `laterCardsSince`.
    static let originalIds: Set<String> = Set(["first", "all_mysteries", "full_day", "october",
        "chaplet_first", "chaplet_hour", "chaplet_novena", "pompeian_27", "pompeian_54",
        "rose_month", "rose_cycle", "morning", "evening", "trio"]
        + [3, 7, 14, 30, 50, 100, 365].map { "streak_\($0)" }
        + [10, 50, 100, 365].map { "days_\($0)" }
        + [10, 25, 50, 100, 250].map { "rosary_\($0)" }
        + [10, 50].map { "chaplet_\($0)" })
    /// When the achievements added in version 1.5 start bringing cards (1 February 2027, UTC)
    static let laterCardsSince = Date(timeIntervalSince1970: 1_801_440_000)

    /// Whether the achievement brings bonus cards to the collection
    static func bringsCards(_ status: AchievementStatus) -> Bool {
        guard let date = status.unlockedAt else { return false }
        return originalIds.contains(status.achievement.id) || date >= laterCardsSince
    }

    /// Walks the log chronologically and records when each achievement was unlocked.
    static func evaluate(_ log: [PrayerLogEntry], calendar: Calendar = .current) -> [String: AchievementStatus] {
        var values: [String: Int] = [:]
        var dates: [String: Date] = [:]

        func bump(_ id: String, to value: Int, at date: Date) {
            values[id] = max(values[id] ?? 0, value)
            if dates[id] == nil, let achievement = byId[id], value >= achievement.target {
                dates[id] = date
            }
        }

        func nextDay(_ day: Date) -> Date? { calendar.date(byAdding: .day, value: 1, to: day) }

        var total = 0, rosaries = 0, chaplets = 0, pompeianParts = 0
        var sets = Set<String>()
        var setsByDay: [Date: Set<String>] = [:]
        var octoberByYear: [Int: Int] = [:]
        var lastDay: Date?, run = 0
        var graceMonths = Set<Int>()
        var lastChapletDay: Date?, chapletRun = 0
        var lastRoseDay: Date?, roseRun = 0
        var roseMysteries = Set<String>()
        var prayerDays = Set<Date>()
        var kindsByDay: [Date: Set<String>] = [:]
        var angeluses = 0, intentions = 0, litanies = 0
        var mayByYear: [Int: Int] = [:]
        var easterByYear: [Int: Date] = [:]
        // First Saturdays and first Fridays: the last month counted (year * 12 + month) and the run
        var lastSaturdayMonth: Int?, saturdayRun = 0
        var lastFridayMonth: Int?, fridayRun = 0

        /// Months in a row: the same month keeps the run, the next one extends it, a gap starts again
        func monthRun(_ month: Int, last: inout Int?, run: inout Int) -> Int {
            if let previous = last, previous == month { return run }
            run = last == month - 1 ? run + 1 : 1
            last = month
            return run
        }

        for entry in log.sorted(by: { $0.date < $1.date }) {
            let date = entry.date
            let day = calendar.startOfDay(for: date)
            // One calendar lookup for all components – calendar calls are the slowest part
            let components = calendar.dateComponents([.year, .month, .day, .hour, .weekday], from: date)
            let hour = components.hour ?? 12
            let year = components.year ?? 0
            let month = components.month ?? 1
            let dayOfMonth = components.day ?? 1
            // Prayers added afterwards are stored at midday – their hour is not known
            let knownHour = entry.timeUnknown == true ? nil : components.hour

            total += 1
            bump("first", to: total, at: date)

            // Prayer day: a prayer started and finished on the same day
            if entry.countsAsPrayerDay(calendar: calendar) {
                prayerDays.insert(day)
                for id in prayerDayIds { bump(id, to: prayerDays.count, at: date) }

                // Prayer days in a row; one missed day a month is protected (StreakGrace)
                if let last = lastDay, last != day {
                    if nextDay(last) == day {
                        run += 1
                    } else if let missed = nextDay(last), nextDay(missed) == day,
                              StreakGrace.canBridge(missed, usedMonths: graceMonths, calendar: calendar) {
                        run += 2
                        graceMonths.insert(StreakGrace.monthKey(missed, calendar: calendar))
                    } else {
                        run = 1
                        graceMonths = []
                    }
                } else if lastDay == nil {
                    run = 1
                }
                lastDay = day
                for id in streakIds { bump(id, to: run, at: date) }
            }

            if hour < 7 { bump("morning", to: 1, at: date) }
            if hour >= 21 { bump("evening", to: 1, at: date) }
            if let knownHour, knownHour < 4 { bump("night_watch", to: 1, at: date) }

            // Feasts
            if month == 12 && dayOfMonth == 25 { bump("christmas", to: 1, at: date) }
            let easter: Date
            if let known = easterByYear[year] {
                easter = known
            } else {
                easter = Liturgy.easter(year: year, calendar: calendar)
                easterByYear[year] = easter
            }
            if calendar.isDate(easter, inSameDayAs: day) { bump("easter", to: 1, at: date) }
            if entry.sessionId == WayOfTheCross.sessionId {
                bump("viacrucis_first", to: 1, at: date)
                // Good Friday: two days before Easter
                if let goodFriday = calendar.date(byAdding: .day, value: -2, to: easter),
                   calendar.isDate(goodFriday, inSameDayAs: day) { bump("good_friday", to: 1, at: date) }
            }

            // The first Friday of the month (any prayer), nine months in a row
            if components.weekday == 6 && dayOfMonth <= 7 {
                let run = monthRun(year * 12 + month, last: &lastFridayMonth, run: &fridayRun)
                bump("first_fridays", to: run, at: date)
            }

            if entry.intentionId != nil {
                intentions += 1
                bump("intention_first", to: intentions, at: date)
                for id in intentionIds { bump(id, to: intentions, at: date) }
            }

            // Rosary, chaplet and novena on the same day
            // The rosary with additions is a rosary as well
            let kind = SessionInfo.isRosary(entry.sessionId)
                ? "rosary" : entry.sessionId.split(separator: ".").first.map(String.init) ?? entry.sessionId
            kindsByDay[day, default: []].insert(kind)
            bump("trio", to: kindsByDay[day]?.count ?? 0, at: date)

            if SessionInfo.isRosary(entry.sessionId), let set = SessionInfo.mysterySet(for: entry.sessionId) {
                rosaries += 1
                for id in rosaryIds { bump(id, to: rosaries, at: date) }

                sets.insert(set.rawValue)
                bump("all_mysteries", to: sets.count, at: date)

                setsByDay[day, default: []].insert(set.rawValue)
                bump("full_day", to: setsByDay[day]?.count ?? 0, at: date)

                if month == 10 {
                    octoberByYear[year, default: 0] += 1
                    bump("october", to: octoberByYear[year] ?? 0, at: date)
                } else if month == 5 {
                    mayByYear[year, default: 0] += 1
                    bump("may", to: mayByYear[year] ?? 0, at: date)
                }

                // The first Saturday of the month, five months in a row
                if components.weekday == 7 && dayOfMonth <= 7 {
                    let run = monthRun(year * 12 + month, last: &lastSaturdayMonth, run: &saturdayRun)
                    bump("first_saturdays", to: run, at: date)
                }
            } else if entry.sessionId == "chaplet" {
                chaplets += 1
                bump("chaplet_first", to: chaplets, at: date)
                for id in chapletIds { bump(id, to: chaplets, at: date) }

                if hour == 15 { bump("chaplet_hour", to: 1, at: date) }

                if let last = lastChapletDay, last != day {
                    chapletRun = nextDay(last) == day ? chapletRun + 1 : 1
                } else if lastChapletDay == nil {
                    chapletRun = 1
                }
                lastChapletDay = day
                bump("chaplet_novena", to: chapletRun, at: date)
            } else if SessionInfo.isRose(entry.sessionId) {
                // The decade of the Living Rosary: days in a row and the different mysteries
                if let last = lastRoseDay, last != day {
                    roseRun = nextDay(last) == day ? roseRun + 1 : 1
                } else if lastRoseDay == nil {
                    roseRun = 1
                }
                lastRoseDay = day
                bump("rose_month", to: roseRun, at: date)
                if let mystery = entry.roseMystery { roseMysteries.insert(mystery) }
                bump("rose_cycle", to: roseMysteries.count, at: date)
            } else if entry.sessionId == "angelus" || entry.sessionId == "regina" {
                angeluses += 1
                bump("angelus_first", to: angeluses, at: date)
                for id in angelusIds { bump(id, to: angeluses, at: date) }
                if knownHour == 12 { bump("angelus_noon", to: 1, at: date) }
            } else if entry.sessionId.hasPrefix(Litany.idPrefix) {
                litanies += 1
                bump("litany_first", to: litanies, at: date)
                for id in litanyIds { bump(id, to: litanies, at: date) }
            } else if entry.sessionId.hasPrefix("pompeian.") {
                // One novena day = three parts
                pompeianParts += 1
                let days = pompeianParts / 3
                bump("pompeian_27", to: days, at: date)
                bump("pompeian_54", to: days, at: date)
            }
        }

        // The seasonal challenges, in every year of the log
        if let first = log.map(\.date).min(), let last = log.map(\.date).max() {
            let years = calendar.component(.year, from: first)...calendar.component(.year, from: last)
            for kind in Challenge.Kind.allCases {
                for year in years {
                    let challenge = Challenges.challenge(kind, year: year, calendar: calendar)
                    if let completed = Challenges.completion(challenge, log: log, calendar: calendar) {
                        bump(kind.achievementId, to: 1, at: completed)
                    }
                }
            }
        }

        var result: [String: AchievementStatus] = [:]
        for achievement in all {
            result[achievement.id] = AchievementStatus(
                achievement: achievement,
                value: min(values[achievement.id] ?? 0, achievement.target),
                unlockedAt: dates[achievement.id]
            )
        }
        return result
    }

    static func unlockedIds(_ log: [PrayerLogEntry]) -> Set<String> {
        Set(evaluate(log).values.filter(\.isUnlocked).map(\.achievement.id))
    }
}

extension Localizer {
    func achievementTitle(_ achievement: Achievement) -> String {
        string(achievement.titleKey)
    }

    func achievementDescription(_ achievement: Achievement) -> String {
        string(achievement.descKey).replacingOccurrences(of: "%d", with: "\(achievement.target)")
    }
}
