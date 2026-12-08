import Foundation
import WidgetKit

// MARK: - Data for the Today widget

/// What the Today widget shows, already in the app language. The widget has no access to the
/// app's texts and history, so the app writes this into the shared App Group after every change.
/// Must stay identical to the definition in PrayWidget/TodayWidget.swift.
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
}

enum TodayWidgetData {
    static let appGroup = "group.marekr.pray"
    static let key = "todaySnapshot"
    static let kind = "TodayWidget"
    /// How many days ahead the widget knows the mysteries
    static let daysAhead = 8

    /// Builds the data from the current state of the app
    @MainActor
    static func snapshot(app: AppState, loc: Localizer, now: Date = .now, calendar: Calendar = .current) -> TodaySnapshot {
        let today = calendar.startOfDay(for: now)
        let days = (0..<daysAhead).compactMap { offset -> TodaySnapshot.Day? in
            guard let date = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            let set = MysterySet.forToday(date)
            // In the app language, like the rest of the widget and the home screen of the app
            return TodaySnapshot.Day(date: date, mysterySet: set.rawValue, mysteries: loc.string(set.titleKey))
        }
        let run = app.latestRun
        let novena = app.pompeian
        let started = novena.day > 1 || !novena.done.isEmpty
        return TodaySnapshot(
            days: days,
            dayMysteriesTitle: loc.title("text_day_mysteries"),
            streakTitle: loc.string("ui_streak"),
            streakLastDay: run?.lastDay,
            streakLength: run?.length ?? 0,
            streakGraceDay: run?.graceDay,
            prayerDaysTitle: loc.string("ui_prayer_days"),
            prayerDays: app.prayerDays,
            pompeianTitle: loc.title("text_pompeian"),
            pompeianDay: started && !novena.isFinished ? novena.day : nil,
            pompeianTotalDays: PompeianProgress.totalDays,
            pompeianPartsDone: novena.done.count,
            pompeianPhase: loc.string(novena.isPetition ? "ui_petition" : "ui_thanksgiving"),
            dayLabel: loc.string("ui_day"),
            widgetName: loc.string("ui_widget_name"),
            widgetDescription: loc.string("ui_widget_description"),
            appearance: style(AppAppearance.storageKey, default: AppAppearance.system.rawValue),
            palette: style(AppPalette.storageKey, default: AppPalette.color.rawValue),
            font: style(AppFont.storageKey, default: AppFont.system.rawValue)
        )
    }

    /// A look setting as stored by the app's @AppStorage (standard defaults)
    private static func style(_ key: String, default value: String) -> String {
        UserDefaults.standard.string(forKey: key) ?? value
    }

    /// Saves the data and refreshes the widget – only when something changed
    @MainActor
    static func update(app: AppState, loc: Localizer) {
        guard !AppDefaults.isUITesting, let defaults = UserDefaults(suiteName: appGroup) else { return }
        let snapshot = snapshot(app: app, loc: loc)
        guard let data = try? JSONEncoder().encode(snapshot), data != defaults.data(forKey: key) else { return }
        defaults.set(data, forKey: key)
        WidgetCenter.shared.reloadTimelines(ofKind: kind)
    }
}

// MARK: - Links from widgets

/// Links like pray://rosary/luminous that widgets open; the app turns them into screens.
enum DeepLink {
    static let scheme = "pray"

    static func rosary(_ set: MysterySet) -> URL { URL(string: "\(scheme)://rosary/\(set.rawValue)")! }
    static let pompeian = URL(string: "\(scheme)://pompeian")!
    static let history = URL(string: "\(scheme)://history")!
    static let angelus = URL(string: "\(scheme)://angelus")!
    static let collection = URL(string: "\(scheme)://collection")!
    static func card(_ id: String) -> URL { URL(string: "\(scheme)://card/\(id)")! }

    /// The screens to show for a link; nil when the link is not ours
    static func routes(for url: URL) -> [Route]? {
        guard url.scheme == scheme else { return nil }
        switch url.host() {
        case "rosary":
            guard let set = MysterySet(rawValue: url.lastPathComponent) else { return [.rosaryMysteries] }
            // Back from the prayer leads to the choice of mysteries
            return [.rosaryMysteries, .rosary(set)]
        case "pompeian": return [.pompeian]
        case "history": return [.history]
        case "angelus": return [.angelus]
        case "collection": return [.collection]
        case "intention": return SharedIntention.text(from: url).map { [.sharedIntention($0)] } ?? [.intentions]
        case "rose": return RoseInvite(url: url).map { [.roseInvite($0)] } ?? [.rose]
        case "card":
            let id = url.lastPathComponent
            guard let card = CardCollection.byId[id] else { return [.collection] }
            // Back from the card leads to its album
            return [.collection, .cards(card.category), .card(id)]
        default: return []
        }
    }
}
