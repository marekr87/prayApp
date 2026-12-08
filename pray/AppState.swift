import SwiftUI
import Observation

// MARK: - Where the data is stored

/// Where the app keeps its data. UI tests launch the app with "-uiTesting": it then uses a separate
/// store that is emptied at every launch, so running the tests never touches real progress or history.
enum AppDefaults {
    static let isUITesting = ProcessInfo.processInfo.arguments.contains("-uiTesting")

    static let store: UserDefaults = {
        let suiteName = "marekr.pray.uitests"
        guard isUITesting, let suite = UserDefaults(suiteName: suiteName) else { return .standard }
        suite.removePersistentDomain(forName: suiteName)
        return suite
    }()
}

// MARK: - Pompeian novena progress (54 days)

struct PompeianProgress: Codable, Equatable {
    static let totalDays = 54
    static let petitionDays = 27

    var day = 1
    /// Rosary parts prayed today (MysterySet rawValue)
    var done: [String] = []

    var isFinished: Bool { day > Self.totalDays }
    var isPetition: Bool { day <= Self.petitionDays }
    var displayDay: Int { min(day, Self.totalDays) }

    /// 0…1 – a whole day counts as three parts
    var fraction: Double {
        let completedDays = Double(min(day - 1, Self.totalDays))
        let partial = isFinished ? 0 : Double(done.count) / Double(MysterySet.pompeianParts.count)
        return (completedDays + partial) / Double(Self.totalDays)
    }

    /// Records a finished part and reports what was completed (a part or the whole day).
    mutating func complete(_ set: MysterySet) -> PrayerCompletion.Kind {
        guard !isFinished else {
            return .pompeianPart(set, day: Self.totalDays, partsDone: MysterySet.pompeianParts.count)
        }
        if !done.contains(set.rawValue) { done.append(set.rawValue) }
        let finishedDay = day
        let required = Set(MysterySet.pompeianParts.map(\.rawValue))
        if required.isSubset(of: Set(done)) {
            day += 1
            done = []
            return .pompeianDay(finishedDay)
        }
        return .pompeianPart(set, day: finishedDay, partsDone: done.count)
    }
}

// MARK: - Finished prayer (for the summary and sharing)

struct PrayerCompletion: Identifiable, Equatable {
    enum Kind: Equatable {
        case rosary(MysterySet)
        /// The rosary with additions
        case additions(MysterySet)
        case chaplet
        /// A novena part; the day and how many parts of that day have been prayed
        case pompeianPart(MysterySet, day: Int, partsDone: Int)
        /// A whole novena day completed (all three parts)
        case pompeianDay(Int)
        /// The daily decade of a rose of the Living Rosary
        case rose(RoseMystery, roseId: String)
        /// A prayer known by its session id: the Angelus, the Regina Caeli, a litany
        case prayer(String)
    }

    let id = UUID()
    let kind: Kind
    let date: Date

    /// Prayer identifier as in the log (for name, icon and color)
    var sessionId: String {
        switch kind {
        case .rosary(let set): "rosary.\(set.rawValue)"
        case .additions(let set): "\(RosaryAdditions.idPrefix)\(set.rawValue)"
        case .chaplet: "chaplet"
        case .pompeianPart(let set, _, _): "pompeian.\(set.rawValue)"
        case .pompeianDay: "pompeian.glorious"
        case .rose(_, let roseId): "rose.\(roseId)"
        case .prayer(let id): id
        }
    }
}

// MARK: - Log of finished prayers

struct PrayerLogEntry: Codable, Identifiable, Hashable {
    var id = UUID()
    let date: Date
    /// e.g. "rosary.glorious", "chaplet", "pompeian.joyfull"
    let sessionId: String
    /// When the prayer was started (missing in older entries)
    var startedAt: Date? = nil
    /// Marked as prayed outside the app (e.g. in church) instead of going through the steps
    var outsideApp: Bool? = nil
    /// Added afterwards to an earlier day – the time of day is not known (stored as midday)
    var timeUnknown: Bool? = nil
    /// For the decade of the Living Rosary: which mystery it was (e.g. "sorrowful.3")
    var roseMystery: String? = nil
    /// The intention the prayer was offered for – its id and its words at that time
    /// (kept in the history even if the intention is later changed or deleted)
    var intentionId: UUID? = nil
    var intention: String? = nil

    /// A prayer started and finished on the same day – counts towards prayer days.
    /// Older entries without a start date are treated as counted.
    func countsAsPrayerDay(calendar: Calendar = .current) -> Bool {
        guard let startedAt else { return true }
        return calendar.isDate(startedAt, inSameDayAs: date)
    }
}

// MARK: - Calculations on the log (shared by the app state and the tests)

/// The latest run of consecutive prayer days: its last day and how many days it has
struct PrayerRun: Equatable {
    let lastDay: Date
    let length: Int
    /// The missed day right after the run that would still be protected (see StreakGrace) –
    /// while it is yesterday, the run goes on
    var graceDay: Date? = nil
}

/// Protecting the streak: one missed day in a calendar month does not break it and counts as a day
/// of the run. Only days from `since` on – earlier runs stay as they were, so the streak
/// achievements (and the cards they bring) earned before do not change.
enum StreakGrace {
    static let since = Achievements.laterCardsSince

    /// Whether the missed day can be protected, when the run already protected days in `usedMonths`
    static func canBridge(_ missed: Date, usedMonths: Set<Int>, calendar: Calendar) -> Bool {
        missed >= since && !usedMonths.contains(monthKey(missed, calendar: calendar))
    }

    static func monthKey(_ date: Date, calendar: Calendar) -> Int {
        let components = calendar.dateComponents([.year, .month], from: date)
        return (components.year ?? 0) * 12 + (components.month ?? 0)
    }
}

enum PrayerLog {
    static func entries(_ log: [PrayerLogEntry], on day: Date, calendar: Calendar = .current) -> [PrayerLogEntry] {
        // Comparing dates with the day's bounds is much faster than a calendar call per entry
        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        return log.filter { $0.date >= start && $0.date < end }
            .sorted { $0.date < $1.date }
    }

    /// Days on which at least one prayer was started and finished on the same day
    static func prayerDays(_ log: [PrayerLogEntry], calendar: Calendar = .current) -> Set<Date> {
        Set(log.filter { $0.countsAsPrayerDay(calendar: calendar) }.map { calendar.startOfDay(for: $0.date) })
    }

    /// Number of consecutive prayer days (up to today or yesterday)
    static func streak(_ log: [PrayerLogEntry], now: Date = .now, calendar: Calendar = .current) -> Int {
        streak(latestRun(prayerDays(log, calendar: calendar), grace: true, calendar: calendar), now: now, calendar: calendar)
    }

    /// The run of consecutive days ending at the latest prayer day – computed once when the log changes
    /// With `grace`, one missed day a month between prayer days is protected (StreakGrace).
    static func latestRun(_ days: Set<Date>, grace: Bool = false, calendar: Calendar = .current) -> PrayerRun? {
        guard let last = days.max() else { return nil }
        var length = 0
        var usedMonths = Set<Int>()
        var day = last
        while true {
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            if days.contains(day) {
                length += 1
            } else if grace, let before = calendar.date(byAdding: .day, value: -1, to: day), days.contains(before),
                      StreakGrace.canBridge(day, usedMonths: usedMonths, calendar: calendar) {
                // A single missed day inside the run
                length += 1
                usedMonths.insert(StreakGrace.monthKey(day, calendar: calendar))
            } else {
                break
            }
            day = previous
        }
        var graceDay: Date?
        if grace, let next = calendar.date(byAdding: .day, value: 1, to: last),
           StreakGrace.canBridge(next, usedMonths: usedMonths, calendar: calendar) {
            graceDay = next
        }
        return PrayerRun(lastDay: last, length: length, graceDay: graceDay)
    }

    /// The current streak: the latest run counts while it ends today or yesterday. Cheap enough for every redraw.
    static func streak(_ run: PrayerRun?, now: Date = .now, calendar: Calendar = .current) -> Int {
        guard let run else { return 0 }
        let today = calendar.startOfDay(for: now)
        if run.lastDay == today { return run.length }
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return 0 }
        if run.lastDay == yesterday { return run.length }
        // Yesterday was missed, but it is protected: today can still continue the run
        if let graceDay = run.graceDay, graceDay == yesterday { return run.length }
        return 0
    }
}

// MARK: - App state

@MainActor
@Observable
final class AppState {
    private(set) var completedRosaries: Int
    private(set) var completedChaplets: Int
    private(set) var pompeian: PompeianProgress
    private(set) var log: [PrayerLogEntry] {
        didSet { refreshLogStatistics() }
    }
    /// Achievements unlocked by the latest prayers – shown as a toast
    private(set) var newlyUnlocked: [String] = []
    /// Set after a prayer when it is a good moment to ask for a rating (see ReviewPrompt)
    var wantsReview = false
    /// The most recently finished prayer – shows a summary with sharing
    var completion: PrayerCompletion?
    /// The roses of the Living Rosary the user belongs to (in the order they were added)
    var roses: [RoseMembership] = [] {
        didSet {
            guard roses != oldValue else { return }
            RoseMembership.saveAll(roses, to: defaults)
            if !isMerging { defaults.set(Date.now, forKey: SyncKeys.rosesUpdated) }
            if roses.map(\.id) != oldValue.map(\.id) { refreshRoseSummaries() }
        }
    }

    /// The user's own prayer intentions, newest first
    var intentions: [PrayerIntention] = [] {
        didSet {
            guard intentions != oldValue else { return }
            PrayerIntention.saveAll(intentions, to: defaults)
        }
    }

    func addIntention(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        intentions.insert(PrayerIntention(text: trimmed), at: 0)
    }

    func updateIntention(_ id: UUID, _ change: (inout PrayerIntention) -> Void) {
        guard let index = intentions.firstIndex(where: { $0.id == id }) else { return }
        var intention = intentions[index]
        change(&intention)
        intention.modified = .now
        intentions[index] = intention
    }

    /// Prayers already offered for the intention stay in the history with its words
    func removeIntention(_ id: UUID) {
        intentions.removeAll { $0.id == id }
        IntentionChoice.forgetEverywhere(id)
        remember(id, in: SyncKeys.removedIntentions)
    }

    /// How many prayers were offered for an intention
    func prayerCount(for intentionId: UUID) -> Int {
        log.reduce(0) { $0 + ($1.intentionId == intentionId ? 1 : 0) }
    }

    /// The counter and achievements of each rose, cached like the other statistics
    private(set) var roseSummaries: [String: RoseSummary] = [:]

    func rose(_ id: String) -> RoseMembership? { roses.first { $0.id == id } }

    func roseSummary(_ id: String) -> RoseSummary { roseSummaries[id] ?? RoseSummary() }

    private func refreshRoseSummaries() {
        roseSummaries = Dictionary(uniqueKeysWithValues: roses.map { ($0.id, RoseStats.summary(log, roseId: $0.id)) })
    }

    /// Changes one rose in place
    func updateRose(_ id: String, _ change: (inout RoseMembership) -> Void) {
        guard let index = roses.firstIndex(where: { $0.id == id }) else { return }
        var rose = roses[index]
        change(&rose)
        roses[index] = rose
    }

    func addRose(_ rose: RoseMembership) { roses.append(rose) }

    /// Leaving a rose keeps its decades in the history
    func removeRose(_ id: String) {
        roses.removeAll { $0.id == id }
        SessionProgress.clear("rose.\(id)")
    }

    /// State of all achievements (computed from the log)
    /// Computed once whenever the log changes – screens read it on every redraw,
    /// and evaluating a long log each time would make them stutter
    private(set) var achievements: [String: AchievementStatus] = [:]
    /// Days on which at least one prayer was started and finished on the same day (cached like achievements)
    private(set) var prayerDaySet: Set<Date> = []
    private(set) var latestRun: PrayerRun?
    /// The cards of the collection gathered so far and when (computed from the log, like the achievements)
    private(set) var cardUnlocks: [String: Date] = [:]
    /// Cards that were just collected – shown one after another
    private(set) var newCards: [String] = []

    private let defaults = AppDefaults.store

    init() {
        completedRosaries = defaults.integer(forKey: "completedRosaries")
        completedChaplets = defaults.integer(forKey: "completedChaplets")

        if let data = defaults.data(forKey: "pompeian"),
           let saved = try? JSONDecoder().decode(PompeianProgress.self, from: data) {
            pompeian = saved
        } else {
            pompeian = PompeianProgress()
        }

        if let data = defaults.data(forKey: "prayerLog"),
           let saved = try? JSONDecoder().decode([PrayerLogEntry].self, from: data) {
            log = saved
        } else {
            log = []
        }
        roses = RoseMembership.loadAll(from: defaults)
        intentions = PrayerIntention.loadAll(from: defaults)
        migrateSingleRose()
        // Property observers do not run in init
        refreshLogStatistics()
    }

    /// Before several roses were possible, the single rose was saved on its own and its decades
    /// were logged as "rose". They now belong to that rose, which becomes the first in the list.
    private func migrateSingleRose() {
        guard defaults.data(forKey: RoseMembership.legacyKey) != nil, let first = roses.first else { return }
        let migrated = log.map { entry in
            guard entry.sessionId == "rose" else { return entry }
            return PrayerLogEntry(id: entry.id, date: entry.date, sessionId: first.sessionId, startedAt: entry.startedAt,
                                  outsideApp: entry.outsideApp, timeUnknown: entry.timeUnknown,
                                  roseMystery: entry.roseMystery)
        }
        if migrated != log { log = migrated }
        saveLog()
        if SessionProgress.index("rose") > 0 {
            SessionProgress.save(first.sessionId, SessionProgress.index("rose"))
        }
        SessionProgress.clear("rose")
        RoseMembership.saveAll(roses, to: defaults)
    }

    private func refreshLogStatistics() {
        achievements = Achievements.evaluate(log)
        prayerDaySet = PrayerLog.prayerDays(log)
        latestRun = PrayerLog.latestRun(prayerDaySet, grace: true)
        cardUnlocks = CardCollection.unlocks(log: log, achievements: achievements)
        // For the notification about the saint of the day
        defaults.set((CardCollection.byCategory[.saints] ?? []).map(\.id).filter { cardUnlocks[$0] != nil },
                     forKey: ReminderKeys.collectedSaints)
        refreshRoseSummaries()
    }

    // MARK: Finishing prayers

    // `outsideApp`: the prayer was prayed elsewhere and only marked in the app

    func finishRosary(_ set: MysterySet, outsideApp: Bool = false) {
        completedRosaries += 1
        defaults.set(completedRosaries, forKey: "completedRosaries")
        record("rosary.\(set.rawValue)", outsideApp: outsideApp)
        completion = PrayerCompletion(kind: .rosary(set), date: .now)
    }

    /// The rosary with additions – counted as a rosary too
    func finishRosaryWithAdditions(_ set: MysterySet, outsideApp: Bool = false) {
        completedRosaries += 1
        defaults.set(completedRosaries, forKey: "completedRosaries")
        record("\(RosaryAdditions.idPrefix)\(set.rawValue)", outsideApp: outsideApp)
        completion = PrayerCompletion(kind: .additions(set), date: .now)
    }

    /// A prayer prayed on the Apple Watch – counted and logged like one prayed in the app,
    /// without the summary sheet (the user is on the watch). Each one is logged once.
    func finishFromWatch(_ sessionId: String, startedAt: Date?, finishedAt: Date) {
        guard !log.contains(where: { $0.sessionId == sessionId && abs($0.date.timeIntervalSince(finishedAt)) < 1 }) else { return }
        if SessionInfo.isRosary(sessionId) {
            completedRosaries += 1
            defaults.set(completedRosaries, forKey: "completedRosaries")
        } else if sessionId == "chaplet" {
            completedChaplets += 1
            defaults.set(completedChaplets, forKey: "completedChaplets")
        }
        // A part of the Pompeian novena moves the novena on, as on the phone
        if sessionId.hasPrefix("pompeian."), let set = MysterySet(rawValue: String(sessionId.dropFirst("pompeian.".count))) {
            record(sessionId, at: finishedAt, startedAt: startedAt)
            let wasFinished = pompeian.isFinished
            _ = pompeian.complete(set)
            if !wasFinished { savePompeian() }
            return
        }
        // A decade of the Living Rosary keeps the mystery of that day
        let rose = SessionInfo.roseId(for: sessionId).flatMap { rose($0) }
        record(sessionId, at: finishedAt, roseMystery: rose?.mystery(at: finishedAt).id, startedAt: startedAt)
    }

    /// The Angelus or the Regina Caeli
    func finishAngelus(_ sessionId: String, outsideApp: Bool = false) {
        record(sessionId, outsideApp: outsideApp)
        // The same summary with sharing as after the other prayers
        completion = PrayerCompletion(kind: .prayer(sessionId), date: .now)
    }

    /// A prayer with a summary of its own kind: a litany ("litany.loreto"), the Way of the Cross
    func finishPrayer(_ sessionId: String, outsideApp: Bool = false) {
        record(sessionId, outsideApp: outsideApp)
        completion = PrayerCompletion(kind: .prayer(sessionId), date: .now)
    }

    func finishChaplet(outsideApp: Bool = false) {
        completedChaplets += 1
        defaults.set(completedChaplets, forKey: "completedChaplets")
        record("chaplet", outsideApp: outsideApp)
        completion = PrayerCompletion(kind: .chaplet, date: .now)
    }

    func finishPompeianPart(_ set: MysterySet, outsideApp: Bool = false) {
        record("pompeian.\(set.rawValue)", outsideApp: outsideApp)
        let wasFinished = pompeian.isFinished
        let kind = pompeian.complete(set)
        if !wasFinished { savePompeian() }
        completion = PrayerCompletion(kind: kind, date: .now)
    }

    func finishRose(_ id: String, outsideApp: Bool = false) {
        guard let rose = rose(id) else { return }
        let mystery = rose.mystery()
        record(rose.sessionId, outsideApp: outsideApp, roseMystery: mystery.id)
        completion = PrayerCompletion(kind: .rose(mystery, roseId: id), date: .now)
    }

    func isPompeianPartDone(_ set: MysterySet) -> Bool {
        pompeian.done.contains(set.rawValue)
    }

    func resetPompeian() {
        pompeian = PompeianProgress()
        for part in MysterySet.pompeianParts {
            SessionProgress.clear("pompeian.\(part.rawValue)")
        }
        savePompeian()
    }

    // MARK: Log

    func entries(on day: Date) -> [PrayerLogEntry] { PrayerLog.entries(log, on: day) }

    /// Prayer day counter
    var prayerDays: Int { prayerDaySet.count }

    /// Whether today already counts as a prayer day
    var isTodayPrayerDay: Bool { prayerDaySet.contains(Calendar.current.startOfDay(for: .now)) }

    /// Number of consecutive prayer days (up to today or yesterday)
    var streak: Int { PrayerLog.streak(latestRun) }
    /// Yesterday was missed but is protected (StreakGrace), so a prayer today continues the streak
    var isStreakProtected: Bool {
        guard let graceDay = latestRun?.graceDay else { return false }
        return Calendar.current.isDateInYesterday(graceDay)
    }

    // MARK: Prayers added afterwards

    /// Prayers that can be added to a past day. The Pompeian novena is left out:
    /// its progress is a day count of its own, which an entry added later would not match.
    static let addableSessionIds = MysterySet.allCases.map { "rosary.\($0.rawValue)" }
        + MysterySet.allCases.map { "\(RosaryAdditions.idPrefix)\($0.rawValue)" }
        + ["chaplet"]

    /// Prayers can be added to today and to past days, never to the future
    func canAddPrayer(on day: Date) -> Bool { Self.canAddPrayer(on: day) }

    nonisolated static func canAddPrayer(on day: Date, now: Date = .now, calendar: Calendar = .current) -> Bool {
        calendar.startOfDay(for: day) <= calendar.startOfDay(for: now)
    }

    /// Records a prayer prayed outside the app on an earlier day (or today).
    /// Prayer days, the streak and the achievements are computed from the log, so they update by themselves.
    func addPrayerAfterwards(_ sessionId: String, on day: Date) {
        let roseOfEntry = SessionInfo.roseId(for: sessionId).flatMap { rose($0) }
        let isRose = roseOfEntry != nil
        guard Self.addableSessionIds.contains(sessionId) || isRose, canAddPrayer(on: day) else { return }
        let calendar = Calendar.current
        // Today: the current time; an earlier day: midday (the real time is not known)
        let date = calendar.isDateInToday(day)
            ? Date.now
            : calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
        adjustCounter(for: sessionId, by: 1)
        // The decade of the rose keeps the mystery that was prayed on that day
        record(sessionId, outsideApp: true, at: date, timeUnknown: !calendar.isDateInToday(day),
               roseMystery: roseOfEntry?.mystery(at: date).id)
    }

    /// Only entries marked outside the app can be removed – prayers finished in the app stay
    func canRemove(_ entry: PrayerLogEntry) -> Bool { Self.canRemove(entry) }

    static func canRemove(_ entry: PrayerLogEntry) -> Bool {
        entry.outsideApp == true && (addableSessionIds.contains(entry.sessionId) || SessionInfo.isRose(entry.sessionId))
    }

    func remove(_ entry: PrayerLogEntry) {
        guard canRemove(entry), let index = log.firstIndex(where: { $0.id == entry.id }) else { return }
        log.remove(at: index)
        adjustCounter(for: entry.sessionId, by: -1)
        saveLog()
        // So that iCloud does not bring it back from another device
        remember(entry.id, in: SyncKeys.removedLog)
    }

    private func adjustCounter(for sessionId: String, by delta: Int) {
        if sessionId == "chaplet" {
            completedChaplets = max(completedChaplets + delta, 0)
            defaults.set(completedChaplets, forKey: "completedChaplets")
        } else if SessionInfo.isRosary(sessionId) {
            completedRosaries = max(completedRosaries + delta, 0)
            defaults.set(completedRosaries, forKey: "completedRosaries")
        }
    }

    func dismissFirstUnlocked() {
        if !newlyUnlocked.isEmpty { newlyUnlocked.removeFirst() }
    }

    func dismissFirstCard() {
        if !newCards.isEmpty { newCards.removeFirst() }
    }

    private func record(_ sessionId: String, outsideApp: Bool = false, at date: Date = .now,
                        timeUnknown: Bool = false, roseMystery: String? = nil, startedAt knownStart: Date? = nil) {
        let before = unlockedIds
        let cardsBefore = Set(cardUnlocks.keys)
        // A prayer marked as prayed elsewhere was prayed at that time, whenever it was opened in the app;
        // one prayed on the watch brings its own start
        let startedAt = knownStart ?? (outsideApp ? date : SessionProgress.startDate(sessionId))
        // The intention chosen while praying (if it still exists) goes with the prayer into the history
        let intention = IntentionChoice.chosen(for: sessionId).flatMap { id in intentions.first { $0.id == id } }
        IntentionChoice.clear(sessionId)
        log.append(PrayerLogEntry(date: date, sessionId: sessionId, startedAt: startedAt,
                                  outsideApp: outsideApp ? true : nil, timeUnknown: timeUnknown ? true : nil,
                                  roseMystery: roseMystery, intentionId: intention?.id, intention: intention?.text))
        // Appending recomputes the cached achievements
        let after = unlockedIds
        newlyUnlocked += Achievements.all.map(\.id).filter { after.contains($0) && !before.contains($0) }
        // A day with achievements can bring several cards – a handful of messages is enough
        newCards = Array((newCards + CardCollection.all.map(\.id).filter { cardUnlocks[$0] != nil && !cardsBefore.contains($0) }).prefix(5))
        if !outsideApp, ReviewPrompt.shouldAsk(prayerDays: prayerDays, streak: streak) { wantsReview = true }
        saveLog()
    }

    private var unlockedIds: Set<String> {
        Set(achievements.values.filter(\.isUnlocked).map(\.achievement.id))
    }

    private func saveLog() {
        if let data = try? JSONEncoder().encode(log) {
            defaults.set(data, forKey: "prayerLog")
        }
    }

    private func savePompeian() {
        if let data = try? JSONEncoder().encode(pompeian) {
            defaults.set(data, forKey: "pompeian")
        }
        if !isMerging { defaults.set(Date.now, forKey: SyncKeys.pompeianUpdated) }
    }

    // MARK: iCloud

    /// While data from another device is being merged – those changes keep their own dates
    private var isMerging = false

    private func remember(_ id: UUID, in key: String) {
        var ids = Set(defaults.stringArray(forKey: key) ?? [])
        ids.insert(id.uuidString)
        defaults.set(Array(ids), forKey: key)
    }

    private func removedIds(_ key: String) -> Set<UUID> {
        Set((defaults.stringArray(forKey: key) ?? []).compactMap(UUID.init(uuidString:)))
    }

    /// Everything that is synced between devices
    var syncPayload: SyncPayload {
        SyncPayload(
            log: log, removedLog: removedIds(SyncKeys.removedLog),
            intentions: intentions, removedIntentions: removedIds(SyncKeys.removedIntentions),
            pompeian: pompeian, pompeianUpdated: defaults.object(forKey: SyncKeys.pompeianUpdated) as? Date,
            roses: roses, rosesUpdated: defaults.object(forKey: SyncKeys.rosesUpdated) as? Date,
            completedRosaries: completedRosaries, completedChaplets: completedChaplets)
    }

    /// Takes in the data of another device: prayers from both, deletions from both, and for the
    /// novena and the roses the more recent change. Nothing is shown as newly unlocked.
    func merge(_ remote: SyncPayload) {
        isMerging = true
        defer { isMerging = false }
        let merged = SyncPayload.merge(local: syncPayload, remote: remote)

        defaults.set(merged.removedLog.map(\.uuidString), forKey: SyncKeys.removedLog)
        defaults.set(merged.removedIntentions.map(\.uuidString), forKey: SyncKeys.removedIntentions)
        if merged.log != log {
            log = merged.log
            saveLog()
        }
        if merged.intentions != intentions { intentions = merged.intentions }
        if merged.pompeian != pompeian {
            pompeian = merged.pompeian
            savePompeian()
        }
        if let date = merged.pompeianUpdated { defaults.set(date, forKey: SyncKeys.pompeianUpdated) }
        if merged.roses != roses { roses = merged.roses }
        if let date = merged.rosesUpdated { defaults.set(date, forKey: SyncKeys.rosesUpdated) }
        if merged.completedRosaries != completedRosaries {
            completedRosaries = merged.completedRosaries
            defaults.set(completedRosaries, forKey: "completedRosaries")
        }
        if merged.completedChaplets != completedChaplets {
            completedChaplets = merged.completedChaplets
            defaults.set(completedChaplets, forKey: "completedChaplets")
        }
    }
}

// MARK: - Remembered step within a prayer

enum SessionProgress {
    static func index(_ id: String) -> Int {
        AppDefaults.store.integer(forKey: "progress.\(id)")
    }

    /// When the user last moved within this prayer
    static func lastActivity(_ id: String) -> Date? {
        AppDefaults.store.object(forKey: "progressDate.\(id)") as? Date
    }

    /// When the current run of this prayer was started
    static func startDate(_ id: String) -> Date? {
        AppDefaults.store.object(forKey: "progressStart.\(id)") as? Date
    }

    /// Records the start of a prayer. If nothing has been prayed yet (step 0), the start is set to now,
    /// so a prayer opened long ago and left untouched does not break the day counter.
    static func markStarted(_ id: String, at index: Int) {
        if index == 0 || startDate(id) == nil {
            AppDefaults.store.set(Date.now, forKey: "progressStart.\(id)")
        }
    }

    static func save(_ id: String, _ index: Int) {
        AppDefaults.store.set(index, forKey: "progress.\(id)")
        AppDefaults.store.set(Date.now, forKey: "progressDate.\(id)")
    }

    /// Writes in the background, in order – used while moving between cards, so saving never
    /// takes time from the card that is sliding in
    private static let writer = DispatchQueue(label: "pray.progress", qos: .utility)

    static func saveInBackground(_ id: String, _ index: Int) {
        let now = Date.now
        writer.async {
            AppDefaults.store.set(index, forKey: "progress.\(id)")
            AppDefaults.store.set(now, forKey: "progressDate.\(id)")
        }
    }

    static func clear(_ id: String) {
        AppDefaults.store.removeObject(forKey: "progress.\(id)")
        AppDefaults.store.removeObject(forKey: "progressDate.\(id)")
        AppDefaults.store.removeObject(forKey: "progressStart.\(id)")
    }
}
