import Foundation
import SwiftUI
import UIKit
import WatchConnectivity

// MARK: - Data for the watch

/// Everything the Apple Watch shows: the same prayers as the phone, step by step, with their texts
/// already in the languages chosen on the phone. The watch only draws them.
/// Must stay identical to the definition in PrayWatch Watch App/WatchSnapshot.swift.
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

// MARK: - Building the data

extension WatchSnapshot {
    /// The prayers of the phone for the watch: the same sessions the phone shows, in its languages
    @MainActor
    static func make(loc: Localizer, app: AppState, now: Date = .now, calendar: Calendar = .current) -> WatchSnapshot {
        var builder = Builder(loc: loc)
        let today = calendar.startOfDay(for: now)
        let days = (0..<8).compactMap { offset -> Day? in
            guard let date = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            return Day(date: date, mysterySet: MysterySet.forToday(date).rawValue)
        }
        var sections: [Section] = []

        // The same cards as on the home screen
        let rosaries = MysterySet.allCases.map { builder.add(Sessions.rosary($0)) }
        sections.append(Section(id: "rosary", title: loc.title("text_rosary"),
                                subtitle: "\(loc.title("text_day_mysteries")): \(loc.string(MysterySet.forToday(now).titleKey))",
                                symbol: "circle.hexagongrid.fill", tint: rgb(MysterySet.forToday(now).tint),
                                prayers: rosaries, done: []))

        let additions = MysterySet.allCases.map { builder.add(Sessions.rosaryWithAdditions($0)) }
        sections.append(Section(id: "additions", title: loc.title("text_rosary_additions"),
                                subtitle: "\(loc.title("text_day_mysteries")): \(loc.string(MysterySet.forToday(now).titleKey))",
                                symbol: RosaryAdditions.symbol, tint: rgb(RosaryAdditions.tint),
                                prayers: additions, done: []))

        let chaplet = builder.add(Sessions.chaplet(for: loc.language(for: .chaplet)))
        sections.append(Section(id: "chaplet", title: loc.title("text_chaplet"), subtitle: nil, symbol: "drop.fill",
                                tint: rgb(SessionInfo.chapletTint), prayers: [chaplet], done: []))

        let novena = app.pompeian
        if !novena.isFinished {
            let parts = MysterySet.pompeianParts.map { builder.add(Sessions.pompeianPart($0)) }
            let phase = loc.string(novena.isPetition ? "ui_petition" : "ui_thanksgiving")
            sections.append(Section(id: "pompeian", title: loc.title("text_pompeian"),
                                    subtitle: "\(loc.string("ui_day")) \(novena.displayDay) / \(PompeianProgress.totalDays) · \(phase)",
                                    symbol: "calendar", tint: rgb(HomeView.pompeianTint), prayers: parts,
                                    done: novena.done.map { "pompeian.\($0)" }))
        }

        if !app.roses.isEmpty {
            let roses = app.roses.map { rose in
                builder.add(Sessions.rose(for: rose, at: now), title: loc.roseName(rose, in: app.roses),
                            subtitle: loc.roseMysteryFullTitle(rose.mystery(at: now)))
            }
            sections.append(Section(id: "rose", title: loc.title("text_rose"),
                                    subtitle: app.roses.count == 1 ? loc.roseMysteryFullTitle(app.roses[0].mystery(at: now)) : nil,
                                    symbol: Sessions.roseSymbol, tint: rgb(Sessions.roseTint), prayers: roses, done: []))
        }

        let angelus = builder.add(Sessions.angelus(loc: loc, date: now))
        sections.append(Section(id: "angelus", title: loc.title(Liturgy.isEasterSeason(now) ? "text_regina_caeli" : "ui_angelus_reminder"),
                                subtitle: nil, symbol: "bell.fill", tint: rgb(Sessions.angelusTint),
                                prayers: [angelus], done: []))

        let words = [
            "dayMysteries": loc.title("text_day_mysteries"),
            "finished": loc.string("ui_completed"),
            "finish": loc.string("ui_finish"),
            "back": loc.string("ui_back"),
            "next": loc.string("ui_next"),
            "done": loc.string("ui_done"),
            "streak": loc.string("ui_streak"),
        ]
        let defaults = UserDefaults.standard
        let run = app.latestRun
        return WatchSnapshot(days: days, sections: sections, prayers: builder.prayers, texts: builder.texts, words: words,
                             textScale: defaults.object(forKey: AccessibilityKeys.textScale) as? Double,
                             boldText: defaults.bool(forKey: AccessibilityKeys.boldText),
                             streakLastDay: run?.lastDay, streakLength: run?.length, streakGraceDay: run?.graceDay,
                             mysteryNames: Dictionary(uniqueKeysWithValues: MysterySet.allCases.map { ($0.rawValue, loc.string($0.titleKey)) }),
                             mysterySymbols: Dictionary(uniqueKeysWithValues: MysterySet.allCases.map { ($0.rawValue, $0.symbol) }))
    }

    /// Red, green and blue of a color
    static func rgb(_ color: Color) -> [Double] {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        return [Double(r), Double(g), Double(b)]
    }

    /// Turns sessions into prayers for the watch, each text kept once
    @MainActor
    private struct Builder {
        let loc: Localizer
        var prayers: [Prayer] = []
        var texts: [String] = []
        private var textIndex: [String: Int] = [:]

        init(loc: Localizer) { self.loc = loc }

        private mutating func text(_ value: String) -> Int {
            if let index = textIndex[value] { return index }
            texts.append(value)
            textIndex[value] = texts.count - 1
            return texts.count - 1
        }

        /// Adds a session and returns its id
        mutating func add(_ session: PrayerSession, title: String? = nil, subtitle: String? = nil) -> String {
            func content(_ key: String) -> String { loc.string(key, for: session.domain) }
            let steps = session.steps.map { step -> Step in
                // The same words as the phone's header and card
                var heading: String?
                var fruit: String?
                if let decade = step.decade {
                    if let set = session.mysterySet {
                        heading = "\(decade). \(content(set.mysteryKey(decade)))"
                        if step.isAnnouncement { fruit = "\(content("ui_fruit")): \(content(set.fruitKey(decade)))" }
                    } else {
                        heading = "\(decade) / 5"
                    }
                }
                var badge: String?
                if step.isOptional { badge = loc.string("ui_optional") }
                if step.isAnnouncement, let decade = step.decade, session.mysterySet != nil, !SessionInfo.isRose(session.id) {
                    badge = "\(decade) / 5"
                }
                // The rosary with additions: for faith, hope and love at the beginning
                if let key = step.additionKey, RosaryAdditions.isIntro(key) {
                    badge = loc.string("ui_additions_intro_\(step.beadFilled)")
                }
                return Step(title: content(step.titleKey), text: text(loc.stepBody(step, in: session)), heading: heading,
                            badge: badge, fruit: fruit, beadTotal: step.beadTotal, beadFilled: step.beadFilled,
                            isAnnouncement: step.isAnnouncement)
            }
            prayers.append(Prayer(id: session.id, title: title ?? loc.title(session.titleKey),
                                  subtitle: subtitle ?? session.mysterySet.map { content($0.titleKey) },
                                  symbol: session.symbol, tint: WatchSnapshot.rgb(session.tint), steps: steps))
            return session.id
        }
    }
}

// MARK: - Connection to the watch

/// Sends the watch the prayers and records the prayers finished on the watch in the history.
@MainActor
final class WatchBridge: NSObject, WCSessionDelegate {
    static let shared = WatchBridge()

    /// The snapshot, compressed (the texts repeat a lot)
    nonisolated static let snapshotKey = "prayers"
    /// A prayer finished on the watch: its id, when it was started and finished
    nonisolated static let finishedSessionKey = "finishedSession"
    nonisolated static let startedKey = "started"
    nonisolated static let finishedKey = "finished"

    private weak var app: AppState?
    private weak var loc: Localizer?
    private var lastSent: Data?

    func start(app: AppState) {
        self.app = app
        guard WCSession.isSupported(), !AppDefaults.isUITesting else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    static func encode(_ snapshot: WatchSnapshot) -> Data? {
        guard let json = try? JSONEncoder().encode(snapshot) else { return nil }
        return try? (json as NSData).compressed(using: .lzfse) as Data
    }

    /// Sends new prayers to the watch (only when they changed); the watch gets the latest even if it is away now
    func update(loc: Localizer) {
        self.loc = loc
        let session = WCSession.default
        guard WCSession.isSupported(), session.activationState == .activated, session.isPaired, session.isWatchAppInstalled,
              let app, let data = Self.encode(WatchSnapshot.make(loc: loc, app: app)), data != lastSent else { return }
        try? session.updateApplicationContext([Self.snapshotKey: data])
        lastSent = data
    }

    // MARK: WCSessionDelegate

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        Task { @MainActor in if let loc = self.loc { self.update(loc: loc) } }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        // A new watch was paired – connect to it
        session.activate()
    }

    /// A prayer finished on the watch, sent at once while the phone was near
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        self.session(session, didReceiveUserInfo: message)
    }

    /// A prayer finished on the watch – into the history, as if prayed in the app
    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard let id = userInfo[Self.finishedSessionKey] as? String,
              let finished = userInfo[Self.finishedKey] as? Date else { return }
        let started = userInfo[Self.startedKey] as? Date
        Task { @MainActor in
            self.app?.finishFromWatch(id, startedAt: started, finishedAt: finished)
            // The novena day or a rose may have changed – the watch gets the new state
            if let loc = self.loc { self.update(loc: loc) }
        }
    }
}
