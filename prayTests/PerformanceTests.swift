import Foundation
import Testing
@testable import pray

/// Time budgets for work the app does while drawing screens and moving through a prayer.
/// Every test runs the work several times and checks the median, so a single slow run
/// (e.g. the system doing something else) does not fail the test.
/// The data is deliberately much bigger than real use: five years of three prayers a day.
@MainActor
@Suite(.serialized)
struct PerformanceTests {

    // MARK: Helpers

    /// Median duration of several runs, after one warm-up run
    private func median(runs: Int = 7, _ work: () -> Void) -> Duration {
        let clock = ContinuousClock()
        work()
        let times = (0..<runs).map { _ in clock.measure(work) }.sorted()
        return times[runs / 2]
    }

    private func report(_ name: String, _ time: Duration, budget: Duration) {
        print("⏱ \(name): \(time.formatted(.units(allowed: [.milliseconds, .microseconds], width: .narrow))) (budget \(budget))")
        #expect(time < budget, "\(name) took \(time), budget \(budget)")
    }

    /// Five years of praying three times a day (about 5,500 entries)
    private static let bigLog: [PrayerLogEntry] = {
        let start = date(day: 1, 0, month: 1, year: 2021)
        let ids = ["rosary.joyfull", "chaplet", "pompeian.glorious"]
        return (0..<(5 * 365)).flatMap { day in
            ids.enumerated().map { index, id in
                let finished = start.addingTimeInterval(Double(day) * 86_400 + Double(8 + index * 5) * 3600)
                return PrayerLogEntry(date: finished, sessionId: id, startedAt: finished.addingTimeInterval(-1800))
            }
        }
    }()

    private static let lastDay = bigLog.map(\.date).max() ?? .now

    // MARK: Screens

    /// One frame at 60 Hz – work done on every redraw has to fit well within it
    private static let frame: Duration = .milliseconds(16)

    /// What the home screen computes on every redraw. Achievements, prayer days and the latest run
    /// are cached in the app state, so a redraw only reads them and looks up the last 7 days.
    @Test func homeScreenRedraw() {
        let log = Self.bigLog
        let days = PrayerLog.prayerDays(log, calendar: testCalendar)
        let run = PrayerLog.latestRun(days, calendar: testCalendar)
        let time = median {
            _ = PrayerLog.streak(run, now: Self.lastDay, calendar: testCalendar)
            _ = days.count
            for offset in 0..<7 {
                let day = Self.lastDay.addingTimeInterval(Double(-offset) * 86_400)
                _ = PrayerLog.entries(log, on: day, calendar: testCalendar)
            }
        }
        report("home screen redraw", time, budget: Self.frame)
    }

    /// What the history calendar computes for a month: entries grouped by day and the selected day
    @Test func historyMonthRedraw() {
        let log = Self.bigLog
        let month = Self.lastDay
        let time = median {
            let inMonth = log.filter { testCalendar.isDate($0.date, equalTo: month, toGranularity: .month) }
            _ = Dictionary(grouping: inMonth) { testCalendar.startOfDay(for: $0.date) }
            _ = PrayerLog.entries(log, on: month, calendar: testCalendar)
        }
        report("history month redraw", time, budget: Self.frame)
    }

    /// After finishing or adding a prayer the achievements and prayer days are computed once
    /// for the whole log – a short, one-time pause even for five years of entries
    @Test func recomputingAfterALogChange() {
        let log = Self.bigLog
        let time = median(runs: 5) {
            _ = Achievements.evaluate(log, calendar: testCalendar)
            _ = PrayerLog.latestRun(PrayerLog.prayerDays(log, calendar: testCalendar), calendar: testCalendar)
        }
        report("recomputing after a log change", time, budget: .milliseconds(150))
    }

    /// The cached run gives the right streak today, tomorrow and after a missed day
    @Test func cachedRunGivesTheStreak() {
        let run = PrayerLog.latestRun(PrayerLog.prayerDays(Self.bigLog, calendar: testCalendar), calendar: testCalendar)
        #expect(run?.length == 5 * 365)
        #expect(PrayerLog.streak(run, now: Self.lastDay, calendar: testCalendar) == 5 * 365)
        // The next day the streak still counts (not prayed yet today), the day after it is broken
        #expect(PrayerLog.streak(run, now: Self.lastDay.addingTimeInterval(86_400), calendar: testCalendar) == 5 * 365)
        #expect(PrayerLog.streak(run, now: Self.lastDay.addingTimeInterval(2 * 86_400), calendar: testCalendar) == 0)
    }

    // MARK: Start-up and prayers

    /// Loading all texts (the prayer file and the extra texts) when the app starts
    @Test func loadingTexts() {
        let time = median(runs: 5) { _ = Localizer() }
        report("loading texts", time, budget: .milliseconds(100))
    }

    /// Building every prayer with its steps and step list sections
    @Test func buildingPrayers() {
        let time = median {
            for set in MysterySet.allCases {
                _ = Sessions.rosary(set).sections
                _ = Sessions.pompeianPart(set).sections
            }
            for language in AppLanguage.allCases {
                _ = Sessions.chaplet(for: language).sections
            }
        }
        report("building prayers", time, budget: .milliseconds(50))
    }

    /// Work done on every step change: the Lock Screen content (with the text split into parts)
    @Test func lockScreenContentForEveryStep() {
        let loc = Localizer()
        let session = Sessions.rosary(.glorious)
        let time = median {
            for index in session.steps.indices {
                _ = loc.liveActivityState(for: session, index: index, showsText: true)
            }
        }
        // Half a millisecond per step at most
        report("lock screen, all \(session.steps.count) steps", time, budget: .milliseconds(40))
    }

    // MARK: Living Rosary

    /// Three roses, each with a decade every day for five years (about 5,500 more entries)
    private static let roseIds = ["A", "B", "C"]
    private static let roseLog: [PrayerLogEntry] = bigLog + roseIds.enumerated().flatMap { index, id in
        let start = date(day: 1, 0, month: 1, year: 2021)
        return (0..<(5 * 365)).map { day in
            let finished = start.addingTimeInterval(Double(day) * 86_400 + Double(19 + index) * 3600)
            return PrayerLogEntry(date: finished, sessionId: "rose.\(id)", startedAt: finished.addingTimeInterval(-600),
                                  roseMystery: RoseMystery.at(day / 30).id)
        }
    }
    private static let roses: [RoseMembership] = roseIds.enumerated().map { index, id in
        var rose = RoseMembership(mystery: RoseMystery.all[index * 5], name: "Róża \(index + 1)",
                                  now: date(day: 1, month: 1, year: 2021), calendar: testCalendar)
        rose.id = id
        rose.roster = (1...20).map { "Osoba \($0)" }
        return rose
    }

    /// What the screen of one rose computes when it is drawn. The counter and achievements are
    /// cached per rose in the app state, so a redraw reads the summary and works out the dates.
    @Test func roseScreenRedraw() {
        let rose = Self.roses[0]
        let summary = RoseStats.summary(Self.roseLog, roseId: rose.id, calendar: testCalendar)
        let now = Self.lastDay
        let time = median {
            let start = rose.periodStart(at: now, calendar: testCalendar)
            let next = rose.nextChange(after: now, calendar: testCalendar)
            _ = rose.mystery(at: now, calendar: testCalendar)
            _ = rose.mystery(at: next, calendar: testCalendar)
            _ = rose.monthInCycle(at: now, calendar: testCalendar)
            _ = summary.daysPrayed(from: start, to: next, calendar: testCalendar)
            _ = RoseStats.periodLength(from: start, to: next, calendar: testCalendar)
            _ = summary.streak(now: now, calendar: testCalendar)
            _ = summary.prayedToday(now: now, calendar: testCalendar)
            _ = summary.achievements.count
        }
        report("rose screen redraw", time, budget: Self.frame)
    }

    /// The list of roses and the home card: the mystery of each rose and whether it was prayed today
    @Test func roseListRedraw() {
        let summaries = Self.roses.map { RoseStats.summary(Self.roseLog, roseId: $0.id, calendar: testCalendar) }
        let now = Self.lastDay
        let time = median {
            for (rose, summary) in zip(Self.roses, summaries) {
                _ = rose.mystery(at: now, calendar: testCalendar)
                _ = summary.prayedToday(now: now, calendar: testCalendar)
            }
        }
        report("rose list redraw", time, budget: Self.frame)
    }

    /// After a finished decade the summaries of all three roses are computed once
    @Test func recomputingRoseSummaries() {
        let log = Self.roseLog
        let time = median(runs: 5) {
            for rose in Self.roses { _ = RoseStats.summary(log, roseId: rose.id, calendar: testCalendar) }
        }
        report("recomputing 3 rose summaries", time, budget: .milliseconds(150))
    }

    /// The cached summary gives the same numbers as counting from the log
    @Test func roseSummaryMatchesTheLog() {
        let rose = Self.roses[1]
        let summary = RoseStats.summary(Self.roseLog, roseId: rose.id, calendar: testCalendar)
        let now = Self.lastDay
        #expect(summary.total == RoseStats.total(Self.roseLog, roseId: rose.id))
        #expect(summary.total == 5 * 365)
        #expect(summary.streak(now: now, calendar: testCalendar)
                == RoseStats.streak(Self.roseLog, roseId: rose.id, now: now, calendar: testCalendar))
        #expect(summary.prayedToday(now: now, calendar: testCalendar))
        #expect(summary.achievements.map(\.achievement.id) == Achievements.roseIds)
    }

    /// The mystery of every day of a year (e.g. when decades are added afterwards or listed)
    @Test func roseMysteryForEveryDayOfAYear() {
        let rose = Self.roses[1]
        let start = date(day: 1, month: 1, year: 2026)
        let time = median {
            for day in 0..<365 {
                _ = rose.mystery(at: start.addingTimeInterval(Double(day) * 86_400), calendar: testCalendar)
            }
        }
        report("rose mystery for 365 days", time, budget: .milliseconds(50))
    }

    /// The zelator's list of 20 members with their mysteries, ready to send
    @Test func roseMemberList() {
        let loc = Localizer()
        let rose = Self.roses[2]
        let time = median { _ = loc.roseRosterText(rose, now: Self.lastDay) }
        report("rose member list", time, budget: .milliseconds(20))
    }

    @Test func buildingRoseDecades() {
        let time = median {
            for mystery in RoseMystery.all {
                _ = Sessions.rose(mystery: mystery, intention: "Za chorych", includesIntroduction: true).sections
            }
        }
        report("building 20 rose decades", time, budget: .milliseconds(20))
    }

    // MARK: Storage and sounds

    /// Reading the whole history when the app starts (about 11,000 entries)
    @Test func loadingTheHistory() throws {
        let data = try JSONEncoder().encode(Self.roseLog)
        let time = median(runs: 5) { _ = try? JSONDecoder().decode([PrayerLogEntry].self, from: data) }
        report("loading the history", time, budget: .milliseconds(250))
    }

    /// Saving the whole history after a finished prayer
    @Test func savingTheHistory() {
        let log = Self.roseLog
        let time = median(runs: 5) { _ = try? JSONEncoder().encode(log) }
        report("saving the history", time, budget: .milliseconds(250))
    }

    /// The sounds are built once, in the background
    @Test func buildingTheSounds() {
        let time = median(runs: 3) {
            for sound in [PrayerSound.click, .decadeStart, .decadeEnd, .finish] { _ = SoundSynth.samples(for: sound) }
        }
        report("building the sounds", time, budget: .seconds(1))
    }


    // MARK: Rosary with additions

    @Test func loadingAdditions() {
        // The first use loads 24 files with all sets in every language
        let time = median { _ = RosaryAdditions.variantCount("joyfull_1.1") }
        report("loading additions", time, budget: .milliseconds(100))
    }

    @Test func buildingRosariesWithAdditions() {
        let time = median {
            for set in MysterySet.allCases {
                for form in RosaryAdditions.Form.allCases {
                    _ = Sessions.rosaryWithAdditions(set, mode: .ready, form: form).sections
                }
            }
        }
        report("building 8 rosaries with additions", time, budget: .milliseconds(50))
    }

    @Test func textsOfEveryCardWithAdditions() {
        let loc = Localizer()
        let sessions = RosaryAdditions.Mode.allCases.map { Sessions.rosaryWithAdditions(.sorrowful, mode: $0, form: .short) }
        // Every card asks for its addition (with the drawn set) and the parts of the Hail Mary
        let time = median {
            for session in sessions {
                for step in session.steps {
                    _ = loc.stepBody(step, in: session)
                    _ = loc.hailMaryParts(for: step, in: session)
                    _ = loc.includesRest(step, in: session)
                }
            }
        }
        report("texts of 2 × \(sessions[0].steps.count) cards with additions", time, budget: .milliseconds(30))
    }

    @Test func lockScreenWithAdditions() {
        let loc = Localizer()
        let session = Sessions.rosaryWithAdditions(.glorious, mode: .ready)
        let time = median {
            for index in session.steps.indices {
                _ = loc.liveActivityState(for: session, index: index, showsText: true)
            }
        }
        report("lock screen with additions, all \(session.steps.count) steps", time, budget: .milliseconds(40))
    }

    @Test func drawingSetsForAYearOfRosaries() {
        let keys = MysterySet.allCases.flatMap { set in (1...5).map { RosaryAdditions.key(set, decade: $0, bead: 1) } }
        let time = median {
            for day in 0..<365 {
                for key in keys { _ = RosaryAdditions.variant(for: key, seed: UInt64(day) * 86_400_000) }
            }
        }
        report("drawing sets for 365 rosaries", time, budget: .milliseconds(20))
    }
}
