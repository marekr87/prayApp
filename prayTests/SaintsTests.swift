import Foundation
import Testing
@testable import pray

@MainActor
struct SaintsTests {
    private let calendar = Calendar(identifier: .gregorian)

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 20) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private func saint(_ id: String, _ feast: String, achievement: String? = nil) -> Saint {
        let texts = Array(repeating: id, count: 12)
        let json = """
        {"id":"\(id)","feast":"\(feast)","years":"","symbol":"book","color":"#123456",
         "name":\(texts),"patron":\(texts),"bio":\(texts),"achievement":\(achievement.map { "\"\($0)\"" } ?? "null")}
        """
        return try! JSONDecoder().decode(Saint.self, from: Data(json.utf8))
    }

    private func entry(_ date: Date) -> PrayerLogEntry {
        PrayerLogEntry(date: date, sessionId: "chaplet", startedAt: date)
    }

    private var saints: [Saint] {
        [saint("joseph", "03-19"), saint("patrick", "03-17"), saint("francis", "10-04"),
         saint("bartolo", "10-05", achievement: "pompeian_54")]
    }

    /// On a saint's day, that very saint; on other days the saint whose memorial comes next
    @Test func feastDayAndNextSaint() {
        let log = [entry(date(2026, 3, 19)), entry(date(2026, 3, 1))]
        let unlocks = Saints.unlocks(log: log, achievements: [:], saints: saints, calendar: calendar)
        // 1 March: the next memorial is Patrick (17 March); 19 March: Joseph
        #expect(unlocks["patrick"] == calendar.startOfDay(for: date(2026, 3, 1)))
        #expect(unlocks["joseph"] == calendar.startOfDay(for: date(2026, 3, 19)))
        #expect(unlocks["francis"] == nil)
    }

    /// Two prayers on one day reveal one card
    @Test func oneCardPerDay() {
        let log = [entry(date(2026, 1, 5, 8)), entry(date(2026, 1, 5, 21))]
        #expect(Saints.unlocks(log: log, achievements: [:], saints: saints, calendar: calendar).count == 1)
    }

    /// A card tied to an achievement comes only with it, never with an ordinary day
    @Test func achievementCards() {
        let log = (1...5).map { entry(date(2026, 10, $0)) }
        let without = Saints.unlocks(log: log, achievements: [:], saints: saints, calendar: calendar)
        #expect(without["bartolo"] == nil)
        let status = AchievementStatus(achievement: Achievements.byId["pompeian_54"]!, value: 54, unlockedAt: date(2026, 10, 5))
        let with = Saints.unlocks(log: log, achievements: ["pompeian_54": status], saints: saints, calendar: calendar)
        #expect(with["bartolo"] == date(2026, 10, 5))
    }

    /// The whole album: every card has every text, a known picture and a valid day
    @Test func albumData() {
        #expect(!Saints.all.isEmpty)
        #expect(Set(Saints.all.map(\.id)).count == Saints.all.count)
        for saint in Saints.all {
            #expect(saint.name.count == 12 && saint.patron.count == 12 && saint.bio.count == 12, "\(saint.id)")
            #expect(saint.name.allSatisfy { !$0.isEmpty } && saint.bio.allSatisfy { $0.count > 40 }, "\(saint.id)")
            #expect(SaintArt.symbol(saint.symbol) != "sparkles", "\(saint.id): \(saint.symbol)")
            #expect(saint.feastDate(in: 2024, calendar: calendar) != nil, "\(saint.id)")
            if let key = saint.achievement { #expect(Achievements.byId[key] != nil, "\(saint.id): \(key)") }
        }
    }

    @Test func saintTextsExistInEveryLanguage() {
        for key in ["ui_saints", "ui_saints_hint", "ui_saint_locked", "ui_saint_feast", "ui_saint_patron",
                    "ui_saint_collected", "ui_saint_new", "guide_saints_t", "guide_saints_b"] {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }
}
