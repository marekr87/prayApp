import ActivityKit
import AppIntents
import SwiftUI
import UIKit

// MARK: - Shared with the widget extension
// PrayerActivityAttributes and both intents must stay identical to the copies in
// PrayWidget/PrayerActivityShared.swift – ActivityKit and App Intents match them by type name.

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

/// Goes back one step from the Lock Screen. Runs in the app process (LiveActivityIntent).
struct PreviousPrayerStepIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Previous prayer step"
    static let isDiscoverable = false

    init() {}

    func perform() async throws -> some IntentResult {
        await PrayerLiveActivity.move(by: -1)
        return .result()
    }
}

/// Goes forward one step from the Lock Screen. Runs in the app process (LiveActivityIntent).
struct NextPrayerStepIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Next prayer step"
    static let isDiscoverable = false

    init() {}

    func perform() async throws -> some IntentResult {
        await PrayerLiveActivity.move(by: 1)
        return .result()
    }
}

/// Shows or hides the prayer text on the Lock Screen. Runs in the app process (LiveActivityIntent).
struct TogglePrayerTextIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Show or hide prayer text"
    static let isDiscoverable = false

    init() {}

    func perform() async throws -> some IntentResult {
        await PrayerLiveActivity.toggleText()
        return .result()
    }
}

// MARK: - App side

extension Notification.Name {
    /// Posted after a Lock Screen button moved a prayer; `object` is the session id
    static let prayerLiveActivityMoved = Notification.Name("prayerLiveActivityMoved")
}

extension Sessions {
    /// Rebuilds a prayer session from its identifier (as stored in the log and in progress keys)
    @MainActor
    static func session(forId id: String, chapletLanguage: AppLanguage?, loc: Localizer? = nil) -> PrayerSession? {
        if id == "chaplet" { return chaplet(for: chapletLanguage) }
        if id == "angelus" || id == "regina", let loc { return angelus(loc: loc) }
        if SessionInfo.isRose(id) {
            return RoseMembership.loadAll().first { $0.sessionId == id }.map { rose(for: $0) }
        }
        guard let set = SessionInfo.mysterySet(for: id) else { return nil }
        if id.hasPrefix("rosary.") { return rosary(set) }
        if id.hasPrefix(RosaryAdditions.idPrefix) { return rosaryWithAdditions(set) }
        if id.hasPrefix("pompeian.") { return pompeianPart(set) }
        return nil
    }
}

extension Localizer {
    /// Section title used in the step list and on the Lock Screen
    func sectionTitle(_ kind: StepSection.Kind, in session: PrayerSession) -> String {
        switch kind {
        case .intro:
            return string("ui_intro")
        case .decade(let decade):
            if let set = session.mysterySet {
                return "\(decade). \(string(set.mysteryKey(decade), for: session.domain))"
            }
            return string("ui_decade").replacingOccurrences(of: "%d", with: "\(decade)")
        case .ending:
            return string("ui_ending")
        }
    }

    /// Lock Screen content for a step of a prayer
    func liveActivityState(for session: PrayerSession, index: Int, showsText: Bool = false,
                           textPart: Int = 0) -> PrayerActivityAttributes.ContentState {
        let index = min(max(index, 0), session.steps.count - 1)
        let step = session.steps[index]
        let parts = showsText ? PrayerTextParts.split(stepBody(step, in: session)) : []
        let part = min(max(textPart, 0), max(parts.count - 1, 0))
        let section = session.sections.first { $0.steps.contains { $0.id == step.id } }?.kind ?? .intro
        return .init(
            stepTitle: string(step.titleKey, for: session.domain),
            section: sectionTitle(section, in: session),
            beadLabel: session.beadLabel(for: step),
            beadTotal: step.beadTotal,
            beadFilled: step.beadFilled,
            index: index,
            count: session.steps.count,
            isLast: index == session.steps.count - 1,
            showsText: showsText,
            stepText: parts.isEmpty ? nil : parts[part],
            textPart: part,
            textPartCount: max(parts.count, 1)
        )
    }

    func liveActivityAttributes(for session: PrayerSession) -> PrayerActivityAttributes {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        UIColor(session.tint).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        var title = self.title(session.titleKey)
        if let set = session.mysterySet { title += " · \(string(set.titleKey))" }
        return .init(
            sessionId: session.id, prayerTitle: title, symbol: session.symbol,
            tintRed: Double(red), tintGreen: Double(green), tintBlue: Double(blue),
            backLabel: string("ui_back"), nextLabel: string("ui_next"), finishHint: string("ui_finish_in_app"),
            showTextLabel: string("ui_show_text"), hideTextLabel: string("ui_hide_text")
        )
    }
}

/// Splits long prayer texts into parts that fit the Lock Screen in a readable font.
enum PrayerTextParts {
    /// About five lines at 13 pt on the narrowest screen
    static let maxLength = 240

    /// Parts of similar length, broken after a sentence or a clause where possible, never inside a word.
    static func split(_ text: String, maxLength: Int = maxLength) -> [String] {
        guard text.count > maxLength else { return [text] }
        let count = Int((Double(text.count) / Double(maxLength)).rounded(.up))
        let target = text.count / count

        var parts: [String] = []
        var current = ""
        for word in text.split(separator: " ") {
            // The next word would not fit – break before it
            if !current.isEmpty, current.count + 1 + word.count > maxLength {
                parts.append(current)
                current = ""
            }
            current += current.isEmpty ? String(word) : " " + word

            // Prefer breaking after a sentence near the target length, or after a clause once it is reached
            let endsSentence = word.last.map { ".!?;:".contains($0) } ?? false
            let endsClause = word.last == ","
            if parts.count < count - 1,
               (endsSentence && current.count >= target * 3 / 4) || (endsClause && current.count >= target) {
                parts.append(current)
                current = ""
            }
        }
        if !current.isEmpty { parts.append(current) }
        return parts
    }
}

/// Starts, updates and ends the Lock Screen prayer activity.
/// Off by default – the user has to turn it on in settings.
@MainActor
enum PrayerLiveActivity {
    static let enabledKey = "lockScreenActivity"
    /// Whether the Lock Screen shows the prayer text (reset to hidden for every new prayer)
    static let showsTextKey = "lockScreenShowsText"
    /// Text part shown on the Lock Screen and the step it belongs to
    private static let textPartKey = "lockScreenTextPart"
    private static let textPartStepKey = "lockScreenTextPartStep"

    /// Session currently open on screen (nil when no prayer is open)
    private(set) static var visibleSessionId: String?

    static var isEnabled: Bool { AppDefaults.store.bool(forKey: enabledKey) }
    static var isAllowedBySystem: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }
    static var showsText: Bool { AppDefaults.store.bool(forKey: showsTextKey) }

    /// The remembered text part, if it belongs to this step (a different step starts at its first part)
    static func textPart(at index: Int) -> Int {
        let defaults = AppDefaults.store
        return defaults.integer(forKey: textPartStepKey) == index ? defaults.integer(forKey: textPartKey) : 0
    }

    private static func saveTextPart(_ part: Int, at index: Int) {
        AppDefaults.store.set(part, forKey: textPartKey)
        AppDefaults.store.set(index, forKey: textPartStepKey)
    }

    private static var current: Activity<PrayerActivityAttributes>? {
        Activity<PrayerActivityAttributes>.activities.first
    }

    /// Called when a prayer screen appears
    static func start(session: PrayerSession, index: Int, loc: Localizer) {
        visibleSessionId = session.id
        guard isEnabled, isAllowedBySystem else { return }
        if let activity = current, activity.attributes.sessionId == session.id {
            let state = loc.liveActivityState(for: session, index: index, showsText: showsText,
                                              textPart: textPart(at: index))
            Task { await activity.update(ActivityContent(state: state, staleDate: nil)) }
            return
        }
        endAll()
        // A new prayer starts discreetly, with the text hidden
        AppDefaults.store.set(false, forKey: showsTextKey)
        saveTextPart(0, at: index)
        let state = loc.liveActivityState(for: session, index: index)
        _ = try? Activity.request(attributes: loc.liveActivityAttributes(for: session),
                                  content: ActivityContent(state: state, staleDate: nil))
    }

    /// Called whenever the step changes in the app
    static func update(session: PrayerSession, index: Int, loc: Localizer) {
        guard let activity = current, activity.attributes.sessionId == session.id else { return }
        let state = loc.liveActivityState(for: session, index: index, showsText: showsText,
                                          textPart: textPart(at: index))
        Task { await activity.update(ActivityContent(state: state, staleDate: nil)) }
    }

    /// Called when the prayer screen closes (finished or left)
    static func prayerClosed(sessionId: String) {
        if visibleSessionId == sessionId { visibleSessionId = nil }
        endAll()
    }

    /// Removes leftover activities, e.g. after the app was relaunched without an open prayer
    static func endIfNoPrayerOpen() {
        if visibleSessionId == nil { endAll() }
    }

    static func endAll() {
        for activity in Activity<PrayerActivityAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }

    /// Lock Screen button: moves the prayer by one step and saves the progress
    static func move(by delta: Int) async {
        guard let activity = current else { return }
        let id = activity.attributes.sessionId
        let loc = Localizer()
        guard let session = Sessions.session(forId: id, chapletLanguage: loc.language(for: .chaplet), loc: loc) else { return }
        let old = min(max(SessionProgress.index(id), 0), session.steps.count - 1)

        // With the text shown, the buttons first go through the parts of a long prayer.
        // The app's progress does not change – for the app it is still one step.
        if showsText {
            let state = loc.liveActivityState(for: session, index: old, showsText: true, textPart: textPart(at: old))
            let part = state.textPart + delta
            if (0..<state.textPartCount).contains(part) {
                saveTextPart(part, at: old)
                await activity.update(ActivityContent(
                    state: loc.liveActivityState(for: session, index: old, showsText: true, textPart: part),
                    staleDate: nil))
                return
            }
        }

        let new = min(max(old + delta, 0), session.steps.count - 1)
        guard new != old else { return }
        SessionProgress.save(id, new)
        saveTextPart(0, at: new)
        await activity.update(ActivityContent(state: loc.liveActivityState(for: session, index: new, showsText: showsText),
                                              staleDate: nil))
        NotificationCenter.default.post(name: .prayerLiveActivityMoved, object: id)
    }

    /// Lock Screen button: shows or hides the text of the current prayer
    static func toggleText() async {
        guard let activity = current else { return }
        let id = activity.attributes.sessionId
        let loc = Localizer()
        guard let session = Sessions.session(forId: id, chapletLanguage: loc.language(for: .chaplet), loc: loc) else { return }
        let shows = !showsText
        let index = SessionProgress.index(id)
        AppDefaults.store.set(shows, forKey: showsTextKey)
        saveTextPart(0, at: index)
        let state = loc.liveActivityState(for: session, index: index, showsText: shows)
        await activity.update(ActivityContent(state: state, staleDate: nil))
    }
}
