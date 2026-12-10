import SwiftUI
import WidgetKit

// MARK: - Data from the app

/// Must stay identical to the definition in pray/TodayWidgetData.swift – the app writes it
/// (already in the app language) into the shared App Group, the widget only reads it.
struct TodaySnapshot: Codable, Equatable {
    struct Day: Codable, Equatable {
        var date: Date
        /// MysterySet rawValue – also used in the link that opens the rosary
        var mysterySet: String
        /// e.g. "Luminous Mysteries"
        var mysteries: String
    }

    /// Today and the next days, so the widget changes the mysteries at midnight by itself
    var days: [Day]
    var dayMysteriesTitle: String
    var streakTitle: String
    /// The latest run of prayer days: it counts while it ends today or yesterday
    var streakLastDay: Date?
    var streakLength: Int
    /// A missed day after the run that is protected – while it is yesterday, the run goes on
    var streakGraceDay: Date? = nil
    var prayerDaysTitle: String
    var prayerDays: Int
    var pompeianTitle: String
    /// Day of the novena; nil when it has not started or is finished
    var pompeianDay: Int?
    var pompeianTotalDays: Int
    var pompeianPartsDone: Int
    var pompeianPhase: String
    var dayLabel: String
    var widgetName: String
    var widgetDescription: String
    /// The look chosen in the app (AppAppearance, AppPalette and AppFont rawValues), so the widget matches it
    var appearance: String = "system"
    var palette: String = "color"
    var font: String = "system"

    static let appGroup = "group.marekr.pray"
    static let key = "todaySnapshot"

    static func load() -> TodaySnapshot? {
        guard let data = UserDefaults(suiteName: appGroup)?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(TodaySnapshot.self, from: data)
    }

    /// Shown in the widget gallery before the app has written its data
    static let sample = TodaySnapshot(
        days: [Day(date: .now, mysterySet: "luminous", mysteries: "Luminous Mysteries")],
        dayMysteriesTitle: "Mysteries of the day", streakTitle: "Streak", streakLastDay: .now, streakLength: 7,
        prayerDaysTitle: "Days of prayer", prayerDays: 40,
        pompeianTitle: "Pompeian Novena", pompeianDay: 12, pompeianTotalDays: 54, pompeianPartsDone: 1,
        pompeianPhase: "petition", dayLabel: "Day", widgetName: "Today's prayer",
        widgetDescription: "The mysteries of the day, your prayer streak and the Pompeian Novena.")
}

// MARK: - Timeline

struct TodayEntry: TimelineEntry {
    let date: Date
    /// nil – the app has not been opened yet
    let snapshot: TodaySnapshot?

    private var calendar: Calendar { .current }

    /// The mysteries for the day of this entry
    var day: TodaySnapshot.Day? {
        snapshot?.days.first { calendar.isDate($0.date, inSameDayAs: date) } ?? snapshot?.days.first
    }

    /// The streak on the day of this entry: the latest run counts while it ends today or yesterday
    var streak: Int {
        guard let snapshot, let last = snapshot.streakLastDay else { return 0 }
        let today = calendar.startOfDay(for: date)
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return 0 }
        let lastDay = calendar.startOfDay(for: last)
        if lastDay == today || lastDay == yesterday { return snapshot.streakLength }
        if let grace = snapshot.streakGraceDay, calendar.startOfDay(for: grace) == yesterday { return snapshot.streakLength }
        return 0
    }

    /// Whether there was a prayer on the day of this entry
    var prayedToday: Bool {
        guard let last = snapshot?.streakLastDay else { return false }
        return calendar.isDate(last, inSameDayAs: date)
    }

    var novenaText: String? {
        guard let snapshot, let day = snapshot.pompeianDay else { return nil }
        return "\(snapshot.dayLabel) \(day) / \(snapshot.pompeianTotalDays)"
    }

    var novenaFraction: Double {
        guard let snapshot, let day = snapshot.pompeianDay else { return 0 }
        let parts = Double(snapshot.pompeianPartsDone) / 3
        return min(1, (Double(day - 1) + parts) / Double(snapshot.pompeianTotalDays))
    }
}

struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry {
        TodayEntry(date: .now, snapshot: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        completion(TodayEntry(date: .now, snapshot: TodaySnapshot.load() ?? .sample))
    }

    /// One entry now and one at every midnight the data covers – the mysteries and the streak
    /// change with the day even when the app is not opened
    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let snapshot = TodaySnapshot.load()
        let calendar = Calendar.current
        var entries = [TodayEntry(date: .now, snapshot: snapshot)]
        let today = calendar.startOfDay(for: .now)
        for offset in 1..<max(2, snapshot?.days.count ?? 2) {
            if let midnight = calendar.date(byAdding: .day, value: offset, to: today) {
                entries.append(TodayEntry(date: midnight, snapshot: snapshot))
            }
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

// MARK: - Widget

struct TodayWidget: Widget {
    let kind = "TodayWidget"

    var body: some WidgetConfiguration {
        let texts = TodaySnapshot.load() ?? .sample
        return StaticConfiguration(kind: kind, provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
        }
        .configurationDisplayName(texts.widgetName)
        .description(texts.widgetDescription)
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline, .accessoryCircular])
    }
}

// MARK: - Views

/// Symbol and color of each part of the rosary – the same as in the app
private enum MysteryStyle {
    static func symbol(_ set: String?) -> String {
        switch set {
        case "joyfull": "sun.max.fill"
        case "sorrowful": "drop.fill"
        case "glorious": "crown.fill"
        default: "sparkles"
        }
    }

    static func tint(_ set: String?) -> Color {
        switch set {
        case "joyfull": Color(red: 0.30, green: 0.62, blue: 0.95)
        case "sorrowful": Color(red: 0.80, green: 0.25, blue: 0.35)
        case "glorious": Color(red: 0.62, green: 0.45, blue: 0.92)
        default: Color(red: 0.95, green: 0.74, blue: 0.30)
        }
    }
}

private enum Links {
    static func rosary(_ set: String?) -> URL { URL(string: "pray://rosary/\(set ?? "")")! }
    static let pompeian = URL(string: "pray://pompeian")!
    static let history = URL(string: "pray://history")!
}

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: TodayEntry

    var body: some View {
        content
            .modifier(WidgetLook(look: look, filtersColors: usesAppColors))
            .containerBackground(for: .widget) {
                background.modifier(WidgetLook(look: look, filtersColors: usesAppColors))
            }
            .widgetURL(Links.rosary(entry.day?.mysterySet))
            // Light or dark as chosen in the app; the Lock Screen and the glass looks keep the system's
            .environment(\.colorScheme, usesAppColors ? look.scheme : systemScheme)
    }

    private var isHomeScreen: Bool { family == .systemSmall || family == .systemMedium }

    /// The app's colors only in full color. With the clear or tinted Home Screen (Liquid Glass) the system
    /// draws the widget as glass in its own color, with the transparency the person sets.
    private var usesAppColors: Bool { isHomeScreen && renderingMode == .fullColor }

    private var look: WidgetLook.Look {
        let snapshot = entry.snapshot
        let scheme: ColorScheme = switch snapshot?.appearance {
        case "light": .light
        case "dark": .dark
        default: systemScheme
        }
        return WidgetLook.Look(scheme: scheme, palette: snapshot?.palette ?? "color", font: snapshot?.font ?? "system")
    }

    @ViewBuilder
    private var content: some View {
        if entry.snapshot == nil {
            // The app has not written its data yet
            Image(systemName: "cross.fill")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
        } else {
            switch family {
            case .systemMedium: medium
            case .accessoryRectangular: rectangular
            case .accessoryInline: inline
            case .accessoryCircular: circular
            default: small
            }
        }
    }

    private var tint: Color { MysteryStyle.tint(entry.day?.mysterySet) }

    /// Like the screens of the app: a light or dark base with a glow of the color of the mysteries
    @ViewBuilder
    private var background: some View {
        if isHomeScreen {
            ZStack {
                look.scheme == .dark ? Color(white: 0.09) : Color(white: 0.98)
                LinearGradient(colors: [tint.opacity(look.scheme == .dark ? 0.45 : 0.30), tint.opacity(0.06)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        } else {
            Color.clear
        }
    }

    // MARK: Home Screen

    private var mysteries: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: MysteryStyle.symbol(entry.day?.mysterySet))
                .font(.title2)
                .foregroundStyle(tint)
                .widgetAccentable()
            Spacer(minLength: 0)
            Text(entry.snapshot?.dayMysteriesTitle ?? "")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(entry.day?.mysteries ?? "")
                .font(.headline)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
    }

    private var streakLabel: some View {
        Label("\(entry.streak)", systemImage: "flame.fill")
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .foregroundStyle(entry.prayedToday ? Color.orange : Color.secondary)
            // A prayer day today stands out in the glass looks too
            .widgetAccentable(entry.prayedToday)
            .accessibilityLabel("\(entry.snapshot?.streakTitle ?? ""): \(entry.streak)")
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 8) {
            mysteries
            streakLabel
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var medium: some View {
        HStack(alignment: .top, spacing: 16) {
            mysteries
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 12) {
                Link(destination: Links.history) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.snapshot?.streakTitle ?? "")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        streakLabel
                    }
                }
                if let novena = entry.novenaText, let snapshot = entry.snapshot {
                    novenaLink(novena, snapshot)
                } else if let snapshot = entry.snapshot {
                    // Without a novena in progress: all days of prayer, like in the history
                    Link(destination: Links.history) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(snapshot.prayerDaysTitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Label("\(snapshot.prayerDays)", systemImage: "calendar")
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    private func novenaLink(_ novena: String, _ snapshot: TodaySnapshot) -> some View {
        Link(destination: Links.pompeian) {
            VStack(alignment: .leading, spacing: 4) {
                Text(snapshot.pompeianTitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(novena)
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                ProgressView(value: entry.novenaFraction)
                    .tint(Color(red: 0.88, green: 0.45, blue: 0.64))
            }
        }
    }

    // MARK: Lock Screen

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(entry.snapshot?.dayMysteriesTitle ?? "")
                .font(.caption2)
                .foregroundStyle(.secondary)
            Label(entry.day?.mysteries ?? "", systemImage: MysteryStyle.symbol(entry.day?.mysterySet))
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .widgetAccentable()
            HStack(spacing: 6) {
                Label("\(entry.streak)", systemImage: "flame.fill")
                if let novena = entry.novenaText {
                    Text("· \(novena)")
                }
            }
            .font(.caption.monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var inline: some View {
        Label(entry.day?.mysteries ?? "", systemImage: MysteryStyle.symbol(entry.day?.mysterySet))
    }

    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Image(systemName: "flame.fill")
                    .font(.caption)
                    .widgetAccentable()
                Text("\(entry.streak)")
                    .font(.title3.weight(.semibold).monospacedDigit())
            }
        }
        .accessibilityLabel("\(entry.snapshot?.streakTitle ?? ""): \(entry.streak)")
    }
}

// MARK: - The look of the app

/// The app's font and its grayscale or sand palette, applied like AppStyle in the app
/// (the numbers are the same as in pray/Appearance.swift).
struct WidgetLook: ViewModifier {
    struct Look {
        var scheme: ColorScheme
        var palette: String
        var font: String
    }

    let look: Look
    /// Only on the Home Screen – the Lock Screen draws widgets in its own colors
    let filtersColors: Bool

    func body(content: Content) -> some View {
        content
            .fontDesign(fontDesign)
            .fontWidth(fontWidth)
            .grayscale(removesColor ? 1 : 0)
            .brightness(isSand && look.scheme == .dark ? 0.1 : 0)
            .contrast(isSand && look.scheme == .dark ? 1.3 : 1)
            .overlay {
                // Only where something is drawn – over the whole frame it would show as a lighter box
                if let lift = shadowLift {
                    lift.blendMode(.screen)
                        .mask { content.fontDesign(fontDesign).fontWidth(fontWidth) }
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .colorMultiply(highlight)
    }

    private var removesColor: Bool { filtersColors && look.palette != "color" }
    private var isSand: Bool { filtersColors && look.palette == "sand" }

    /// Sand maps the grays from a brown shadow to a sand highlight
    private var duotone: (shadow: (Double, Double, Double), highlight: (Double, Double, Double))? {
        guard isSand else { return nil }
        return look.scheme == .dark
            ? ((0.13, 0.085, 0.05), (1.0, 0.975, 0.92))
            : ((0.26, 0.16, 0.08), (1.0, 0.94, 0.82))
    }

    private var highlight: Color {
        guard let h = duotone?.highlight else { return .white }
        return Color(red: h.0, green: h.1, blue: h.2)
    }

    private var shadowLift: Color? {
        guard let tone = duotone else { return nil }
        return Color(red: tone.shadow.0 / tone.highlight.0, green: tone.shadow.1 / tone.highlight.1,
                     blue: tone.shadow.2 / tone.highlight.2)
    }

    private var fontDesign: Font.Design? {
        switch look.font {
        case "serif": .serif
        case "rounded": .rounded
        case "monospaced": .monospaced
        default: nil
        }
    }

    private var fontWidth: Font.Width? {
        switch look.font {
        case "condensed": .condensed
        case "expanded": .expanded
        default: nil
        }
    }
}

#Preview(as: .systemMedium) {
    TodayWidget()
} timeline: {
    TodayEntry(date: .now, snapshot: .sample)
}
