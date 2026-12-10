import Foundation
import WidgetKit

/// What the watch face complication shows. The watch app writes it into the shared App Group
/// whenever the phone sends new prayers; the complication only reads it.
/// Must stay identical to the definition in PrayWatchWidget/PrayWatchWidget.swift.
struct ComplicationData: Codable, Equatable {
    struct Day: Codable, Equatable {
        var date: Date
        var name: String
        var symbol: String
    }

    var days: [Day]
    var streakTitle: String
    var streakLastDay: Date?
    var streakLength: Int
    var streakGraceDay: Date?

    static let appGroup = "group.marekr.pray"
    static let key = "complication"
}

extension WatchSnapshot {
    var complication: ComplicationData {
        ComplicationData(
            days: days.map { day in
                ComplicationData.Day(date: day.date, name: mysteryNames?[day.mysterySet] ?? "",
                                     symbol: mysterySymbols?[day.mysterySet] ?? "circle.hexagongrid.fill")
            },
            streakTitle: word("streak", "Streak"),
            streakLastDay: streakLastDay, streakLength: streakLength ?? 0, streakGraceDay: streakGraceDay)
    }
}

enum Complication {
    /// Saves the data for the complication and asks the watch face to redraw it
    static func update(from snapshot: WatchSnapshot) {
        guard let defaults = UserDefaults(suiteName: ComplicationData.appGroup),
              let data = try? JSONEncoder().encode(snapshot.complication) else { return }
        if defaults.data(forKey: ComplicationData.key) == data { return }
        defaults.set(data, forKey: ComplicationData.key)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
