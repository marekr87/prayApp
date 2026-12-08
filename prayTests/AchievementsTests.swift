import Foundation
import Testing
@testable import pray

struct AchievementsTests {

    private func evaluate(_ log: [PrayerLogEntry]) -> [String: AchievementStatus] {
        Achievements.evaluate(log, calendar: testCalendar)
    }

    /// One prayer a day for `count` consecutive days starting on March 1
    private func daily(_ count: Int, _ sessionId: String = "rosary.glorious", hour: Int = 12) -> [PrayerLogEntry] {
        (0..<count).map { entry(sessionId, date(day: 1, hour).addingTimeInterval(Double($0) * 86_400)) }
    }

    // MARK: List

    @Test func idsAreUnique() {
        let ids = Achievements.all.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func everyTierHasAnAchievement() {
        let ids = Set(Achievements.all.map(\.id))
        for t in Achievements.streakTargets { #expect(ids.contains("streak_\(t)")) }
        for t in Achievements.prayerDayTargets { #expect(ids.contains("days_\(t)")) }
        for t in Achievements.rosaryTargets { #expect(ids.contains("rosary_\(t)")) }
        for t in Achievements.chapletTargets { #expect(ids.contains("chaplet_\(t)")) }
    }

    /// Previously unlocked achievements must keep their identifiers
    @Test func previouslyExistingIdsAreKept() {
        let ids = Set(Achievements.all.map(\.id))
        let old = ["first", "rosary_10", "rosary_50", "rosary_100", "all_mysteries", "full_day", "october",
                   "chaplet_first", "chaplet_hour", "chaplet_novena", "streak_7", "streak_30", "streak_100",
                   "pompeian_27", "pompeian_54", "morning"]
        #expect(Set(old).isSubset(of: ids))
    }

    @Test func emptyLogUnlocksNothing() {
        let result = evaluate([])
        #expect(result.count == Achievements.all.count)
        #expect(result.values.allSatisfy { !$0.isUnlocked && $0.value == 0 })
    }

    // MARK: Basics

    @Test func firstPrayerUnlocksFirstWithItsDate() throws {
        let finished = date(day: 4, 18)
        let status = try #require(evaluate([entry("chaplet", finished)])["first"])
        #expect(status.isUnlocked)
        #expect(status.unlockedAt == finished)
    }

    @Test func unsortedLogGivesSameResultAsSorted() {
        let log = daily(10)
        let a = evaluate(log)
        let b = evaluate(log.reversed())
        for id in Achievements.all.map(\.id) {
            #expect(a[id]?.unlockedAt == b[id]?.unlockedAt, "\(id)")
            #expect(a[id]?.value == b[id]?.value, "\(id)")
        }
    }

    @Test func progressValueIsCappedAtTarget() throws {
        let status = try #require(evaluate(daily(15))["rosary_10"])
        #expect(status.value == 10)
        #expect(status.fraction == 1)
    }

    // MARK: Prayer day streaks

    @Test("Seria odblokowuje dokładnie progi do swojej długości", arguments: [2, 3, 7, 13, 14, 30])
    func streakUnlocksTiersUpToLength(days: Int) {
        let result = evaluate(daily(days))
        for target in Achievements.streakTargets {
            #expect(result["streak_\(target)"]?.isUnlocked == (days >= target), "seria \(days), próg \(target)")
        }
    }

    @Test func streakUnlockDateIsDayTargetWasReached() throws {
        let log = daily(7)
        let status = try #require(evaluate(log)["streak_7"])
        #expect(status.unlockedAt == log[6].date)
    }

    @Test func gapResetsStreakButKeepsBestValue() throws {
        // 5 days, a one-day gap, then 3 days
        let first = daily(5)
        let second = (0..<3).map { entry("chaplet", date(day: 7).addingTimeInterval(Double($0) * 86_400)) }
        let status = try #require(evaluate(first + second)["streak_7"])
        #expect(!status.isUnlocked)
        #expect(status.value == 5)
    }

    @Test func severalPrayersOnOneDayCountAsOneDay() throws {
        let log = (1...5).map { entry("rosary.glorious", date(day: 1, 8 + $0)) }
        let result = evaluate(log)
        #expect(result["streak_3"]?.value == 1)
        #expect(result["days_10"]?.value == 1)
    }

    @Test func prayerStartedPreviousDayDoesNotKeepStreak() throws {
        // March 1 and 2 as usual, on March 3 only a prayer started on March 2
        var log = daily(2)
        log.append(entry("chaplet", date(day: 3, 0, 30), startedAt: date(day: 2, 23, 30)))
        let result = evaluate(log)
        #expect(result["streak_3"]?.isUnlocked == false)
        #expect(result["streak_3"]?.value == 2)
        #expect(result["days_10"]?.value == 2)
        // The prayer itself still counts towards other achievements
        #expect(result["chaplet_first"]?.isUnlocked == true)
    }

    @Test func legacyEntriesWithoutStartCountTowardsStreak() {
        let log = (0..<3).map {
            PrayerLogEntry(date: date(day: 1).addingTimeInterval(Double($0) * 86_400), sessionId: "rosary.joyfull")
        }
        #expect(evaluate(log)["streak_3"]?.isUnlocked == true)
    }

    // MARK: Total prayer days

    @Test func prayerDaysCountNonConsecutiveDays() throws {
        // 10 days, every other day – no streak, but 10 prayer days
        let log = (0..<10).map { entry("chaplet", date(day: 1).addingTimeInterval(Double($0) * 2 * 86_400)) }
        let result = evaluate(log)
        #expect(result["days_10"]?.isUnlocked == true)
        #expect(result["days_50"]?.value == 10)
        #expect(result["streak_3"]?.value == 1)
    }

    // MARK: Rosary and chaplet

    @Test func rosaryTiers() {
        let result = evaluate(daily(25))
        #expect(result["rosary_10"]?.isUnlocked == true)
        #expect(result["rosary_25"]?.isUnlocked == true)
        #expect(result["rosary_50"]?.isUnlocked == false)
        #expect(result["rosary_50"]?.value == 25)
    }

    @Test func pompeianPartsAreNotCountedAsRosaries() {
        let result = evaluate(daily(10, "pompeian.joyfull"))
        #expect(result["rosary_10"]?.value == 0)
    }

    @Test func chapletTiersAndNovena() {
        let result = evaluate(daily(10, "chaplet"))
        #expect(result["chaplet_first"]?.isUnlocked == true)
        #expect(result["chaplet_novena"]?.isUnlocked == true)
        #expect(result["chaplet_10"]?.isUnlocked == true)
        #expect(result["chaplet_50"]?.isUnlocked == false)
    }

    @Test func chapletNovenaNeedsConsecutiveChaplets() {
        // Chaplet every other day, rosary on the days in between
        var log: [PrayerLogEntry] = []
        for i in 0..<18 {
            let day = date(day: 1).addingTimeInterval(Double(i) * 86_400)
            log.append(entry(i.isMultiple(of: 2) ? "chaplet" : "rosary.glorious", day))
        }
        let result = evaluate(log)
        #expect(result["chaplet_novena"]?.isUnlocked == false)
        #expect(result["streak_14"]?.isUnlocked == true)
    }

    @Test("Godzina Miłosierdzia tylko między 15:00 a 15:59", arguments: [(14, false), (15, true), (16, false)])
    func chapletHour(hour: Int, unlocked: Bool) {
        #expect(evaluate([entry("chaplet", date(day: 2, hour, 30))])["chaplet_hour"]?.isUnlocked == unlocked)
    }

    @Test func allMysteriesAndFullDay() {
        let sets = MysterySet.allCases.map(\.rawValue)
        // All four parts, but on different days
        let spread = sets.enumerated().map { entry("rosary.\($1)", date(day: 1 + $0)) }
        var result = evaluate(spread)
        #expect(result["all_mysteries"]?.isUnlocked == true)
        #expect(result["full_day"]?.isUnlocked == false)

        // All four on one day
        let oneDay = sets.enumerated().map { entry("rosary.\($1)", date(day: 10, 8 + $0 * 3)) }
        result = evaluate(oneDay)
        #expect(result["full_day"]?.isUnlocked == true)
    }

    @Test func octoberCountsRosariesWithinOneYear() {
        // 5 rosaries in October of two different years – not enough
        let twoYears = (1...5).flatMap { day in
            [2025, 2026].map { entry("rosary.joyfull", date(day: day, month: 10, year: $0)) }
        }
        #expect(evaluate(twoYears)["october"]?.isUnlocked == false)

        let oneYear = (1...10).map { entry("rosary.joyfull", date(day: $0, month: 10)) }
        #expect(evaluate(oneYear)["october"]?.isUnlocked == true)
    }

    // MARK: Pompeian novena

    @Test func pompeianDaysNeedThreeParts() {
        let parts = MysterySet.pompeianParts.map { "pompeian.\($0.rawValue)" }
        func log(days: Int) -> [PrayerLogEntry] {
            (0..<days).flatMap { d in
                parts.enumerated().map { entry($1, date(day: 1, 8 + $0 * 4).addingTimeInterval(Double(d) * 86_400)) }
            }
        }
        #expect(evaluate(log(days: 26))["pompeian_27"]?.isUnlocked == false)
        #expect(evaluate(log(days: 27))["pompeian_27"]?.isUnlocked == true)
        #expect(evaluate(log(days: 27))["pompeian_54"]?.value == 27)
    }

    // MARK: Time of day and fullness of prayer

    @Test("Poranna i wieczorna modlitwa", arguments: [
        (6, true, false), (7, false, false), (20, false, false), (21, false, true), (23, false, true),
    ])
    func timeOfDay(hour: Int, morning: Bool, evening: Bool) {
        let result = evaluate([entry("chaplet", date(day: 2, hour, 30))])
        #expect(result["morning"]?.isUnlocked == morning)
        #expect(result["evening"]?.isUnlocked == evening)
    }

    // MARK: Added in 1.5

    @Test func angelusFirstTiersAndNoon() {
        let morning = (0..<30).map { entry($0.isMultiple(of: 2) ? "angelus" : "regina", date(day: 1, 8).addingTimeInterval(Double($0) * 86_400)) }
        let result = evaluate(morning)
        #expect(result["angelus_first"]?.isUnlocked == true)
        #expect(result["angelus_30"]?.isUnlocked == true)
        #expect(result["angelus_100"]?.isUnlocked == false)
        #expect(result["angelus_noon"]?.isUnlocked == false)
        #expect(evaluate([entry("angelus", date(day: 2, 12, 15))])["angelus_noon"]?.isUnlocked == true)
        // A chaplet at noon is not the Angelus
        #expect(evaluate([entry("chaplet", date(day: 2, 12, 15))])["angelus_noon"]?.isUnlocked == false)
    }

    @Test func timeOfDayNeedsAKnownHour() {
        var added = entry("angelus", date(day: 2, 12))
        added.timeUnknown = true
        #expect(evaluate([added])["angelus_noon"]?.isUnlocked == false)
        #expect(evaluate([entry("chaplet", date(day: 2, 2, 30))])["night_watch"]?.isUnlocked == true)
        #expect(evaluate([entry("chaplet", date(day: 2, 4, 30))])["night_watch"]?.isUnlocked == false)
    }

    @Test func mayCountsRosariesWithinOneYear() {
        let spread = (1...5).flatMap { day in
            [2025, 2026].map { entry("rosary.joyfull", date(day: day, month: 5, year: $0)) }
        }
        #expect(evaluate(spread)["may"]?.isUnlocked == false)
        let oneYear = (1...10).map { entry("rosary.joyfull", date(day: $0, month: 5)) }
        #expect(evaluate(oneYear)["may"]?.isUnlocked == true)
        #expect(evaluate(oneYear)["october"]?.value == 0)
    }

    @Test func firstSaturdaysNeedFiveMonthsInARow() {
        // The first Saturdays of January to May 2026
        let saturdays = [(1, 3), (2, 7), (3, 7), (4, 4), (5, 2)]
        let log = saturdays.map { entry("rosary.joyfull", date(day: $0.1, month: $0.0)) }
        #expect(evaluate(log)["first_saturdays"]?.isUnlocked == true)
        // A missed month starts again
        #expect(evaluate(log.filter { !testCalendar.isDate($0.date, equalTo: date(day: 7, month: 3), toGranularity: .month) })["first_saturdays"]?.isUnlocked == false)
        // Only the rosary counts, and only on the first Saturday
        #expect(evaluate(saturdays.map { entry("chaplet", date(day: $0.1, month: $0.0)) })["first_saturdays"]?.value == 0)
        #expect(evaluate([entry("rosary.joyfull", date(day: 10, month: 1))])["first_saturdays"]?.value == 0)
    }

    @Test func firstFridaysNeedNineMonthsInARow() {
        // The first Fridays of January to September 2026, two prayers on one of them
        let fridays = [(1, 2), (2, 6), (3, 6), (4, 3), (5, 1), (6, 5), (7, 3), (8, 7), (9, 4)]
        var log = fridays.map { entry("chaplet", date(day: $0.1, month: $0.0)) }
        log.append(entry("angelus", date(day: 6, 18, month: 3)))
        let result = evaluate(log)
        #expect(result["first_fridays"]?.isUnlocked == true)
        #expect(evaluate(Array(log.prefix(8)))["first_fridays"]?.value == 8)
    }

    @Test func christmasAndEaster() {
        #expect(evaluate([entry("chaplet", date(day: 25, month: 12))])["christmas"]?.isUnlocked == true)
        #expect(evaluate([entry("chaplet", date(day: 24, month: 12))])["christmas"]?.isUnlocked == false)
        // Easter Sunday 2026 is 5 April
        #expect(evaluate([entry("chaplet", date(day: 5, 9, month: 4))])["easter"]?.isUnlocked == true)
        #expect(evaluate([entry("chaplet", date(day: 6, 9, month: 4))])["easter"]?.isUnlocked == false)
    }

    @Test func prayersForIntentions() {
        let plain = daily(12)
        #expect(evaluate(plain)["intention_first"]?.isUnlocked == false)
        let offered = plain.map { item -> PrayerLogEntry in
            var item = item
            item.intentionId = UUID()
            return item
        }
        let result = evaluate(offered)
        #expect(result["intention_first"]?.isUnlocked == true)
        #expect(result["intentions_10"]?.isUnlocked == true)
        #expect(result["intentions_50"]?.value == 12)
    }

    @Test func laterAchievementsBringCardsOnlyWhenEarnedAfterwards() throws {
        // An achievement from 1.5 earned in the past must not shuffle the cards already collected
        let before = try #require(evaluate([entry("chaplet", date(day: 25, month: 12, year: 2026))])["christmas"])
        #expect(before.isUnlocked && !Achievements.bringsCards(before))
        let after = try #require(evaluate([entry("chaplet", date(day: 25, month: 12, year: 2027))])["christmas"])
        #expect(Achievements.bringsCards(after))
        let original = try #require(evaluate([entry("chaplet", date(day: 2))])["first"])
        #expect(Achievements.bringsCards(original))
        // Every achievement of 1.4 still exists
        #expect(Achievements.originalIds.isSubset(of: Set(Achievements.all.map(\.id))))
    }

    @Test func newTextsExistInEveryLanguage() {
        let keys = Set(Achievements.all.flatMap { [$0.titleKey, $0.descKey] })
        for language in AppLanguage.allCases {
            for key in keys { #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]") }
        }
    }

    @Test func trioNeedsAllThreeKindsOnOneDay() {
        let sameDay = [
            entry("rosary.glorious", date(day: 2, 9)),
            entry("chaplet", date(day: 2, 15)),
            entry("pompeian.joyfull", date(day: 2, 20)),
        ]
        #expect(evaluate(sameDay)["trio"]?.isUnlocked == true)

        let twoRosaries = [
            entry("rosary.glorious", date(day: 2, 9)),
            entry("rosary.joyfull", date(day: 2, 12)),
            entry("chaplet", date(day: 2, 15)),
        ]
        #expect(evaluate(twoRosaries)["trio"]?.value == 2)

        let differentDays = [
            entry("rosary.glorious", date(day: 2)),
            entry("chaplet", date(day: 3)),
            entry("pompeian.joyfull", date(day: 4)),
        ]
        #expect(evaluate(differentDays)["trio"]?.isUnlocked == false)
    }
}

// MARK: - Prayers added afterwards

@MainActor
struct AddedAfterwardsTests {

    @Test func onlyRosaryAndChapletCanBeAdded() {
        #expect(AppState.addableSessionIds.contains("chaplet"))
        #expect(AppState.addableSessionIds.contains("rosary.glorious"))
        #expect(!AppState.addableSessionIds.contains { $0.hasPrefix("pompeian.") })
    }

    @Test func pastDaysAndTodayButNotTheFuture() {
        let now = date(day: 10, 18)
        #expect(AppState.canAddPrayer(on: date(day: 7), now: now, calendar: testCalendar))
        #expect(AppState.canAddPrayer(on: date(day: 10, 23), now: now, calendar: testCalendar))
        #expect(!AppState.canAddPrayer(on: date(day: 11, 1), now: now, calendar: testCalendar))
    }

    /// Forgot to mark the rosary prayed in church on March 3 – adding it later closes the gap
    @Test func addingAMissedDayRestoresTheStreak() {
        var log = [1, 2, 4, 5].map { entry("chaplet", date(day: $0, 20)) }
        let before = Achievements.evaluate(log, calendar: testCalendar)
        #expect(before["streak_3"]?.isUnlocked == false)

        // As stored by addPrayerAfterwards: midday, started at the same time
        log.append(PrayerLogEntry(date: date(day: 3, 12), sessionId: "rosary.joyfull",
                                  startedAt: date(day: 3, 12), outsideApp: true, timeUnknown: true))
        let after = Achievements.evaluate(log, calendar: testCalendar)
        #expect(after["streak_3"]?.isUnlocked == true)
        #expect(after["streak_3"]?.value == 3)
        #expect(after["days_10"]?.value == 5)
        // Unlocked on the day the run reached three days
        #expect(after["streak_3"]?.unlockedAt.map { testCalendar.isDate($0, inSameDayAs: date(day: 3)) } == true)
    }

    @Test func onlyEntriesMarkedOutsideTheAppCanBeRemoved() {
        let inApp = entry("rosary.joyfull", date(day: 3, 20))
        let outside = PrayerLogEntry(date: date(day: 3, 12), sessionId: "rosary.joyfull",
                                     startedAt: date(day: 3, 12), outsideApp: true)
        let novena = PrayerLogEntry(date: date(day: 3, 12), sessionId: "pompeian.joyfull",
                                    startedAt: date(day: 3, 12), outsideApp: true)
        #expect(!AppState.canRemove(inApp))
        #expect(AppState.canRemove(outside))
        // The novena keeps its own day count, so its entries stay
        #expect(!AppState.canRemove(novena))
    }
}
