import Foundation
import Testing
import UIKit
@testable import pray

@MainActor
struct SaintsTests {
    private let calendar = Calendar(identifier: .gregorian)

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 20) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private func saint(_ id: String, _ feast: String, achievement: String? = nil) -> Card {
        let texts = Array(repeating: id, count: 12)
        let json = """
        {"id":"\(id)","feast":"\(feast)","years":"","symbol":"book","color":"#123456",
         "name":\(texts),"patron":\(texts),"bio":\(texts),"achievement":\(achievement.map { "\"\($0)\"" } ?? "null")}
        """
        return Card(saint: try! JSONDecoder().decode(Saint.self, from: Data(json.utf8)))
    }

    private func entry(_ date: Date) -> PrayerLogEntry {
        PrayerLogEntry(date: date, sessionId: "chaplet", startedAt: date)
    }

    /// Prayer on `count` consecutive days from 1 January 2026
    private func days(_ count: Int) -> [PrayerLogEntry] {
        (0..<count).map { entry(calendar.date(byAdding: .day, value: $0, to: date(2026, 1, 1))!) }
    }

    private var cards: [Card] {
        [saint("joseph", "03-19"), saint("patrick", "03-17"), saint("francis", "10-04"),
         saint("bartolo", "10-05", achievement: "pompeian_54")]
    }

    /// On a saint's day, that very saint comes
    @Test func feastDay() {
        let unlocks = CardCollection.unlocks(log: [entry(date(2026, 3, 19))], achievements: [:], cards: cards, calendar: calendar)
        #expect(unlocks["saints:joseph"] == calendar.startOfDay(for: date(2026, 3, 19)))
    }

    /// Every day of prayer brings at least one card; two prayers on one day count once
    @Test func atLeastOneCardPerDay() {
        let twice = [entry(date(2026, 1, 5, 8)), entry(date(2026, 1, 5, 21))]
        #expect(CardCollection.unlocks(log: twice, achievements: [:], cards: cards, calendar: calendar).count == 1)
        #expect(CardCollection.unlocks(log: days(3), achievements: [:], cards: cards, calendar: calendar).count == 3)
    }

    /// A card tied to an achievement does not come by chance before the last day…
    @Test func achievementCards() {
        let log = (1...2).map { entry(date(2026, 10, $0)) }
        let without = CardCollection.unlocks(log: log, achievements: [:], cards: cards, calendar: calendar)
        #expect(without["saints:bartolo"] == nil)
        let status = AchievementStatus(achievement: Achievements.byId["pompeian_54"]!, value: 54, unlockedAt: date(2026, 10, 2))
        let with = CardCollection.unlocks(log: log, achievements: ["pompeian_54": status], cards: cards, calendar: calendar)
        #expect(with["saints:bartolo"] == date(2026, 10, 2))
    }

    /// …and every achievement brings extra cards
    @Test func achievementBonus() {
        let log = days(1)
        let status = AchievementStatus(achievement: Achievements.byId["first"]!, value: 1, unlockedAt: date(2026, 1, 1))
        let plain = CardCollection.unlocks(log: log, achievements: [:], calendar: calendar).count
        let bonus = CardCollection.unlocks(log: log, achievements: ["first": status], calendar: calendar).count
        #expect(bonus == plain + CardCollection.bonusPerAchievement)
    }

    /// After a year of prayer the whole collection is there – and not much sooner
    @Test func wholeCollectionAfterAYear() {
        let total = CardCollection.all.count
        let year = CardCollection.unlocks(log: days(CardCollection.daysToComplete), achievements: [:], calendar: calendar)
        #expect(year.count == total)
        let half = CardCollection.unlocks(log: days(182), achievements: [:], calendar: calendar)
        #expect(half.count < total * 6 / 10)
    }

    /// The draw depends only on the history: the same log gives the same cards
    @Test func sameCardsEverywhere() {
        let log = days(40)
        #expect(CardCollection.unlocks(log: log, achievements: [:], calendar: calendar)
                == CardCollection.unlocks(log: log.reversed(), achievements: [:], calendar: calendar))
    }

    /// Every album: every card has every text, a known picture and a unique id
    @Test func albumData() {
        #expect(Set(CardCollection.all.map(\.id)).count == CardCollection.all.count)
        for category in CardCategory.allCases {
            #expect(!(CardCollection.byCategory[category] ?? []).isEmpty, "\(category)")
        }
        #expect(CardCollection.byCategory[.popes]?.count == 267)
        for card in CardCollection.all {
            #expect(card.names.count == 12 && card.lines.count == 12 && card.bios.count == 12, "\(card.id)")
            #expect(card.names.allSatisfy { !$0.isEmpty } && card.bios.allSatisfy { $0.count > 40 }, "\(card.id)")
            #expect(CardArt.symbol(card.symbol) != "sparkles", "\(card.id): \(card.symbol)")
            if card.category == .saints { #expect(card.feastDate(in: 2024, calendar: calendar) != nil, "\(card.id)") }
            if let key = card.achievement { #expect(Achievements.byId[key] != nil, "\(card.id): \(key)") }
        }
    }

    /// Every stained-glass window: real SF Symbols and a known scene
    @Test func pictures() {
        let scenes: Set = ["sea", "fire", "night", "desert", "mountain", "garden", "city", "sky"]
        for card in CardCollection.all {
            #expect(UIImage(systemName: card.picture.main) != nil, "\(card.id): \(card.picture.main)")
            #expect(UIImage(systemName: card.picture.second) != nil, "\(card.id): \(card.picture.second)")
            #expect(scenes.contains(card.picture.scene), "\(card.id): \(card.picture.scene)")
        }
    }

    @Test func saintsRememberedOnTheirMemorial() {
        // 6 December: St Nicholas
        let nicholas = Reminders.saintsRemembered(on: prayTests.date(day: 6, month: 12), calendar: testCalendar)
        #expect(nicholas.contains { $0.cardId == "nicholas" })
        for card in nicholas {
            #expect(card.category == .saints)
            #expect(card.month == 12 && card.day == 6)
        }
        // Every saint is remembered on exactly one day of the year
        var days = 0
        for offset in 0..<365 {
            let day = testCalendar.date(byAdding: .day, value: offset, to: prayTests.date(day: 1, month: 1, year: 2027))!
            days += Reminders.saintsRemembered(on: day, calendar: testCalendar).count
        }
        #expect(days == CardCollection.byCategory[.saints]?.count)
    }

    @Test func linksToTheCollectionAndToACard() throws {
        let card = try #require(CardCollection.byCategory[.popes]?.first)
        #expect(DeepLink.routes(for: DeepLink.card(card.id)) == [.collection, .cards(.popes), .card(card.id)])
        #expect(DeepLink.routes(for: DeepLink.collection) == [.collection])
        #expect(DeepLink.routes(for: DeepLink.card("nobody")) == [.collection])
    }

    @Test func saintReminderTextsExistInEveryLanguage() {
        for key in ["ui_saint_reminder", "ui_saint_reminder_hint", "notif_saint_title", "notif_saint_missing"] {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }

    @Test func collectionTextsExistInEveryLanguage() {
        for key in ["ui_collection", "ui_collection_hint", "ui_saints", "ui_bible_people", "ui_bible_events", "ui_popes",
                    "ui_card_new", "ui_card_open", "ui_pontificate", "ui_saint_locked", "ui_saint_feast", "ui_saint_patron",
                    "ui_saint_collected", "guide_saints_t", "guide_saints_b"] {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }
}

@MainActor
struct CollectionPerformanceTests {
    /// The collection is recomputed whenever a prayer is recorded – it must stay quick
    @Test func unlockingIsQuick() {
        let calendar = Calendar(identifier: .gregorian)
        let start = calendar.date(from: DateComponents(year: 2025, month: 1, day: 1, hour: 20))!
        let log = (0..<500).map { day -> PrayerLogEntry in
            let date = calendar.date(byAdding: .day, value: day, to: start)!
            return PrayerLogEntry(date: date, sessionId: "chaplet", startedAt: date)
        }
        let clock = ContinuousClock()
        let elapsed = clock.measure { _ = CardCollection.unlocks(log: log, achievements: [:], calendar: calendar) }
        #expect(elapsed < .milliseconds(150), "\(elapsed)")
    }
}
