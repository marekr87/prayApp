import Foundation
import Testing
@testable import pray

// MARK: - Mysteries and change days

struct RoseMysteryTests {

    @Test func twentyMysteriesInTheUsualOrder() {
        #expect(RoseMystery.all.count == 20)
        #expect(RoseMystery.all.first == RoseMystery(set: .joyfull, number: 1))
        #expect(RoseMystery.all[5] == RoseMystery(set: .luminous, number: 1))
        #expect(RoseMystery.all[10] == RoseMystery(set: .sorrowful, number: 1))
        #expect(RoseMystery.all.last == RoseMystery(set: .glorious, number: 5))
        #expect(Set(RoseMystery.all).count == 20)
    }

    @Test func counterGoesAroundTheCircle() {
        #expect(RoseMystery.at(20) == RoseMystery.all[0])
        #expect(RoseMystery.at(23) == RoseMystery.all[3])
        #expect(RoseMystery.at(-1) == RoseMystery.all[19])
    }

    @Test func identifiersRoundTrip() {
        for mystery in RoseMystery.all {
            #expect(RoseMystery(id: mystery.id) == mystery)
            #expect(RoseMystery.all[mystery.index] == mystery)
        }
        #expect(RoseMystery(id: "sorrowful.6") == nil)
        #expect(RoseMystery(id: "nonsense") == nil)
    }

    @Test(arguments: [(2026, 10), (2026, 11), (2027, 2), (2028, 1)])
    func changeDaysFallInTheFirstWeek(year: Int, month: Int) {
        let someDay = date(day: 20, month: month, year: year)
        let sunday = RoseChangeDay.firstSunday.date(inMonthOf: someDay, calendar: testCalendar)
        let saturday = RoseChangeDay.firstSaturday.date(inMonthOf: someDay, calendar: testCalendar)
        let first = RoseChangeDay.firstDay.date(inMonthOf: someDay, calendar: testCalendar)
        #expect(testCalendar.component(.weekday, from: sunday) == 1)
        #expect(testCalendar.component(.weekday, from: saturday) == 7)
        #expect(testCalendar.component(.day, from: first) == 1)
        for change in [sunday, saturday] {
            #expect((1...7).contains(testCalendar.component(.day, from: change)))
            #expect(testCalendar.component(.month, from: change) == month)
        }
    }

    @Test func daysBeforeTheChangeBelongToThePreviousPeriod() {
        let changeDay = RoseChangeDay.firstSunday
        let november = changeDay.date(inMonthOf: date(day: 15, month: 11, year: 2026), calendar: testCalendar)
        let dayBefore = november.addingTimeInterval(-3600)
        let october = changeDay.date(inMonthOf: date(day: 15, month: 10, year: 2026), calendar: testCalendar)
        #expect(changeDay.periodStart(containing: dayBefore, calendar: testCalendar) == october)
        #expect(changeDay.periodStart(containing: november, calendar: testCalendar) == november)
        #expect(changeDay.nextChange(after: dayBefore, calendar: testCalendar) == november)
    }
}

// MARK: - Membership and rotation

struct RoseMembershipTests {

    private let joined = date(day: 15, month: 10, year: 2026)
    private let third = RoseMystery(set: .sorrowful, number: 3)

    private func member() -> RoseMembership {
        RoseMembership(mystery: third, changeDay: .firstSunday, now: joined, calendar: testCalendar)
    }

    @Test func theMysteryStaysUntilTheChangeDayAndThenMovesOn() {
        let rose = member()
        let change = rose.nextChange(after: joined, calendar: testCalendar)
        #expect(rose.mystery(at: joined, calendar: testCalendar) == third)
        #expect(rose.mystery(at: change.addingTimeInterval(-60), calendar: testCalendar) == third)
        #expect(rose.mystery(at: change, calendar: testCalendar) == RoseMystery(set: .sorrowful, number: 4))
    }

    @Test func afterTwentyChangesTheMysteryComesBack() {
        let rose = member()
        var day = joined
        var seen: [RoseMystery] = []
        for _ in 0..<20 {
            seen.append(rose.mystery(at: day, calendar: testCalendar))
            day = rose.nextChange(after: day, calendar: testCalendar)
        }
        // Twenty months – all twenty mysteries, each once, across the new year
        #expect(Set(seen).count == 20)
        #expect(rose.mystery(at: day, calendar: testCalendar) == third)
        #expect(rose.monthInCycle(at: day, calendar: testCalendar) == 1)
    }

    @Test func monthInCycleCountsFromJoining() {
        let rose = member()
        #expect(rose.monthInCycle(at: joined, calendar: testCalendar) == 1)
        let change = rose.nextChange(after: joined, calendar: testCalendar)
        #expect(rose.monthInCycle(at: change, calendar: testCalendar) == 2)
    }

    @Test func settingTheMysteryByHandContinuesFromIt() {
        var rose = member()
        let later = date(day: 20, month: 12, year: 2026)
        let fifthGlorious = RoseMystery(set: .glorious, number: 5)
        rose.setMystery(fifthGlorious, now: later, calendar: testCalendar)
        #expect(rose.mystery(at: later, calendar: testCalendar) == fifthGlorious)
        // After glorious 5 the circle starts again with joyful 1
        let change = rose.nextChange(after: later, calendar: testCalendar)
        #expect(rose.mystery(at: change, calendar: testCalendar) == RoseMystery.all[0])
    }

    @Test func changingTheChangeDayKeepsTheCurrentMystery() {
        var rose = member()
        rose.setChangeDay(.firstDay, now: joined, calendar: testCalendar)
        #expect(rose.mystery(at: joined, calendar: testCalendar) == third)
        #expect(rose.nextChange(after: joined, calendar: testCalendar) == date(day: 1, 0, month: 11, year: 2026))
    }

    @Test func membersOfTheListGetConsecutiveMysteries() {
        var rose = member()
        rose.roster = ["Anna", "Maria", "Józef"]
        rose.setRosterFirstMystery(RoseMystery(set: .joyfull, number: 5), now: joined, calendar: testCalendar)
        #expect(rose.rosterMystery(at: 0, on: joined, calendar: testCalendar) == RoseMystery(set: .joyfull, number: 5))
        #expect(rose.rosterMystery(at: 1, on: joined, calendar: testCalendar) == RoseMystery(set: .luminous, number: 1))
        #expect(rose.rosterMystery(at: 2, on: joined, calendar: testCalendar) == RoseMystery(set: .luminous, number: 2))
        // Next month everybody moves on by one
        let change = rose.nextChange(after: joined, calendar: testCalendar)
        #expect(rose.rosterMystery(at: 0, on: change, calendar: testCalendar) == RoseMystery(set: .luminous, number: 1))
    }

    @Test func severalRosesAreSavedAndLoaded() throws {
        let name = "test.rose.\(UUID().uuidString)"
        let store = try #require(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }
        var first = member()
        first.intention = "Za chorych"
        first.roster = ["Anna"]
        let second = RoseMembership(mystery: RoseMystery.all[7], name: "Róża św. Józefa", now: joined,
                                    calendar: testCalendar)
        #expect(first.id != second.id)
        RoseMembership.saveAll([first, second], to: store)
        #expect(RoseMembership.loadAll(from: store) == [first, second])
    }

    /// A single rose saved before several roses were possible (without an id) is still read
    @Test func singleRoseFromBeforeIsRead() throws {
        let name = "test.rose.\(UUID().uuidString)"
        let store = try #require(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }
        let old = #"{"name":"Stara róża","anchorMystery":12,"anchor":800000000,"changeDay":"firstSunday","intention":"Za rodziny","includesIntroduction":true,"joinedAt":800000000,"roster":[],"rosterFirstMystery":0}"#
        store.set(Data(old.utf8), forKey: RoseMembership.legacyKey)
        let roses = RoseMembership.loadAll(from: store)
        #expect(roses.count == 1)
        #expect(roses.first?.name == "Stara róża")
        #expect(roses.first?.anchorMystery == 12)
        #expect(roses.first?.includesIntroduction == true)
        #expect(roses.first?.id.isEmpty == false)
        // Saving the list replaces the old single entry
        RoseMembership.saveAll(roses, to: store)
        #expect(store.data(forKey: RoseMembership.legacyKey) == nil)
        #expect(RoseMembership.loadAll(from: store).map(\.id) == roses.map(\.id))
    }
}

// MARK: - The decade

struct RoseSessionTests {

    private let mystery = RoseMystery(set: .sorrowful, number: 3)

    @Test func decadeWithoutIntentionOrOpeningPrayers() {
        let session = Sessions.rose(mystery: mystery)
        let keys = session.steps.map(\.titleKey)
        // Sign of the cross, mystery, Our Father, 10 Hail Marys, Glory Be, O My Jesus, sign of the cross
        #expect(keys.count == 16)
        #expect(keys.first == "sign_of_the_cross")
        #expect(keys.last == "sign_of_the_cross")
        #expect(keys[1] == mystery.set.mysteryKey(3))
        #expect(keys.filter { $0 == "hail_mary" }.count == 10)
        #expect(keys.suffix(3).first == "o_my_jesus" || keys.dropLast().last == "o_my_jesus")
        #expect(session.steps.map(\.id) == Array(0..<16))
        #expect(session.id == "rose")
        #expect(session.mysterySet == .sorrowful)
    }

    @Test func intentionAndOpeningPrayers() {
        let session = Sessions.rose(mystery: mystery, intention: "  Za chorych  ", includesIntroduction: true)
        let steps = session.steps
        // The intention is the user's own text, right after the sign of the cross
        #expect(steps[1].titleKey == "ui_rose_intention")
        #expect(steps[1].literalBody == "Za chorych")
        #expect(steps[2].isAnnouncement)
        // Opening prayers: Our Father, three Hail Marys, Glory Be – then the decade
        #expect(steps.filter { $0.titleKey == "hail_mary" }.count == 13)
        #expect(steps.count == 16 + 1 + 5)
        // All prayers of the decade belong to the mystery's decade, so the step list shows one section
        #expect(session.sections.map(\.kind) == [.intro, .decade(3), .ending])
    }

    @Test func blankIntentionIsLeftOut() {
        #expect(Sessions.rose(mystery: mystery, intention: "   ").steps.count == 16)
    }

    @Test func soundsMarkTheStartAndEndOfTheDecade() {
        let session = Sessions.rose(mystery: mystery)
        let tones = (0..<(session.steps.count - 1)).map {
            PrayerSound.forTransition(from: session.steps[$0], to: session.steps[$0 + 1])
        }.filter { $0 != [.click] }
        #expect(tones == [[.decadeStart], [.decadeEnd]])
    }
}

// MARK: - Counter and achievements

struct RoseCounterTests {

    private func decade(_ day: Int, month: Int = 10, mystery: String = "sorrowful.3",
                        rose: String = "A") -> PrayerLogEntry {
        PrayerLogEntry(date: date(day: day, 19, month: month, year: 2026), sessionId: "rose.\(rose)",
                       startedAt: date(day: day, 18, month: month, year: 2026), roseMystery: mystery)
    }

    @Test func daysInThePeriodAndStreak() {
        let log = [decade(4), decade(5), decade(6), decade(8), decade(8),
                   entry("chaplet", date(day: 7, month: 10, year: 2026))]
        let start = date(day: 4, 0, month: 10, year: 2026)
        let end = date(day: 1, 0, month: 11, year: 2026)
        #expect(RoseStats.daysPrayed(log, from: start, to: end, calendar: testCalendar) == 4)
        #expect(RoseStats.periodLength(from: start, to: end, calendar: testCalendar) == 28)
        #expect(RoseStats.total(log) == 5)
        // The chaplet on the 7th does not count – the rose streak breaks there
        #expect(RoseStats.streak(log, now: date(day: 8, 22, month: 10, year: 2026), calendar: testCalendar) == 1)
        #expect(RoseStats.streak(log, now: date(day: 6, 22, month: 10, year: 2026), calendar: testCalendar) == 3)
        #expect(RoseStats.prayedToday(log, now: date(day: 8, 22, month: 10, year: 2026), calendar: testCalendar))
    }

    @Test func monthInTheRoseAchievement() {
        let log = (1...30).map { decade($0) }
        let result = Achievements.evaluate(log, calendar: testCalendar)
        #expect(result["rose_month"]?.isUnlocked == true)
        #expect(Achievements.evaluate(Array(log.prefix(29)), calendar: testCalendar)["rose_month"]?.isUnlocked == false)
    }

    @Test func wholeRosaryAchievementNeedsAllTwentyMysteries() {
        let log = RoseMystery.all.enumerated().map { decade($0.offset + 1, mystery: $0.element.id) }
        #expect(Achievements.evaluate(log, calendar: testCalendar)["rose_cycle"]?.isUnlocked == true)
        let nineteen = Array(log.dropLast())
        #expect(Achievements.evaluate(nineteen, calendar: testCalendar)["rose_cycle"]?.value == 19)
    }

    /// Two roses: every rose counts only its own decades; the general counters count both
    @Test func eachRoseCountsItsOwnDecades() {
        let log = [decade(4, rose: "A"), decade(5, rose: "A"), decade(5, rose: "B"), decade(6, rose: "B")]
        let start = date(day: 1, 0, month: 10, year: 2026)
        let end = date(day: 1, 0, month: 11, year: 2026)
        #expect(RoseStats.total(log, roseId: "A") == 2)
        #expect(RoseStats.total(log, roseId: "B") == 2)
        #expect(RoseStats.total(log) == 4)
        #expect(RoseStats.daysPrayed(log, roseId: "B", from: start, to: end, calendar: testCalendar) == 2)
        #expect(RoseStats.daysPrayed(log, from: start, to: end, calendar: testCalendar) == 3)
        let now = date(day: 6, 22, month: 10, year: 2026)
        #expect(RoseStats.prayedToday(log, roseId: "B", now: now, calendar: testCalendar))
        #expect(!RoseStats.prayedToday(log, roseId: "A", now: now, calendar: testCalendar))
        #expect(RoseStats.streak(log, roseId: "A", now: now, calendar: testCalendar) == 2)
        #expect(RoseStats.streak(log, now: now, calendar: testCalendar) == 3)
    }

    /// The achievements of a rose count only that rose; the general ones count every rose
    @Test func achievementsOfOneRose() {
        let a = (1...20).map { decade($0, rose: "A") }
        let b = (21...30).map { decade($0, rose: "B") }
        let log = a + b
        // Together 30 days in a row – the general achievement is unlocked …
        #expect(Achievements.evaluate(log, calendar: testCalendar)["rose_month"]?.isUnlocked == true)
        // … but neither rose alone has 30 days
        let ofA = RoseStats.achievements(log, roseId: "A", calendar: testCalendar)
        let ofB = RoseStats.achievements(log, roseId: "B", calendar: testCalendar)
        #expect(ofA.map(\.achievement.id) == Achievements.roseIds)
        #expect(ofA.first { $0.achievement.id == "rose_month" }?.value == 20)
        #expect(ofB.first { $0.achievement.id == "rose_month" }?.value == 10)
        #expect(ofA.allSatisfy { !$0.isUnlocked })
    }

    @Test func roseIdentifiersAreRecognized() {
        #expect(SessionInfo.isRose("rose.ABC"))
        #expect(SessionInfo.isRose("rose"))
        #expect(!SessionInfo.isRose("rosary.glorious"))
        #expect(SessionInfo.roseId(for: "rose.ABC") == "ABC")
        #expect(SessionInfo.roseId(for: "rosary.glorious") == nil)
        #expect(SessionInfo.mysterySet(for: "rose.ABC") == nil)
        #expect(SessionInfo.titleKey(for: "rose.ABC") == "text_rose")
        let rose = RoseMembership(mystery: RoseMystery.all[3])
        #expect(Sessions.rose(for: rose).id == rose.sessionId)
    }

    @MainActor
    @Test func decadesMarkedOutsideTheAppCanBeRemoved() {
        var marked = decade(5)
        marked.outsideApp = true
        #expect(AppState.canRemove(marked))
        #expect(!AppState.canRemove(decade(5)))
    }
}

// MARK: - Texts

@MainActor
struct RoseTextTests {

    private let loc = Localizer()

    @Test func completionShowsTheMysteryAndTheMonth() {
        let mystery = RoseMystery(set: .sorrowful, number: 3)
        var rose = RoseMembership(mystery: mystery, name: "Róża św. Józefa")
        let completion = PrayerCompletion(kind: .rose(mystery, roseId: rose.id), date: .now)
        #expect(completion.sessionId == rose.sessionId)
        #expect(loc.completionTitle(completion) == loc.string("ui_rose_finished"))
        rose.intention = "Za chorych"
        let subtitle = loc.completionSubtitle(completion, rose: rose, log: [])
        #expect(subtitle.contains(loc.roseMysteryTitle(mystery)))
        #expect(subtitle.contains("Róża św. Józefa"))
        #expect(subtitle.contains(loc.string("ui_rose_this_month")))
    }

    @Test func rosterListNamesEveryMemberWithTheirMystery() {
        var rose = RoseMembership(mystery: RoseMystery.all[0], name: "Róża św. Józefa")
        rose.roster = ["Anna", "Maria"]
        rose.intention = "Za chorych"
        let text = loc.roseRosterText(rose)
        #expect(text.contains("1. Anna – \(loc.roseMysteryFullTitle(rose.rosterMystery(at: 0)))"))
        #expect(text.contains("2. Maria – \(loc.roseMysteryFullTitle(rose.rosterMystery(at: 1)))"))
        #expect(text.contains("Za chorych"))
        #expect(!text.contains("%@"))
    }

    @Test func roseTextsExistInEveryLanguage() {
        let keys = ["text_rose", "ui_rose_join_hint", "ui_rose_about", "ui_rose_my_mystery", "ui_rose_change_day",
                    "ui_rose_name", "ui_rose_intention", "ui_rose_intention_placeholder", "ui_rose_join",
                    "ui_rose_pray", "ui_rose_prayed_today", "ui_rose_progress", "ui_rose_this_month", "ui_rose_total",
                    "ui_rose_cycle", "ui_rose_next_change", "ui_rose_next_mystery", "ui_rose_settings",
                    "ui_rose_introduction", "ui_rose_introduction_hint", "ui_rose_reminder", "ui_rose_reminder_hint",
                    "ui_rose_zelator", "ui_rose_zelator_hint", "ui_rose_members", "ui_rose_add_member",
                    "ui_rose_member_placeholder", "ui_rose_first_member_mystery", "ui_rose_share_list",
                    "ui_rose_list_title", "ui_rose_leave", "ui_rose_leave_title", "ui_rose_leave_message",
                    "ui_rose_finished", "notif_rose_daily", "notif_rose_change",
                    "ui_rose_add", "ui_rose_roses", "ui_rose_today", "ui_rose_achievements"]
            + RoseChangeDay.allCases.map(\.titleKey)
        for key in keys {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
        #expect(Localizer.titleCased("living rosary", language: .english) == "Living Rosary")
    }
}
