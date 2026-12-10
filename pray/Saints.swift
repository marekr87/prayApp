import SwiftUI

// MARK: - A saint's card

/// One card of the album of saints (saints.json, shared with Android). Every text is in the 12 app
/// languages, in the order of `Saint.languageOrder`.
struct Saint: Decodable, Identifiable, Hashable {
    let id: String
    /// The day of the memorial, "MM-DD"
    let feast: String
    /// The years of life, the same in every language, e.g. "1225–1274" or "†~304"
    let years: String
    /// The attribute drawn on the card (a key of `CardArt.symbol`)
    let symbol: String
    /// The color of the card, "#RRGGBB"
    let color: String
    let name: [String]
    let patron: [String]
    let bio: [String]
    /// An achievement that unlocks this card instead of a day of prayer (e.g. the Pompeian novena)
    let achievement: String?
    /// The stained-glass picture (tools/cards/art.py)
    let art: CardPicture?

    static let languageOrder: [AppLanguage] = [.polish, .english, .latin, .german, .french, .italian,
                                               .spanish, .portuguese, .dutch, .swedish, .croatian, .turkish]

    private func text(_ list: [String], _ language: AppLanguage) -> String {
        let index = Self.languageOrder.firstIndex(of: language) ?? 1
        return list.indices.contains(index) ? list[index] : (list.dropFirst().first ?? "")
    }

    func name(in language: AppLanguage) -> String { text(name, language) }
    func patron(in language: AppLanguage) -> String { text(patron, language) }
    func bio(in language: AppLanguage) -> String { text(bio, language) }

    var month: Int { Int(feast.prefix(2)) ?? 1 }
    var day: Int { Int(feast.suffix(2)) ?? 1 }

    var tint: Color {
        let hex = UInt32(color.dropFirst(), radix: 16) ?? 0x6B4E9B
        return Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                     blue: Double(hex & 0xFF) / 255)
    }

    /// The memorial in a given year
    func feastDate(in year: Int, calendar: Calendar = .current) -> Date? {
        calendar.date(from: DateComponents(year: year, month: month, day: day))
    }
}

// MARK: - All the saints

enum Saints {
    static let all: [Saint] = {
        guard let url = Bundle.main.url(forResource: "saints", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let saints = try? JSONDecoder().decode([Saint].self, from: data) else { return [] }
        // The album goes through the year, from January
        return saints.sorted { ($0.month, $0.day) < ($1.month, $1.day) }
    }()

    static let byId: [String: Saint] = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
}
