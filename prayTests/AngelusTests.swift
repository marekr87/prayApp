import Foundation
import Testing
@testable import pray

@MainActor
struct AngelusTests {
    /// Official texts for every app language except Turkish (no official text – English is used)
    @Test func officialTextsForTheLanguages() {
        for language in AppLanguage.allCases {
            let texts = AngelusTexts.texts(for: language)
            #expect(texts != nil, "\(language)")
            #expect(texts?.language == (language == .turkish ? .english : language), "\(language)")
        }
        for (code, entry) in AngelusTexts.all {
            #expect(!entry.source.isEmpty, "\(code)")
            #expect(entry.angelus.versicles.count == 4 && entry.angelus.versicles.allSatisfy { $0.count == 2 }, "\(code)")
            #expect(!entry.angelus.collect.isEmpty && !entry.regina.antiphon.isEmpty, "\(code)")
        }
    }

    /// The Angelus: 4 versicles, 3 Hail Marys, the prayer and the Glory Be
    @Test func angelusSteps() {
        let loc = Localizer()
        let session = Sessions.angelus(loc: loc, date: Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 6))!)
        #expect(session.id == "angelus")
        let extra = AngelusTexts.texts(for: loc.language(for: .rosary))?.language == loc.language(for: .rosary) ? 0 : 1
        #expect(session.steps.count == 9 + extra)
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
