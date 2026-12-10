import SwiftUI

// MARK: - The Way of the Cross

/// The Stations of the Cross from old prayer books in the public domain (see `source` in
/// viacrucis.json and tools/viacrucis). Languages without such a text show the English one.
enum WayOfTheCross {
    static let sessionId = "viacrucis"
    static let titleKey = "text_way_of_cross"
    static let symbol = "cross.fill"
    static let tint = Color(red: 0.55, green: 0.32, blue: 0.62)

    struct Station: Decodable {
        /// "Stacja I"
        let station: String
        let title: String
        /// The readings with their references, the meditation and the prayer
        let text: String
    }

    struct Closing: Decodable {
        let title: String
        let text: String
    }

    struct Language: Decodable {
        let source: String
        /// The prayer before the first station
        let opening: Closing?
        let stations: [Station]
        let closing: Closing?
    }

    static let all: [String: Language] = {
        guard let url = Bundle.main.url(forResource: "viacrucis", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([String: Language].self, from: data) else { return [:] }
        return decoded
    }()

    static func texts(for language: AppLanguage) -> (texts: Language, language: AppLanguage)? {
        if let own = all[language.code] { return (own, language) }
        return all["en"].map { ($0, .english) }
    }
}

extension Sessions {
    /// One card for each station, then the closing prayer – in the language of the rosary
    @MainActor
    static func wayOfTheCross(loc: Localizer) -> PrayerSession {
        let wanted = loc.language(for: .rosary)
        var steps: [PrayerStep] = []
        func add(_ title: String, _ body: String) {
            // Shown like the announcement of a mystery: a large title and the text in the reading size
            steps.append(PrayerStep(id: steps.count, titleKey: title, bodyKey: "", isAnnouncement: true, literalBody: body))
        }
        if let (texts, language) = WayOfTheCross.texts(for: wanted) {
            if language != wanted {
                add(loc.string(WayOfTheCross.titleKey), loc.string("ui_angelus_english_note"))
            }
            if let opening = texts.opening { add(opening.title, opening.text) }
            for station in texts.stations {
                add("\(station.station)\n\(station.title)", station.text)
            }
            if let closing = texts.closing { add(closing.title, closing.text) }
        }
        return PrayerSession(id: WayOfTheCross.sessionId, domain: .rosary, titleKey: WayOfTheCross.titleKey,
                             symbol: WayOfTheCross.symbol, tint: WayOfTheCross.tint, mysterySet: nil, steps: steps)
    }
}
