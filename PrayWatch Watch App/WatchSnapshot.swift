import Foundation

/// Everything the Apple Watch shows: the same prayers as the phone, step by step, with their texts
/// already in the languages chosen on the phone. The watch only draws them.
/// Must stay identical to the definition in pray/WatchBridge.swift.
struct WatchSnapshot: Codable, Equatable {
    /// One step of a prayer – the same as a card on the phone
    struct Step: Codable, Equatable {
        var title: String
        /// Index into `texts` (the texts repeat – the Hail Mary – so each is sent once)
        var text: Int
        /// "3. The Proclamation of the Kingdom" – the decade the step belongs to
        var heading: String?
        /// A small label above the title: "Optional", "2 / 5" on a mystery
        var badge: String?
        /// "Fruit: Humility" on the announcement of a mystery
        var fruit: String?
        var beadTotal: Int?
        var beadFilled: Int
        var isAnnouncement: Bool
    }

    /// One prayer that can be prayed, e.g. the Glorious Mysteries or the chaplet
    struct Prayer: Codable, Equatable, Identifiable {
        /// The id of the prayer on the phone (rosary.glorious, chaplet, rose.<id> …)
        var id: String
        var title: String
        /// e.g. "Glorious Mysteries"
        var subtitle: String?
        var symbol: String
        /// Red, green, blue
        var tint: [Double]
        var steps: [Step]
    }

    /// A row of the menu – the same as a card on the phone's home screen
    struct Section: Codable, Equatable, Identifiable {
        var id: String
        var title: String
        var subtitle: String?
        var symbol: String
        var tint: [Double]
        /// The prayers to choose from; with one it opens at once
        var prayers: [String]
        /// Prayers already done (the parts of today's novena day)
        var done: [String]
    }

    struct Day: Codable, Equatable {
        var date: Date
        /// MysterySet rawValue
        var mysterySet: String
    }

    /// Which part of the rosary is for each of the coming days (today's is put first)
    var days: [Day]
    var sections: [Section]
    var prayers: [Prayer]
    var texts: [String]
    /// A few words of the interface in the app language
    var words: [String: String]
    /// The accessibility settings of the phone: the size of the prayer text (1 = as the system) and bold
    var textScale: Double?
    var boldText: Bool?
    /// For the complication: the latest run of prayer days and the protected missed day after it
    var streakLastDay: Date? = nil
    var streakLength: Int? = nil
    var streakGraceDay: Date? = nil
    /// For the complication: MysterySet rawValue → its name and symbol
    var mysteryNames: [String: String]? = nil
    var mysterySymbols: [String: String]? = nil
}

extension WatchSnapshot {
    func prayer(_ id: String) -> Prayer? { prayers.first { $0.id == id } }
    func word(_ key: String, _ fallback: String) -> String { words[key] ?? fallback }

    /// The part of the rosary for today (the phone may not have been opened today)
    func todaySet(calendar: Calendar = .current) -> String? {
        days.first { calendar.isDateInToday($0.date) }?.mysterySet
    }
}
