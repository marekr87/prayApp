import Foundation

/// What the Apple Watch needs to count a rosary: the mysteries of the coming days (in the language
/// of the rosary) and a few words of its interface (in the app language).
/// Must stay identical to the definition in pray/WatchBridge.swift.
struct WatchSnapshot: Codable, Equatable {
    struct Day: Codable, Equatable {
        var date: Date
        /// MysterySet rawValue
        var mysterySet: String
    }

    struct MysteryPart: Codable, Equatable {
        /// MysterySet rawValue
        var id: String
        /// e.g. "Joyful Mysteries"
        var title: String
        /// The five mysteries, e.g. "The Annunciation"
        var mysteries: [String]
    }

    var days: [Day]
    var parts: [MysteryPart]
    var rosaryTitle: String
    var dayMysteriesTitle: String
    var finishedTitle: String
    var startAgain: String
}
