import Foundation
import Testing
@testable import pray

struct ChallengesTests {
    private func day(_ d: Int, _ m: Int, _ y: Int = 2026) -> Date { testCalendar.startOfDay(for: date(day: d, month: m, year: y)) }

    @Test func seasons() {
        // Advent 2026: from Sunday 29 November to 24 December
        let advent = Challenges.challenge(.advent, year: 2026, calendar: testCalendar)
        #expect(advent.start == day(29, 11) && advent.end == day(24, 12) && advent.target == 26)
        // Lent 2026: Ash Wednesday 18 February to Holy Saturday 4 April, forty days of prayer
        let lent = Challenges.challenge(.lent, year: 2026, calendar: testCalendar)
        #expect(lent.start == day(18, 2) && lent.end == day(4, 4) && lent.target == 40)
        #expect(Challenges.current(on: date(day: 8, month: 12), calendar: testCalendar)?.kind == .advent)
        #expect(Challenges.current(on: date(day: 15, month: 5), calendar: testCalendar)?.kind == .may)
        #expect(Challenges.current(on: date(day: 15, month: 7), calendar: testCalendar) == nil)
    }

    @Test func onlyThePrayersOfTheChallengeCount() {
        let may = Challenges.challenge(.may, year: 2026, calendar: testCalendar)
        let log = [entry("rosary.joyfull", date(day: 2, month: 5)), entry("litany.loreto", date(day: 3, month: 5)),
                   entry("chaplet", date(day: 4, month: 5)), entry("rosary.joyfull", date(day: 2, month: 6))]
        #expect(Challenges.days(may, log: log, calendar: testCalendar).count == 2)
    }

    @Test func completingUnlocksTheAchievement() {
        let october = (1...31).map { entry("rosary.glorious", date(day: $0, 20, month: 10)) }
        let result = Achievements.evaluate(october, calendar: testCalendar)
        #expect(result["challenge_october"]?.unlockedAt == date(day: 31, 20, month: 10))
        let missingOne = Achievements.evaluate(Array(october.dropFirst()), calendar: testCalendar)
        #expect(missingOne["challenge_october"]?.isUnlocked == false)
    }

    @Test func textsExistInEveryLanguage() {
        let keys = Challenge.Kind.allCases.flatMap { [$0.titleKey, $0.descKey] } + ["ach_challenge_desc"]
        for key in keys {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }
}
