import ActivityKit
import AppIntents

// Must stay identical to the definitions in pray/LiveActivity.swift –
// ActivityKit and App Intents match these types by name between the app and the extension.

/// Lock Screen prayer progress. By default only names are shown; the text of the
/// current prayer appears only after the user taps the text button.
struct PrayerActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// Current step name, e.g. "Hail Mary"
        var stepTitle: String
        /// Section name, e.g. "3. The Nativity" or "Beginning"
        var section: String
        /// Bead counter for repeated prayers, e.g. "4/10"
        var beadLabel: String?
        var beadTotal: Int?
        var beadFilled: Int
        var index: Int
        var count: Int
        var isLast: Bool
        /// Whether the user asked to see the prayer text on the Lock Screen
        var showsText: Bool = false
        /// Text of the current prayer – only filled in when `showsText` is on.
        /// Long prayers are split into parts for the Lock Screen; this is the current part.
        var stepText: String?
        /// Which part of the text is shown (0-based) and how many there are.
        /// Parts exist only on the Lock Screen – in the app the step stays one step.
        var textPart: Int = 0
        var textPartCount: Int = 1
    }

    var sessionId: String
    /// e.g. "Rosary · Joyful Mysteries"
    var prayerTitle: String
    var symbol: String
    var tintRed: Double
    var tintGreen: Double
    var tintBlue: Double
    /// Localized labels – the extension has no access to the app's translations
    var backLabel: String
    var nextLabel: String
    var finishHint: String
    var showTextLabel: String
    var hideTextLabel: String
}

// LiveActivityIntent always runs in the app process, so these copies only let the
// extension create the buttons; the real work happens in the app's perform().

struct PreviousPrayerStepIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Previous prayer step"
    static let isDiscoverable = false

    init() {}

    func perform() async throws -> some IntentResult { .result() }
}

struct NextPrayerStepIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Next prayer step"
    static let isDiscoverable = false

    init() {}

    func perform() async throws -> some IntentResult { .result() }
}

struct TogglePrayerTextIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Show or hide prayer text"
    static let isDiscoverable = false

    init() {}

    func perform() async throws -> some IntentResult { .result() }
}
