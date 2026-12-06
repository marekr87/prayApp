import AppIntents
import Observation

// MARK: - Opening screens from Siri and Shortcuts

/// Screens an intent asked for; RootView shows them (skipping the title screen) and clears the request.
@MainActor
@Observable
final class IntentNavigation {
    static let shared = IntentNavigation()
    var pending: [Route]?
}

// MARK: - Choice of mysteries

/// The mysteries to pray. The raw values are stored in people's shortcuts – never rename them.
enum RosaryMysteriesOption: String, AppEnum {
    case today, joyful, luminous, sorrowful, glorious

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Mysteries"
    static let caseDisplayRepresentations: [RosaryMysteriesOption: DisplayRepresentation] = [
        .today: DisplayRepresentation(title: "Mysteries of the day", image: .init(systemName: "calendar.badge.clock")),
        .joyful: DisplayRepresentation(title: "Joyful Mysteries", image: .init(systemName: "sun.max.fill")),
        .luminous: DisplayRepresentation(title: "Luminous Mysteries", image: .init(systemName: "sparkles")),
        .sorrowful: DisplayRepresentation(title: "Sorrowful Mysteries", image: .init(systemName: "drop.fill")),
        .glorious: DisplayRepresentation(title: "Glorious Mysteries", image: .init(systemName: "crown.fill")),
    ]

    /// The part of the rosary on a given day
    func mysterySet(on date: Date = .now) -> MysterySet {
        switch self {
        case .today: MysterySet.forToday(date)
        case .joyful: .joyfull
        case .luminous: .luminous
        case .sorrowful: .sorrowful
        case .glorious: .glorious
        }
    }
}

// MARK: - Intents

/// Opens the rosary straight at its first prayer
struct StartRosaryIntent: AppIntent {
    static let title: LocalizedStringResource = "Pray the Rosary"
    static let description = IntentDescription("Opens the rosary with the chosen mysteries – by default the mysteries of the day.")
    static var supportedModes: IntentModes { .foreground }

    @Parameter(title: "Mysteries", default: .today)
    var mysteries: RosaryMysteriesOption

    static var parameterSummary: some ParameterSummary {
        Summary("Pray the Rosary: \(\.$mysteries)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        // Back from the prayer leads to the choice of mysteries, as when opened from the home screen
        IntentNavigation.shared.pending = [.rosaryMysteries, .rosary(mysteries.mysterySet())]
        return .result()
    }
}

struct StartChapletIntent: AppIntent {
    static let title: LocalizedStringResource = "Pray the Chaplet of Divine Mercy"
    static let description = IntentDescription("Opens the Chaplet of Divine Mercy at its first prayer.")
    static var supportedModes: IntentModes { .foreground }

    @MainActor
    func perform() async throws -> some IntentResult {
        IntentNavigation.shared.pending = [.chaplet]
        return .result()
    }
}

struct OpenPompeianNovenaIntent: AppIntent {
    static let title: LocalizedStringResource = "Open the Pompeian Novena"
    static let description = IntentDescription("Opens the Pompeian Novena with today's parts of the rosary.")
    static var supportedModes: IntentModes { .foreground }

    @MainActor
    func perform() async throws -> some IntentResult {
        IntentNavigation.shared.pending = [.pompeian]
        return .result()
    }
}

/// Answers without opening the app – e.g. "Hey Siri, my prayer streak in Pray"
struct PrayerStreakIntent: AppIntent {
    static let title: LocalizedStringResource = "Prayer Streak"
    static let description = IntentDescription("Tells how many days in a row you have prayed.")
    static var supportedModes: IntentModes { .background }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let app = AppState()
        let loc = Localizer()
        let streak = app.streak
        // In the app language, like everything else in the app. Without "days" after the
        // number – no plural forms to get wrong in any language.
        var text = "\(loc.string("ui_streak")): \(streak)."
        if app.isTodayPrayerDay { text += " " + loc.string("ui_prayed_today") }
        return .result(value: streak, dialog: "\(text)")
    }
}

// MARK: - App Shortcuts

/// Ready-made shortcuts: they appear in Spotlight and the Shortcuts app and work with Siri without setup.
/// Every phrase must contain the app name; phrases are localized in AppShortcuts.xcstrings.
struct PrayShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartRosaryIntent(),
            phrases: [
                "Pray the rosary in \(.applicationName)",
                "Start the rosary in \(.applicationName)",
                "Pray the \(\.$mysteries) in \(.applicationName)",
            ],
            shortTitle: "Rosary",
            systemImageName: "circle.hexagongrid.fill"
        )
        AppShortcut(
            intent: StartChapletIntent(),
            phrases: [
                "Pray the chaplet in \(.applicationName)",
                "Pray the Divine Mercy chaplet in \(.applicationName)",
            ],
            shortTitle: "Chaplet",
            systemImageName: "drop.fill"
        )
        AppShortcut(
            intent: OpenPompeianNovenaIntent(),
            phrases: [
                "Open the Pompeian novena in \(.applicationName)",
                "Pray the novena in \(.applicationName)",
            ],
            shortTitle: "Pompeian Novena",
            systemImageName: "calendar"
        )
        AppShortcut(
            intent: PrayerStreakIntent(),
            phrases: [
                "My prayer streak in \(.applicationName)",
                "How many days have I prayed in \(.applicationName)",
            ],
            shortTitle: "Prayer Streak",
            systemImageName: "flame.fill"
        )
    }
}
