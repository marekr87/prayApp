import Foundation
import Testing
@testable import pray

@MainActor
struct AngelusTests {
    /// Public-domain texts for Latin, English, Polish and French; the other languages use English
    @Test func publicDomainTextsForTheLanguages() {
        let own: Set<String> = ["la", "en", "pl", "fr"]
        #expect(Set(AngelusTexts.all.keys) == own)
        for language in AppLanguage.allCases {
            #expect(AngelusTexts.texts(for: language)?.language == (own.contains(language.code) ? language : .english), "\(language)")
        }
        for (code, entry) in AngelusTexts.all {
            #expect(!entry.source.isEmpty, "\(code)")
            #expect(entry.angelus.versicles.count >= 3 && entry.angelus.versicles.allSatisfy { $0.count == 2 }, "\(code)")
            #expect(!entry.angelus.collect.isEmpty && !entry.regina.antiphon.isEmpty, "\(code)")
        }
        // French has no old Regina Caeli – it is said in English
        #expect(AngelusTexts.all["fr"]?.reginaLanguage == "en")
    }

    /// The Angelus: 4 versicles, 3 Hail Marys, the prayer and the Glory Be
    @Test func angelusSteps() {
        let loc = Localizer()
        let session = Sessions.angelus(loc: loc, date: Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 6))!)
        #expect(session.id == "angelus")
        let texts = AngelusTexts.texts(for: loc.language(for: .rosary))
        let extra = texts?.language == loc.language(for: .rosary) ? 0 : 1
        // The versicles, a Hail Mary after the first three, the prayer and the Glory Be
        let versicles = texts?.texts.angelus.versicles.count ?? 0
        #expect(session.steps.count == versicles + 3 + 2 + extra)
        #expect(session.steps.map(\.id) == Array(0..<session.steps.count))
        #expect(session.steps.allSatisfy { !($0.literalBody ?? "").isEmpty })
    }

    /// In the Easter season the Regina Caeli is prayed instead
    @Test func reginaCaeliInEasterSeason() {
        let session = Sessions.angelus(loc: Localizer(), date: Calendar.current.date(from: DateComponents(year: 2026, month: 4, day: 10))!)
        #expect(session.id == "regina")
        #expect(!session.steps.isEmpty)
    }

    @Test func noteAndNameExistInEveryLanguage() {
        for key in ["text_regina_caeli", "ui_angelus_english_note"] {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }
}
