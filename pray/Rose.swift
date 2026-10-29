import SwiftUI

// MARK: - Mysteries of the Living Rosary

extension MysterySet: Codable {}

/// One of the 20 rosary mysteries. In the Living Rosary (Róża Różańcowa) every member
/// prays the decade of one of them each day for a month.
struct RoseMystery: Hashable, Codable, Identifiable {
    let set: MysterySet
    /// 1…5 within the set
    let number: Int

    var id: String { "\(set.rawValue).\(number)" }

    /// All 20 in the usual order: joyful, luminous, sorrowful, glorious
    static let all: [RoseMystery] = MysterySet.allCases.flatMap { set in
        (1...5).map { RoseMystery(set: set, number: $0) }
    }

    /// Position in `all` (0…19)
    var index: Int { RoseMystery.all.firstIndex(of: self) ?? 0 }

    /// The mystery at a position; counting goes on around the circle (20 → 1)
    static func at(_ index: Int) -> RoseMystery {
        all[((index % all.count) + all.count) % all.count]
    }

    init(set: MysterySet, number: Int) {
        self.set = set
        self.number = number
    }

    /// From an identifier such as "sorrowful.3"
    init?(id: String) {
        let parts = id.split(separator: ".")
        guard parts.count == 2, let set = MysterySet(rawValue: String(parts[0])),
              let number = Int(parts[1]), (1...5).contains(number) else { return nil }
        self.init(set: set, number: number)
    }
}

// MARK: - When the mysteries change

/// The day each month on which every member moves on to the next mystery
enum RoseChangeDay: String, Codable, CaseIterable, Identifiable {
    case firstSunday, firstSaturday, firstDay

    var id: String { rawValue }

    var titleKey: String { "ui_rose_change_\(rawValue)" }

    /// The change day in the month of `date` (at midnight)
    func date(inMonthOf date: Date, calendar: Calendar = .current) -> Date {
        let first = calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date
        let weekday: Int
        switch self {
        case .firstDay: return first
        case .firstSunday: weekday = 1
        case .firstSaturday: weekday = 7
        }
        let offset = (weekday - calendar.component(.weekday, from: first) + 7) % 7
        return calendar.date(byAdding: .day, value: offset, to: first) ?? first
    }
}

// MARK: - Membership

/// Being a member of a rose: the mystery, the change day, the intention and – for the person
/// who leads the rose (zelator) – the list of members.
///
/// The mystery is not stored for every month. The app remembers which mystery was prayed in one
/// period (`anchorMystery` from `anchor`) and counts on from there: each change day moves to the
/// next of the 20 mysteries.
struct RoseMembership: Codable, Equatable, Identifiable {
    /// Each rose has its own id – one person can belong to several roses
    var id = UUID().uuidString
    var name = ""
    var anchorMystery: Int
    /// Start of the period in which `anchorMystery` was prayed (a change day)
    var anchor: Date
    var changeDay: RoseChangeDay = .firstSunday
    /// The common intention of the month
    var intention = ""
    /// Our Father, three Hail Marys and Glory Be before the decade (not every rose prays them)
    var includesIntroduction = false
    var joinedAt: Date

    // Zelator: members in order; member i prays the mystery after member i - 1
    var roster: [String] = []
    var rosterFirstMystery = 0
    var rosterAnchor: Date?

    /// The list of all roses
    static let listKey = "roses"
    /// Where a single rose was kept before several roses were possible
    static let legacyKey = "rose"

    /// Prayer identifier in the log and in saved progress, e.g. "rose.5F2A…"
    var sessionId: String { "rose.\(id)" }

    /// Joins with the mystery prayed in the current period
    init(mystery: RoseMystery, changeDay: RoseChangeDay = .firstSunday, name: String = "",
         intention: String = "", now: Date = .now, calendar: Calendar = .current) {
        self.changeDay = changeDay
        self.name = name
        self.intention = intention
        self.joinedAt = now
        self.anchorMystery = mystery.index
        self.anchor = changeDay.periodStart(containing: now, calendar: calendar)
    }

    // MARK: Rotation

    /// The mystery prayed on a given day
    func mystery(at date: Date = .now, calendar: Calendar = .current) -> RoseMystery {
        let periods = Self.months(from: anchor, to: changeDay.periodStart(containing: date, calendar: calendar),
                                  calendar: calendar)
        return RoseMystery.at(anchorMystery + periods)
    }

    /// Start of the current period and of the next one
    func periodStart(at date: Date = .now, calendar: Calendar = .current) -> Date {
        changeDay.periodStart(containing: date, calendar: calendar)
    }

    func nextChange(after date: Date = .now, calendar: Calendar = .current) -> Date {
        changeDay.nextChange(after: date, calendar: calendar)
    }

    /// Which month of the 20-month cycle this is since joining (1…20)
    func monthInCycle(at date: Date = .now, calendar: Calendar = .current) -> Int {
        let periods = Self.months(from: changeDay.periodStart(containing: joinedAt, calendar: calendar),
                                  to: changeDay.periodStart(containing: date, calendar: calendar), calendar: calendar)
        return periods % RoseMystery.all.count + 1
    }

    /// Sets the mystery of the current period by hand; counting goes on from it
    mutating func setMystery(_ mystery: RoseMystery, now: Date = .now, calendar: Calendar = .current) {
        anchorMystery = mystery.index
        anchor = changeDay.periodStart(containing: now, calendar: calendar)
    }

    /// Changes the change day and keeps the mystery of the current period
    mutating func setChangeDay(_ day: RoseChangeDay, now: Date = .now, calendar: Calendar = .current) {
        let current = mystery(at: now, calendar: calendar)
        changeDay = day
        setMystery(current, now: now, calendar: calendar)
    }

    // MARK: Zelator

    /// The mystery of the member at a position in the list
    func rosterMystery(at position: Int, on date: Date = .now, calendar: Calendar = .current) -> RoseMystery {
        let start = rosterAnchor ?? anchor
        let periods = Self.months(from: start, to: changeDay.periodStart(containing: date, calendar: calendar),
                                  calendar: calendar)
        return RoseMystery.at(rosterFirstMystery + position + periods)
    }

    /// Sets which mystery the first member prays in the current period
    mutating func setRosterFirstMystery(_ mystery: RoseMystery, now: Date = .now, calendar: Calendar = .current) {
        rosterFirstMystery = mystery.index
        rosterAnchor = changeDay.periodStart(containing: now, calendar: calendar)
    }

    /// Periods are counted in calendar months, by the month in which each period starts
    static func months(from start: Date, to end: Date, calendar: Calendar) -> Int {
        let from = calendar.dateComponents([.year, .month], from: start)
        let to = calendar.dateComponents([.year, .month], from: end)
        return ((to.year ?? 0) - (from.year ?? 0)) * 12 + ((to.month ?? 0) - (from.month ?? 0))
    }

    // MARK: Storage

    /// All roses; a rose saved before several roses were possible comes first
    static func loadAll(from defaults: UserDefaults = AppDefaults.store) -> [RoseMembership] {
        if let data = defaults.data(forKey: listKey),
           let roses = try? JSONDecoder().decode([RoseMembership].self, from: data) {
            return roses
        }
        if let data = defaults.data(forKey: legacyKey),
           let rose = try? JSONDecoder().decode(RoseMembership.self, from: data) {
            return [rose]
        }
        return []
    }

    static func saveAll(_ roses: [RoseMembership], to defaults: UserDefaults = AppDefaults.store) {
        if let data = try? JSONEncoder().encode(roses) { defaults.set(data, forKey: listKey) }
        defaults.removeObject(forKey: legacyKey)
    }

    // MARK: Decoding

    private enum CodingKeys: String, CodingKey {
        case id, name, anchorMystery, anchor, changeDay, intention, includesIntroduction, joinedAt
        case roster, rosterFirstMystery, rosterAnchor
    }

    /// Fields added later (such as the id) may be missing in older saved data
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        anchorMystery = try c.decode(Int.self, forKey: .anchorMystery)
        anchor = try c.decode(Date.self, forKey: .anchor)
        changeDay = try c.decodeIfPresent(RoseChangeDay.self, forKey: .changeDay) ?? .firstSunday
        intention = try c.decodeIfPresent(String.self, forKey: .intention) ?? ""
        includesIntroduction = try c.decodeIfPresent(Bool.self, forKey: .includesIntroduction) ?? false
        joinedAt = try c.decodeIfPresent(Date.self, forKey: .joinedAt) ?? anchor
        roster = try c.decodeIfPresent([String].self, forKey: .roster) ?? []
        rosterFirstMystery = try c.decodeIfPresent(Int.self, forKey: .rosterFirstMystery) ?? 0
        rosterAnchor = try c.decodeIfPresent(Date.self, forKey: .rosterAnchor)
    }
}

extension RoseChangeDay {
    /// The change day on or before `date`: the start of the period `date` belongs to
    func periodStart(containing date: Date, calendar: Calendar = .current) -> Date {
        let thisMonth = self.date(inMonthOf: date, calendar: calendar)
        if date >= thisMonth { return thisMonth }
        let previousMonth = calendar.date(byAdding: .month, value: -1, to: thisMonth) ?? thisMonth
        return self.date(inMonthOf: previousMonth, calendar: calendar)
    }

    /// The first change day after `date`
    func nextChange(after date: Date, calendar: Calendar = .current) -> Date {
        let start = periodStart(containing: date, calendar: calendar)
        let nextMonth = calendar.date(byAdding: .month, value: 1, to: start) ?? start
        return self.date(inMonthOf: nextMonth, calendar: calendar)
    }
}

// MARK: - The daily decade

extension Sessions {
    static let roseTint = Color(red: 0.90, green: 0.40, blue: 0.55)
    static let roseSymbol = "camera.macro"

    /// The decade of the rose: sign of the cross, the intention, the mystery with its meditation,
    /// optionally the introductory prayers, the decade with O My Jesus, and the sign of the cross.
    static func rose(mystery: RoseMystery, intention: String = "", includesIntroduction: Bool = false,
                     roseId: String = "") -> PrayerSession {
        let decade = mystery.number
        var steps: [PrayerStep] = []
        func add(_ key: String, decade: Int? = nil, beads: (total: Int, filled: Int)? = nil, literal: String? = nil) {
            steps.append(PrayerStep(id: steps.count, titleKey: key, bodyKey: key + "_prayer", decade: decade,
                                    beadTotal: beads?.total, beadFilled: beads?.filled ?? 0, literalBody: literal))
        }

        add("sign_of_the_cross")
        let intention = intention.trimmingCharacters(in: .whitespacesAndNewlines)
        if !intention.isEmpty { add("ui_rose_intention", literal: intention) }

        steps.append(PrayerStep(id: steps.count, titleKey: mystery.set.mysteryKey(decade),
                                bodyKey: mystery.set.descriptionKey(decade), decade: decade,
                                isAnnouncement: true, beadTotal: 10, beadFilled: 0))
        if includesIntroduction {
            add("holy_father", decade: decade)
            for i in 1...3 { add("hail_mary", decade: decade, beads: (3, i)) }
            add("glory_be", decade: decade)
        }
        add("holy_father", decade: decade, beads: (10, 0))
        for i in 1...10 { add("hail_mary", decade: decade, beads: (10, i)) }
        add("glory_be", decade: decade, beads: (10, 10))
        add("o_my_jesus", decade: decade, beads: (10, 10))
        add("sign_of_the_cross")

        return PrayerSession(id: roseId.isEmpty ? "rose" : "rose.\(roseId)", domain: .rosary, titleKey: "text_rose", symbol: roseSymbol,
                             tint: roseTint, mysterySet: mystery.set, steps: steps)
    }

    /// The decade for today from the saved membership
    static func rose(for membership: RoseMembership, at date: Date = .now) -> PrayerSession {
        rose(mystery: membership.mystery(at: date), intention: membership.intention,
             includesIntroduction: membership.includesIntroduction, roseId: membership.id)
    }
}

// MARK: - The rose counter

/// Statistics of a rose, computed from the prayer log.
/// With `roseId` only the decades of that rose count, without it the decades of all roses.
enum RoseStats {
    static func entries(_ log: [PrayerLogEntry], roseId: String? = nil) -> [PrayerLogEntry] {
        log.filter { entry in
            guard SessionInfo.isRose(entry.sessionId) else { return false }
            return roseId == nil || SessionInfo.roseId(for: entry.sessionId) == roseId
        }
    }

    static func days(_ log: [PrayerLogEntry], roseId: String? = nil, calendar: Calendar = .current) -> Set<Date> {
        Set(entries(log, roseId: roseId).map { calendar.startOfDay(for: $0.date) })
    }

    /// Days with the decade prayed in the period [start, end)
    static func daysPrayed(_ log: [PrayerLogEntry], roseId: String? = nil, from start: Date, to end: Date,
                           calendar: Calendar = .current) -> Int {
        days(log, roseId: roseId, calendar: calendar).filter { $0 >= calendar.startOfDay(for: start) && $0 < end }.count
    }

    /// Number of days in the period [start, end)
    static func periodLength(from start: Date, to end: Date, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: end)).day ?? 0
    }

    /// Days in a row with the decade, up to today (or yesterday, if today's is still to come)
    static func streak(_ log: [PrayerLogEntry], roseId: String? = nil, now: Date = .now,
                       calendar: Calendar = .current) -> Int {
        let prayed = days(log, roseId: roseId, calendar: calendar)
        var day = calendar.startOfDay(for: now)
        if !prayed.contains(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day), prayed.contains(yesterday) else {
                return 0
            }
            day = yesterday
        }
        var count = 0
        while prayed.contains(day) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    static func prayedToday(_ log: [PrayerLogEntry], roseId: String? = nil, now: Date = .now,
                            calendar: Calendar = .current) -> Bool {
        days(log, roseId: roseId, calendar: calendar).contains(calendar.startOfDay(for: now))
    }

    static func total(_ log: [PrayerLogEntry], roseId: String? = nil) -> Int {
        entries(log, roseId: roseId).count
    }

    /// Everything the rose screens show, computed once when the log changes (screens only read it)
    static func summary(_ log: [PrayerLogEntry], roseId: String, calendar: Calendar = .current) -> RoseSummary {
        let own = entries(log, roseId: roseId)
        let days = Set(own.map { calendar.startOfDay(for: $0.date) })
        return RoseSummary(days: days, total: own.count, run: PrayerLog.latestRun(days, calendar: calendar),
                           achievements: achievements(own, roseId: roseId, calendar: calendar))
    }

    /// Achievements of one rose: the rose achievements evaluated on the decades of that rose only
    static func achievements(_ log: [PrayerLogEntry], roseId: String,
                             calendar: Calendar = .current) -> [AchievementStatus] {
        let statuses = Achievements.evaluate(entries(log, roseId: roseId), calendar: calendar)
        return Achievements.roseIds.compactMap { statuses[$0] }
    }
}

/// The counter of one rose, kept in the app state
struct RoseSummary: Equatable {
    var days: Set<Date> = []
    var total = 0
    var run: PrayerRun?
    var achievements: [AchievementStatus] = []

    func daysPrayed(from start: Date, to end: Date, calendar: Calendar = .current) -> Int {
        let first = calendar.startOfDay(for: start)
        return days.filter { $0 >= first && $0 < end }.count
    }

    func streak(now: Date = .now, calendar: Calendar = .current) -> Int {
        PrayerLog.streak(run, now: now, calendar: calendar)
    }

    func prayedToday(now: Date = .now, calendar: Calendar = .current) -> Bool {
        days.contains(calendar.startOfDay(for: now))
    }
}

// MARK: - Texts

extension Localizer {
    /// "3. The Crowning with Thorns" – in the rosary language
    func roseMysteryTitle(_ mystery: RoseMystery) -> String {
        "\(mystery.number). \(string(mystery.set.mysteryKey(mystery.number), for: .rosary))"
    }

    /// "Sorrowful Mysteries · 3. The Crowning with Thorns"
    func roseMysteryFullTitle(_ mystery: RoseMystery) -> String {
        "\(string(mystery.set.titleKey, for: .rosary)) · \(roseMysteryTitle(mystery))"
    }

    /// The name of a rose; unnamed roses are told apart by their position in the list
    func roseName(_ rose: RoseMembership, in roses: [RoseMembership]) -> String {
        if !rose.name.isEmpty { return rose.name }
        guard roses.count > 1, let index = roses.firstIndex(where: { $0.id == rose.id }) else { return title("text_rose") }
        return "\(title("text_rose")) \(index + 1)"
    }

    /// The list of members with their mysteries, for the zelator to send to the rose
    func roseRosterText(_ rose: RoseMembership, now: Date = .now) -> String {
        let start = rose.periodStart(at: now)
        var lines: [String] = []
        let heading = rose.name.isEmpty ? title("text_rose") : "\(title("text_rose")) – \(rose.name)"
        lines.append(heading)
        lines.append(string("ui_rose_list_title")
            .replacingOccurrences(of: "%@", with: format(start, Date.FormatStyle().day().month(.wide).year())))
        lines.append("")
        for (position, member) in rose.roster.enumerated() {
            let name = member.trimmingCharacters(in: .whitespaces).isEmpty ? "\(position + 1)." : member
            lines.append("\(position + 1). \(name) – \(roseMysteryFullTitle(rose.rosterMystery(at: position, on: now)))")
        }
        if !rose.intention.isEmpty {
            lines.append("")
            lines.append("\(string("ui_rose_intention")): \(rose.intention)")
        }
        lines.append("")
        lines.append("Pray")
        return lines.joined(separator: "\n")
    }
}
