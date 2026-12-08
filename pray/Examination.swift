import SwiftUI

// MARK: - Examination of conscience

/// An examination of conscience before confession, from the Compendium of the Catechism of the
/// Catholic Church (see `source` in examination.json and tools/examination): the Ten Commandments
/// with what they require and forbid, the precepts of the Church and the Act of Contrition.
/// Languages without the Compendium on vatican.va show the English one. It is not a prayer of the
/// history – finishing it only closes it.
enum Examination {
    static let sessionId = "examination"
    static let titleKey = "text_examination"
    static let symbol = "text.magnifyingglass"
    static let tint = Color(red: 0.36, green: 0.52, blue: 0.62)

    struct Question: Decodable {
        let question: String
        let answer: String
    }

    struct Language: Decodable {
        let source: String
        /// For each commandment, its questions of the Compendium
        let commandments: [[Question]]
        let precepts: [Question]
        let contrition: String
    }

    static let all: [String: Language] = {
        guard let url = Bundle.main.url(forResource: "examination", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([String: Language].self, from: data) else { return [:] }
        return decoded
    }()

    static func texts(for language: AppLanguage) -> (texts: Language, language: AppLanguage)? {
        if let own = all[language.code] { return (own, language) }
        return all["en"].map { ($0, .english) }
    }

    /// The questions of a card: each question, then its answer
    static func text(_ questions: [Question]) -> String {
        questions.map { "\($0.question)\n\n\($0.answer)" }.joined(separator: "\n\n")
    }
}

extension Sessions {
    @MainActor
    static func examination(loc: Localizer) -> PrayerSession {
        let wanted = loc.language(for: .rosary)
        var steps: [PrayerStep] = []
        func add(_ title: String, _ body: String) {
            steps.append(PrayerStep(id: steps.count, titleKey: title, bodyKey: "", isAnnouncement: true, literalBody: body))
        }
        if let (texts, language) = Examination.texts(for: wanted) {
            add(loc.string(Examination.titleKey), language == wanted
                ? loc.string("ui_examination_intro")
                : "\(loc.string("ui_examination_intro"))\n\n\(loc.string("ui_angelus_english_note"))")
            for (number, questions) in texts.commandments.enumerated() {
                add(loc.string("ui_commandment_n").replacingOccurrences(of: "%d", with: "\(number + 1)"),
                    Examination.text(questions))
            }
            add(loc.string("ui_precepts"), Examination.text(texts.precepts))
            add(loc.string("ui_act_of_contrition"), texts.contrition)
        }
        return PrayerSession(id: Examination.sessionId, domain: .rosary, titleKey: Examination.titleKey,
                             symbol: Examination.symbol, tint: Examination.tint, mysterySet: nil, steps: steps)
    }
}
