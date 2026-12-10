import Foundation
import Testing
@testable import pray

/// One missed day a month is protected – only from StreakGrace.since on
struct StreakGraceTests {
    private func day(_ day: Int, month: Int, year: Int = 2027) -> Date {
        testCalendar.startOfDay(for: date(day: day, month: month, year: year))
    }

    private func days(_ list: [(Int, Int)], year: Int = 2027) -> Set<Date> {
        Set(list.map { day($0.0, month: $0.1, year: year) })
    }

    @Test func oneMissedDayIsBridgedAndCounted() throws {
        // 1–3 March, 5–6 March: 4 March missed
        let run = try #require(PrayerLog.latestRun(days([(1, 3), (2, 3), (3, 3), (5, 3), (6, 3)]), grace: true, calendar: testCalendar))
        #expect(run.length == 6)
        // Without protection only the last two days count
        #expect(PrayerLog.latestRun(days([(1, 3), (2, 3), (3, 3), (5, 3), (6, 3)]), calendar: testCalendar)?.length == 2)
    }

    @Test func onlyOneMissedDayPerMonth() throws {
        let set = days([(1, 3), (3, 3), (5, 3), (6, 3)])
        let run = try #require(PrayerLog.latestRun(set, grace: true, calendar: testCalendar))
        // 4 March is protected, 2 March is not any more
        #expect(run.length == 4)
        // In the next month there is a new protected day
        let across = days([(28, 2), (2, 3), (3, 3)])
        #expect(PrayerLog.latestRun(across, grace: true, calendar: testCalendar)?.length == 4)
    }

    @Test func twoMissedDaysBreakTheStreak() {
        let set = days([(1, 3), (2, 3), (5, 3)])
        #expect(PrayerLog.latestRun(set, grace: true, calendar: testCalendar)?.length == 1)
    }

    @Test func notBeforeTheStart() {
        // December 2026 lies before StreakGrace.since
        let set = days([(1, 12), (2, 12), (4, 12)], year: 2026)
        #expect(PrayerLog.latestRun(set, grace: true, calendar: testCalendar)?.length == 1)
    }

    @Test func missedYesterdayKeepsTheStreakAlive() throws {
        let set = days([(1, 3), (2, 3), (3, 3)])
        let run = try #require(PrayerLog.latestRun(set, grace: true, calendar: testCalendar))
        #expect(run.graceDay == day(4, month: 3))
        // Yesterday (4 March) missed – still 3 on 5 March, gone on 6 March
        #expect(PrayerLog.streak(run, now: date(day: 5, 9, month: 3, year: 2027), calendar: testCalendar) == 3)
        #expect(PrayerLog.streak(run, now: date(day: 6, 9, month: 3, year: 2027), calendar: testCalendar) == 0)
        // With the month's protection used, there is none left for the day after
        let used = try #require(PrayerLog.latestRun(days([(1, 3), (3, 3)]), grace: true, calendar: testCalendar))
        #expect(used.graceDay == nil)
    }

    @Test func streakAchievementsFollowTheSameRule() {
        // 2–8 March with 5 March missed: a streak of 7 with the protected day
        let log = [2, 3, 4, 6, 7, 8].map { entry("chaplet", date(day: $0, month: 3, year: 2027)) }
        let result = Achievements.evaluate(log, calendar: testCalendar)
        #expect(result["streak_7"]?.isUnlocked == true)
        // Before the start the old rule stays – the achievements already earned do not change
        let old = [2, 3, 4, 6, 7, 8].map { entry("chaplet", date(day: $0, month: 3, year: 2026)) }
        #expect(Achievements.evaluate(old, calendar: testCalendar)["streak_7"]?.isUnlocked == false)
    }

    @Test func protectedTextExistsInEveryLanguage() {
        for language in AppLanguage.allCases {
            #expect(Extras.has("ui_streak_protected", code: language.code), "\(language.code)")
        }
    }
}
