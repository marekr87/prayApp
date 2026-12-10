import SwiftUI
import WidgetKit

// MARK: - Data from the watch app

/// Must stay identical to the definition in PrayWatch Watch App/ComplicationData.swift – the watch
/// app writes it into the shared App Group, the complication only reads it.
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

    static func load() -> ComplicationData? {
        guard let data = UserDefaults(suiteName: appGroup)?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(ComplicationData.self, from: data)
    }

    static let sample = ComplicationData(
        days: [Day(date: .now, name: "Glorious Mysteries", symbol: "crown.fill")],
        streakTitle: "Streak", streakLastDay: .now, streakLength: 7)
}

// MARK: - Timeline

struct ComplicationEntry: TimelineEntry {
    let date: Date
    let data: ComplicationData?

    private var calendar: Calendar { .current }

    /// The mysteries of the day of this entry
    var day: ComplicationData.Day? {
        data?.days.first { calendar.isDate($0.date, inSameDayAs: date) }
    }

    /// The streak on the day of this entry: it counts while the run ends today or yesterday,
    /// or the day before when yesterday is protected
    var streak: Int {
        guard let data, let last = data.streakLastDay else { return 0 }
        let today = calendar.startOfDay(for: date)
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return 0 }
        let lastDay = calendar.startOfDay(for: last)
        if lastDay == today || lastDay == yesterday { return data.streakLength }
        if let grace = data.streakGraceDay, calendar.startOfDay(for: grace) == yesterday { return data.streakLength }
        return 0
    }
}

struct ComplicationProvider: TimelineProvider {
    func placeholder(in context: Context) -> ComplicationEntry {
        ComplicationEntry(date: .now, data: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (ComplicationEntry) -> Void) {
        completion(ComplicationEntry(date: .now, data: context.isPreview ? .sample : ComplicationData.load() ?? .sample))
    }

    /// One entry now and one at every coming midnight – the mysteries and the streak change then
    func getTimeline(in context: Context, completion: @escaping (Timeline<ComplicationEntry>) -> Void) {
        let data = ComplicationData.load()
        let calendar = Calendar.current
        var entries = [ComplicationEntry(date: .now, data: data)]
        let today = calendar.startOfDay(for: .now)
        for offset in 1...7 {
            if let midnight = calendar.date(byAdding: .day, value: offset, to: today) {
                entries.append(ComplicationEntry(date: midnight, data: data))
            }
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

// MARK: - The complication

struct PrayWatchWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ComplicationEntry

    var body: some View {
        switch family {
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                if let day = entry.day {
                    Label(day.name, systemImage: day.symbol)
                        .font(.headline)
                        .lineLimit(2)
                        .widgetAccentable()
                }
                Label("\(entry.data?.streakTitle ?? ""): \(entry.streak)", systemImage: "flame.fill")
                    .font(.caption)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .accessoryInline:
            if let day = entry.day {
                Label("\(entry.streak) · \(day.name)", systemImage: "flame.fill")
            } else {
                Label("\(entry.streak)", systemImage: "flame.fill")
            }
        case .accessoryCorner:
            Image(systemName: "flame.fill")
                .font(.title3)
                .widgetLabel("\(entry.data?.streakTitle ?? ""): \(entry.streak)")
                .widgetAccentable()
        default:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Image(systemName: entry.day?.symbol ?? "flame.fill")
                        .font(.caption)
                        .widgetAccentable()
                    Text("\(entry.streak)")
                        .font(.system(.title3, design: .rounded, weight: .bold).monospacedDigit())
                }
            }
            .accessibilityLabel("\(entry.data?.streakTitle ?? ""): \(entry.streak)")
        }
    }
}

struct PrayWatchWidget: Widget {
    let kind = "PrayWatchWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ComplicationProvider()) { entry in
            PrayWatchWidgetEntryView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Pray")
        .description("The mysteries of the day and your prayer streak.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}
