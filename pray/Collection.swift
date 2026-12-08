import SwiftUI

// MARK: - Categories

/// The four albums of the collection, in the order they appear behind the "Collection" tile
enum CardCategory: String, CaseIterable, Identifiable, Hashable {
    case saints
    case biblePeople = "bible_people"
    case bibleEvents = "bible_events"
    case popes

    var id: String { rawValue }

    /// Key of the category name in the app texts
    var titleKey: String {
        switch self {
        case .saints: "ui_saints"
        case .biblePeople: "ui_bible_people"
        case .bibleEvents: "ui_bible_events"
        case .popes: "ui_popes"
        }
    }

    var icon: String {
        switch self {
        case .saints: "person.crop.square.on.square.angled.fill"
        case .biblePeople: "person.2.fill"
        case .bibleEvents: "book.pages.fill"
        case .popes: "key.fill"
        }
    }

    var tint: Color {
        switch self {
        case .saints: Color(red: 0.85, green: 0.65, blue: 0.25)
        case .biblePeople: Color(red: 0.35, green: 0.55, blue: 0.40)
        case .bibleEvents: Color(red: 0.30, green: 0.45, blue: 0.70)
        case .popes: Color(red: 0.60, green: 0.30, blue: 0.35)
        }
    }
}

// MARK: - One card

/// The stained-glass window of a card: the scene behind (sea, mountain, night…) and two SF Symbols –
/// the main emblem and a second motif from the card's story (picked by tools/cards/art.py)
struct CardPicture: Decodable, Hashable {
    let main: String
    let second: String
    let scene: String
}

/// A card of the Bible people, Bible events or popes (bible_people.json, bible_events.json, popes.json –
/// built by tools/cards/build.py and shared with Android)
private struct CollectionCardData: Decodable {
    let id: String
    let years: String
    let symbol: String
    let color: String
    let name: [String]
    let tag: [String]?
    let bio: [String]
    let art: CardPicture?
}

/// One card of any album. Texts are in the 12 app languages, in the order of `Saint.languageOrder`.
struct Card: Identifiable, Hashable {
    let category: CardCategory
    /// The id within the album (e.g. "joseph", "creation", "p_leo14")
    let cardId: String
    let years: String
    let symbol: String
    let color: String
    let names: [String]
    /// Saints: the patronage; Bible: the book and chapters; popes: the number in the line of popes
    let lines: [String]
    let bios: [String]
    /// Saints only: the day of the memorial, "MM-DD"
    let feast: String?
    /// A card that comes with an achievement rather than at random
    let achievement: String?
    let picture: CardPicture

    /// Unique across all the albums
    var id: String { "\(category.rawValue):\(cardId)" }

    private func text(_ list: [String], _ language: AppLanguage) -> String {
        let index = Saint.languageOrder.firstIndex(of: language) ?? 1
        return list.indices.contains(index) ? list[index] : (list.dropFirst().first ?? "")
    }

    func name(in language: AppLanguage) -> String { text(names, language) }
    func line(in language: AppLanguage) -> String { text(lines, language) }
    func bio(in language: AppLanguage) -> String { text(bios, language) }

    var tint: Color {
        let hex = UInt32(color.dropFirst(), radix: 16) ?? 0x6B4E9B
        return Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                     blue: Double(hex & 0xFF) / 255)
    }

    var month: Int? { feast.flatMap { Int($0.prefix(2)) } }
    var day: Int? { feast.flatMap { Int($0.suffix(2)) } }

    func feastDate(in year: Int, calendar: Calendar = .current) -> Date? {
        guard let month, let day else { return nil }
        return calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    init(saint: Saint) {
        category = .saints
        cardId = saint.id
        years = saint.years
        symbol = saint.symbol
        color = saint.color
        names = saint.name
        lines = saint.patron
        bios = saint.bio
        feast = saint.feast
        achievement = saint.achievement
        picture = saint.art ?? CardPicture(main: CardArt.symbol(saint.symbol), second: "sparkles", scene: "sky")
    }

    fileprivate init(_ data: CollectionCardData, category: CardCategory) {
        self.category = category
        cardId = data.id
        years = data.years
        symbol = data.symbol
        color = data.color
        names = data.name
        lines = data.tag ?? []
        bios = data.bio
        feast = nil
        achievement = nil
        picture = data.art ?? CardPicture(main: CardArt.symbol(data.symbol), second: "sparkles", scene: "sky")
    }
}

// MARK: - The collection

enum CardCollection {
    /// Every card, album after album (saints through the year, the rest in chronological order)
    static let all: [Card] = CardCategory.allCases.flatMap { cards(in: $0) }

    static let byId: [String: Card] = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

    static func cards(in category: CardCategory) -> [Card] {
        switch category {
        case .saints:
            return Saints.all.map(Card.init(saint:))
        default:
            guard let url = Bundle.main.url(forResource: category.rawValue, withExtension: "json"),
                  let data = try? Data(contentsOf: url),
                  let list = try? JSONDecoder().decode([CollectionCardData].self, from: data) else { return [] }
            return list.map { Card($0, category: category) }
        }
    }

    static let byCategory: [CardCategory: [Card]] = Dictionary(grouping: all, by: \.category)

    /// After this many days of prayer every card is collected
    static let daysToComplete = 365
    /// Extra cards that every achievement brings
    static let bonusPerAchievement = 3

    /// When each card was collected, worked out from the history – the same on every device:
    /// - every day of prayer brings at least one card, and as many as needed so that after
    ///   `daysToComplete` days of prayer the whole collection is complete;
    /// - on a saint's memorial, that saint's card comes first;
    /// - the other cards are drawn at random (the draw depends only on the date, so it is the same
    ///   everywhere); a drawn saint is the one whose memorial comes next;
    /// - every achievement brings `bonusPerAchievement` cards at once, and a few cards come only with
    ///   their achievement (e.g. Bartolo Longo with the Pompeian novena) – until the very last day.
    static func unlocks(log: [PrayerLogEntry], achievements: [String: AchievementStatus],
                        cards: [Card] = all, calendar: Calendar = .current) -> [String: Date] {
        let total = cards.count
        guard total > 0 else { return [:] }
        // Worked on indices with everything precomputed – this runs whenever a prayer is recorded
        let memorial: [Int?] = cards.map { card in card.month.map { dayOfYear($0, card.day ?? 1) } }
        let byChance: [Bool] = cards.map { $0.achievement == nil }
        var unlockedAt = [Date?](repeating: nil, count: total)
        var locked = Array(0..<total)
        var count = 0

        func unlock(_ index: Int, at date: Date) {
            guard unlockedAt[index] == nil else { return }
            unlockedAt[index] = date
            count += 1
            locked.removeAll { $0 == index }
        }

        /// One random card; a drawn saint becomes the saint whose memorial comes next
        func draw(today: Int, using generator: inout SeededGenerator) -> Int? {
            var pool = locked.filter { byChance[$0] }
            if pool.isEmpty { pool = locked }
            guard !pool.isEmpty else { return nil }
            let index = pool[Int(generator.next() % UInt64(pool.count))]
            guard memorial[index] != nil else { return index }
            return pool.compactMap { i in memorial[i].map { (i, ($0 - today + 365) % 365) } }
                .min { $0.1 < $1.1 }?.0 ?? index
        }

        // The prayer days and the achievements, in the order they happened
        let days = PrayerLog.prayerDays(log, calendar: calendar).sorted()
        var events: [(date: Date, event: UnlockEvent)] = days.enumerated().map { ($0.element, .prayerDay($0.offset + 1)) }
        events += achievements.values.compactMap { status in
            guard Achievements.bringsCards(status) else { return nil }
            return status.unlockedAt.map { ($0, .achievement(status.achievement.id)) }
        }
        events.sort { $0.date != $1.date ? $0.date < $1.date : $0.event.order < $1.event.order }

        for (date, event) in events {
            guard !locked.isEmpty else { break }
            var generator = SeededGenerator(date: date, salt: event.salt, calendar: calendar)
            let today = dayOfYear(calendar.component(.month, from: date), calendar.component(.day, from: date))
            switch event {
            case .prayerDay(let number):
                let before = count
                // The saint of the day
                for index in locked where byChance[index] && memorial[index] == today { unlock(index, at: date) }
                let quota = (total * min(number, daysToComplete) + daysToComplete - 1) / daysToComplete
                let target = max(quota, before + 1)
                while count < target, let index = draw(today: today, using: &generator) { unlock(index, at: date) }
            case .achievement(let id):
                for index in locked where cards[index].achievement == id { unlock(index, at: date) }
                for _ in 0..<bonusPerAchievement {
                    guard let index = draw(today: today, using: &generator) else { break }
                    unlock(index, at: date)
                }
            }
        }
        var unlocked: [String: Date] = [:]
        for (index, date) in unlockedAt.enumerated() { if let date { unlocked[cards[index].id] = date } }
        return unlocked
    }

    /// Day of a non-leap year (0–364); 29 February counts as 1 March
    private static let monthStarts = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334]
    static func dayOfYear(_ month: Int, _ day: Int) -> Int {
        min(monthStarts[max(1, min(month, 12)) - 1] + day - 1, 364)
    }
}

/// What can bring cards: a day of prayer (its number) or an achievement (its id)
private enum UnlockEvent {
    case prayerDay(Int)
    case achievement(String)

    /// On the same moment, the day comes before the achievement
    var order: Int {
        switch self {
        case .prayerDay: 0
        case .achievement: 1
        }
    }

    /// Mixed into the seed of the draw, so that a day and an achievement on it draw different cards.
    /// FNV-1a, because Swift's `hashValue` changes from launch to launch.
    var salt: UInt64 {
        switch self {
        case .prayerDay: return 1
        case .achievement(let id):
            return id.utf8.reduce(0xCBF2_9CE4_8422_2325) { ($0 ^ UInt64($1)) &* 0x0000_0100_0000_01B3 }
        }
    }
}

// MARK: - The draw

/// A small random generator (SplitMix64) seeded by the date, so that every device draws the same cards
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    init(date: Date, salt: UInt64, calendar: Calendar) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let day = UInt64((parts.year ?? 0) * 10_000 + (parts.month ?? 0) * 100 + (parts.day ?? 0))
        self.init(seed: day &* 0x9E37_79B9_7F4A_7C15 ^ salt)
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
