import SwiftUI

// MARK: - Texts of the Angelus and the Regina Caeli

/// The texts in each language from public-domain sources – old approved prayer books (see `source` in
/// angelus.json and tools/angelus). Languages without such a text use English, with a short note.
enum AngelusTexts {
    struct Angelus: Decodable {
        /// Four versicles with their responses
        let versicles: [[String]]
        let oremus: String
        let collect: String
    }

    struct Regina: Decodable {
        let antiphon: String
        let versicle: String
        let response: String
        let oremus: String
        let collect: String
    }

    struct Language: Decodable {
        let source: String
        let angelus: Angelus
        let regina: Regina
        /// The language of the Regina Caeli when it is not the language of the Angelus (French: English)
        var reginaLanguage: String? = nil
    }

    static let all: [String: Language] = {
        guard let url = Bundle.main.url(forResource: "angelus", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([String: Language].self, from: data) else { return [:] }
        return decoded
    }()

    /// The texts for a language and the language they are really in (English when there is no official text)
    static func texts(for language: AppLanguage) -> (texts: Language, language: AppLanguage)? {
        if let own = all[language.code] { return (own, language) }
        return all["en"].map { ($0, .english) }
    }
}

// MARK: - The prayer, step by step

extension Sessions {
    static let angelusTint = Color(red: 0.93, green: 0.70, blue: 0.32)

    /// The versicle, and below it the response after a dash – as in prayer books, without the ℣ ℟ signs,
    /// which come out in another typeface and break the centred lines
    private static func versicle(_ versicle: String, _ response: String) -> String {
        "\(versicle)\n\n– \(response)"
    }

    /// The Angelus – or, from Easter to Pentecost, the Regina Caeli – in the language of the rosary
    @MainActor
    static func angelus(loc: Localizer, date: Date = .now) -> PrayerSession {
        let regina = Liturgy.isEasterSeason(date)
        let wanted = loc.language(for: .rosary)
        let titleKey = regina ? "text_regina_caeli" : "ui_angelus_reminder"
        var steps: [PrayerStep] = []
        func add(_ title: String, _ body: String) {
            steps.append(PrayerStep(id: steps.count, titleKey: title, bodyKey: "", literalBody: body))
        }

        guard let (texts, angelusLanguage) = AngelusTexts.texts(for: wanted) else {
            return PrayerSession(id: regina ? "regina" : "angelus", domain: .rosary, titleKey: titleKey,
                                 symbol: "bell.fill", tint: angelusTint, mysterySet: nil, steps: [])
        }
        // The Regina Caeli may come from another language than the Angelus
        let language = regina ? (texts.reginaLanguage.flatMap { code in AppLanguage.allCases.first { $0.code == code } }
            ?? angelusLanguage) : angelusLanguage
        // Without an official text in this language the prayer is in English – said once, at the start
        if language != wanted {
            add(loc.string(titleKey), loc.string("ui_angelus_english_note"))
        }
        let name = loc.string(titleKey, in: language)
        let hailMaryTitle = loc.string("hail_mary", in: language)
        let hailMary = loc.string("hail_mary_prayer", in: language)

        if regina {
            let r = texts.regina
            add(name, r.antiphon)
            if !r.versicle.isEmpty { add(name, versicle(r.versicle, r.response)) }
            if !r.collect.isEmpty { add(r.oremus, r.collect) }
        } else {
            let a = texts.angelus
            for (index, pair) in a.versicles.enumerated() where pair.count == 2 {
                add(name, versicle(pair[0], pair[1]))
                // A Hail Mary after each of the first three versicles
                if index < 3 { add(hailMaryTitle, hailMary) }
            }
            add(a.oremus, a.collect)
            add(loc.string("glory_be", in: language), loc.string("glory_be_prayer", in: language))
        }
        return PrayerSession(id: regina ? "regina" : "angelus", domain: .rosary, titleKey: titleKey,
                             symbol: "bell.fill", tint: angelusTint, mysterySet: nil, steps: steps)
    }
}
