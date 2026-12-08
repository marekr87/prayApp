import SwiftUI

// MARK: - Seasonal challenges

/// A challenge for a season of the year: Advent and Lent with a prayer every day, May with the
/// rosary or the Litany of Loreto, October with the rosary. Shown on Home while the season lasts;
/// completing one unlocks its achievement. Everything is worked out from the prayer log.
struct Challenge: Equatable, Identifiable {
    enum Kind: String, CaseIterable {
        case advent, lent, may, october

        var titleKey: String { "challenge_\(rawValue)" }
        var descKey: String { "challenge_\(rawValue)_desc" }
        var achievementId: String { "challenge_\(rawValue)" }

        var symbol: String {
            switch self {
            case .advent: "candle.fill"
            case .lent: "cross.fill"
            case .may: "camera.macro"
            case .october: "circle.hexagongrid.fill"
            }
        }

        var tint: Color {
            switch self {
            case .advent, .lent: Color(red: 0.48, green: 0.30, blue: 0.66)
            case .may: Color(red: 0.35, green: 0.65, blue: 0.95)
            case .october: Color(red: 0.55, green: 0.45, blue: 0.95)
            }
        }

        /// Which prayers count for this challenge
        func counts(_ sessionId: String) -> Bool {
            switch self {
            case .advent, .lent: true
            case .may: SessionInfo.isRosary(sessionId) || sessionId == Litany.loreto.sessionId
            case .october: SessionInfo.isRosary(sessionId)
            }
        }
    }

    let kind: Kind
    /// The first and the last day of the season (start of day)
    let start: Date
    let end: Date
    /// How many days with prayer complete it
    let target: Int

    var id: String { "\(kind.rawValue).\(start.timeIntervalSince1970)" }

    func contains(_ day: Date) -> Bool { day >= start && day <= end }
}

enum Challenges {
    /// The challenge of a kind in a year (Advent: the one that starts in that year)
    static func challenge(_ kind: Challenge.Kind, year: Int, calendar: Calendar = .current) -> Challenge {
        func day(_ month: Int, _ day: Int) -> Date {
            calendar.date(from: DateComponents(year: year, month: month, day: day))!
        }
        switch kind {
        case .advent:
            let start = Liturgy.firstSundayOfAdvent(year: year, calendar: calendar)
            let end = day(12, 24)
            let days = (calendar.dateComponents([.day], from: start, to: end).day ?? 21) + 1
            return Challenge(kind: kind, start: start, end: end, target: days)
        case .lent:
            // From Ash Wednesday to Holy Saturday; the forty days of Lent
            let easter = Liturgy.easter(year: year, calendar: calendar)
            let start = calendar.date(byAdding: .day, value: -46, to: easter)!
            let end = calendar.date(byAdding: .day, value: -1, to: easter)!
            return Challenge(kind: kind, start: start, end: end, target: 40)
        case .may:
            return Challenge(kind: kind, start: day(5, 1), end: day(5, 31), target: 31)
        case .october:
            return Challenge(kind: kind, start: day(10, 1), end: day(10, 31), target: 31)
        }
    }

    /// The challenge going on that day, if any
    static func current(on date: Date = .now, calendar: Calendar = .current) -> Challenge? {
        let today = calendar.startOfDay(for: date)
        let year = calendar.component(.year, from: today)
        return Challenge.Kind.allCases.lazy
            .map { challenge($0, year: year, calendar: calendar) }
            .first { $0.contains(today) }
    }

    /// The prayers that count for the challenge, by the day they were prayed on
    static func entriesByDay(_ challenge: Challenge, log: [PrayerLogEntry],
                             calendar: Calendar = .current) -> [Date: [PrayerLogEntry]] {
        // Comparing with the bounds first – calendar calls only for the few entries of the season
        guard let after = calendar.date(byAdding: .day, value: 1, to: challenge.end) else { return [:] }
        let inSeason = log.filter { $0.date >= challenge.start && $0.date < after && challenge.kind.counts($0.sessionId) }
        return Dictionary(grouping: inSeason.filter { $0.countsAsPrayerDay(calendar: calendar) }) {
            calendar.startOfDay(for: $0.date)
        }
    }

    /// The days of the challenge with a prayer that counts for it
    static func days(_ challenge: Challenge, log: [PrayerLogEntry], calendar: Calendar = .current) -> Set<Date> {
        Set(entriesByDay(challenge, log: log, calendar: calendar).keys)
    }

    /// When the challenge was completed: the first prayer of the day that reached the target
    static func completion(_ challenge: Challenge, log: [PrayerLogEntry], calendar: Calendar = .current) -> Date? {
        let byDay = entriesByDay(challenge, log: log, calendar: calendar)
        guard byDay.count >= challenge.target else { return nil }
        let day = byDay.keys.sorted()[challenge.target - 1]
        return byDay[day]?.map(\.date).min()
    }
}

// MARK: - The challenge on Home

struct ChallengeRow: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app
    let challenge: Challenge

    var body: some View {
        let done = min(Challenges.days(challenge, log: app.log).count, challenge.target)
        let finished = done >= challenge.target
        HStack(spacing: 14) {
            Image(systemName: finished ? "checkmark.seal.fill" : challenge.kind.symbol)
                .font(.title2)
                .frame(width: 52, height: 52)
                .glassEffect(.regular.tint(challenge.kind.tint.opacity(0.55)), in: .circle)
            VStack(alignment: .leading, spacing: 5) {
                Text(loc.string(challenge.kind.titleKey))
                    .font(.headline)
                Text(loc.string(challenge.kind.descKey).replacingOccurrences(of: "%d", with: "\(challenge.target)"))
                    .font(.footnote)
                    .foregroundStyle(Color.primary.opacity(0.75))
                ProgressView(value: Double(done), total: Double(challenge.target))
                    .tint(challenge.kind.tint)
                Text("\(done) / \(challenge.target)")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Color.primary.opacity(0.75))
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 26))
        .accessibilityElement(children: .combine)
    }
}
