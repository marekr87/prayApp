import Foundation
import Testing
@testable import pray

@MainActor
struct LitanyTests {
    /// The languages with an official text of the Litany of Loreto; the others use English
    private let official: Set<String> = ["la", "pl", "en", "de", "fr", "it", "es", "pt", "sv", "hr"]

    @Test func officialTextsAndEnglishOtherwise() {
        for language in AppLanguage.allCases {
            let texts = LitanyTexts.texts(.loreto, for: language)
            #expect(texts != nil, "\(language)")
            #expect(texts?.language == (official.contains(language.code) ? language : .english), "\(language)")
        }
        #expect(Set(LitanyTexts.all["loreto"]?.keys ?? [:].keys) == official)
    }

    @Test func everyTextIsComplete() {
        for (name, languages) in LitanyTexts.all {
            for (code, entry) in languages {
                #expect(!entry.source.isEmpty, "\(name) \(code)")
                #expect(entry.calls.count >= 35, "\(name) \(code)")
                #expect(entry.calls.allSatisfy { $0.count == 2 && !$0[0].isEmpty && !$0[1].isEmpty }, "\(name) \(code)")
                #expect(entry.agnus.count == 3, "\(name) \(code)")
            }
        }
    }

    /// The invocations added in 2020 are in every language
    @Test func theInvocationsOf2020() throws {
        let words = ["la": "Solacium migrantium", "pl": "Pociecho migrantów", "en": "Solace of Migrants", "it": "Conforto dei migranti",
                     "es": "Consuelo de los migrantes", "fr": "Réconfort des Migrants", "de": "Hilfe der Migranten",
                     "pt": "Socorro dos migrantes", "sv": "Migranternas tröst", "hr": "Okrjepo selilaca"]
        for (code, word) in words {
            let calls = try #require(LitanyTexts.all["loreto"]?[code]).calls.map { $0[0] }
            #expect(calls.contains { $0.contains(word) }, "\(code)")
        }
    }

    /// The Litany of Saint Joseph: the seven invocations of 2021 in every official text
    @Test func saintJosephWithTheInvocationsOf2021() throws {
        let words = ["la": "Custos Redemptóris", "en": "Guardian of the Redeemer", "pl": "Opiekunie Odkupiciela", "hr": "Čuvaru Otkupiteljev"]
        #expect(Set(LitanyTexts.all["joseph"]?.keys ?? [:].keys) == Set(words.keys))
        for (code, word) in words {
            let calls = try #require(LitanyTexts.all["joseph"]?[code]).calls.map { $0[0] }
            #expect(calls.contains { $0.contains(word) }, "\(code)")
        }
        #expect(LitanyTexts.texts(.joseph, for: .italian)?.language == .english)
    }

    @Test func cardsShowTheResponseAfterEachRun() {
        let calls: ArraySlice<[String]> = [["A,", "have mercy on us."], ["B,", "have mercy on us."], ["C,", "pray for us."]][...]
        #expect(LitanyTexts.cardText(calls) == "A,\nB,\n– have mercy on us.\nC,\n– pray for us.")
    }

    @Test func sessionSteps() throws {
        let loc = Localizer()
        let session = Sessions.litany(.loreto, loc: loc)
        #expect(session.id == "litany.loreto")
        #expect(session.steps.map(\.id) == Array(0..<session.steps.count))
        #expect(session.steps.allSatisfy { !($0.literalBody ?? "").isEmpty })
        let texts = try #require(LitanyTexts.texts(.loreto, for: loc.language(for: .rosary)))
        let cards = (texts.texts.calls.count + LitanyTexts.callsPerCard - 1) / LitanyTexts.callsPerCard
        #expect(session.steps.count >= cards + 2)
        #expect(SessionInfo.titleKey(for: session.id) == "text_litany_loreto")
    }

    @Test func achievementsForLitanies() {
        let log = (0..<10).map { entry("litany.loreto", date(day: 1 + $0)) }
        let result = Achievements.evaluate(log, calendar: testCalendar)
        #expect(result["litany_first"]?.isUnlocked == true)
        #expect(result["litanies_10"]?.isUnlocked == true)
        #expect(result["litanies_50"]?.value == 10)
    }

    @Test func namesExistInEveryLanguage() {
        for key in ["text_litanies", "text_litany_loreto", "text_litany_joseph"] {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }
}
