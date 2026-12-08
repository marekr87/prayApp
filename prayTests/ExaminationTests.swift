import Foundation
import Testing
@testable import pray

@MainActor
struct ExaminationTests {
    private let official: Set<String> = ["en", "it", "fr", "de", "es", "pt"]

    @Test func compendiumTextsAndEnglishOtherwise() {
        #expect(Set(Examination.all.keys) == official)
        for language in AppLanguage.allCases {
            #expect(Examination.texts(for: language)?.language == (official.contains(language.code) ? language : .english), "\(language)")
        }
    }

    @Test func tenCommandmentsPreceptsAndContrition() {
        for (code, entry) in Examination.all {
            #expect(entry.commandments.count == 10, "\(code)")
            for questions in entry.commandments + [entry.precepts] {
                #expect(questions.allSatisfy { !$0.question.isEmpty && $0.answer.count > 40 }, "\(code)")
            }
            // The answers carry no references to the Catechism
            #expect(!entry.commandments.flatMap { $0 }.contains { $0.answer.hasPrefix("2") }, "\(code)")
            #expect(entry.contrition.count > 150 && entry.contrition.count < 600, "\(code)")
        }
    }

    @Test func sessionCards() {
        let session = Sessions.examination(loc: Localizer())
        // Introduction, ten commandments, precepts, contrition
        #expect(session.steps.count == 13)
        #expect(session.steps.allSatisfy { !($0.literalBody ?? "").isEmpty })
        for key in ["text_examination", "ui_examination_hint", "ui_examination_intro", "ui_commandment_n", "ui_precepts", "ui_act_of_contrition"] {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }
}
