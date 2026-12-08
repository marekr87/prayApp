import SwiftUI

// MARK: - The litanies

/// The litanies of the app. Their texts come only from Church sources (see `source` in
/// litanies.json and tools/litanies); a language without an official text shows the English one.
enum Litany: String, CaseIterable, Identifiable {
    case loreto
    case joseph

    var id: String { rawValue }
    /// As in the prayer log: "litany.loreto"
    var sessionId: String { "\(Self.idPrefix)\(rawValue)" }
    var titleKey: String { "text_litany_\(rawValue)" }

    var symbol: String {
        switch self {
        case .loreto: "star.fill"
        case .joseph: "hammer.fill"
        }
    }

    static let idPrefix = "litany."
    static let tint = Color(red: 0.40, green: 0.55, blue: 0.90)

    static func from(sessionId: String) -> Litany? {
        guard sessionId.hasPrefix(idPrefix) else { return nil }
        return Litany(rawValue: String(sessionId.dropFirst(idPrefix.count)))
    }
}

enum LitanyTexts {
    struct Language: Decodable {
        let source: String
        /// "Lord, have mercy" … "Christ, graciously hear us", said by all
        let kyrie: [String]
        /// Each invocation with its response
        let calls: [[String]]
        let agnus: [[String]]
        /// The closing versicle and response (empty in the sung Latin form)
        let versicle: [String]
        let oremus: String
        let collect: String
    }

    static let all: [String: [String: Language]] = {
        guard let url = Bundle.main.url(forResource: "litanies", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([String: [String: Language]].self, from: data) else { return [:] }
        return decoded
    }()

    /// The text in that language and the language it is really in (English without an official text)
    static func texts(_ litany: Litany, for language: AppLanguage) -> (texts: Language, language: AppLanguage)? {
        guard let texts = all[litany.rawValue] else { return nil }
        if let own = texts[language.code] { return (own, language) }
        return texts["en"].map { ($0, .english) }
    }

    /// How many invocations go on one card – a screen without scrolling
    static let callsPerCard = 8

    /// The invocations of one card: each run with the same response, then the response after a dash,
    /// as the people answer
    static func cardText(_ calls: ArraySlice<[String]>) -> String {
        var lines: [String] = []
        var run: [String] = []
        var response: String?
        func close() {
            guard let response, !run.isEmpty else { return }
            lines += run
            lines.append("– \(response)")
            run = []
        }
        for call in calls where call.count == 2 {
            if call[1] != response {
                close()
                response = call[1]
            }
            run.append(call[0])
        }
        close()
        return lines.joined(separator: "\n")
    }
}

extension Sessions {
    /// A litany step by step: the Kyrie, the invocations a few at a time, the Agnus Dei, the versicle
    /// and the closing prayer – in the language of the rosary
    @MainActor
    static func litany(_ litany: Litany, loc: Localizer) -> PrayerSession {
        let wanted = loc.language(for: .rosary)
        var steps: [PrayerStep] = []
        func add(_ title: String, _ body: String) {
            steps.append(PrayerStep(id: steps.count, titleKey: title, bodyKey: "", literalBody: body))
        }
        guard let (texts, language) = LitanyTexts.texts(litany, for: wanted) else {
            return PrayerSession(id: litany.sessionId, domain: .rosary, titleKey: litany.titleKey,
                                 symbol: litany.symbol, tint: Litany.tint, mysterySet: nil, steps: [])
        }
        let name = loc.string(litany.titleKey, in: language)
        // Without an official text in this language the litany is in English – said once, at the start
        if language != wanted {
            add(loc.string(litany.titleKey), loc.string("ui_angelus_english_note"))
        }
        if !texts.kyrie.isEmpty { add(name, texts.kyrie.joined(separator: "\n")) }
        var start = 0
        while start < texts.calls.count {
            let end = min(start + LitanyTexts.callsPerCard, texts.calls.count)
            add(name, LitanyTexts.cardText(texts.calls[start..<end]))
            start = end
        }
        if !texts.agnus.isEmpty {
            add(name, texts.agnus.map { "\($0[0])\n– \($0[1])" }.joined(separator: "\n\n"))
        }
        if texts.versicle.count == 2 { add(name, "\(texts.versicle[0])\n\n– \(texts.versicle[1])") }
        if !texts.collect.isEmpty { add(texts.oremus.isEmpty ? name : texts.oremus, texts.collect) }
        return PrayerSession(id: litany.sessionId, domain: .rosary, titleKey: litany.titleKey,
                             symbol: litany.symbol, tint: Litany.tint, mysterySet: nil, steps: steps)
    }
}

// MARK: - The list of litanies

struct LitaniesView: View {
    @Environment(Localizer.self) private var loc

    var body: some View {
        ZStack {
            AuroraBackground(tint: Litany.tint)
            ScrollView {
                GlassEffectContainer(spacing: 18) {
                    VStack(spacing: 18) {
                        ForEach(Litany.allCases) { litany in
                            HomeView.card(route: .litany(litany.rawValue), symbol: litany.symbol,
                                          title: loc.title(litany.titleKey), subtitle: nil, tint: Litany.tint)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        }
        .foregroundStyle(.primary)
        .navigationTitle(loc.string("text_litanies"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
