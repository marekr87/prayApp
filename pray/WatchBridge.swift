import Foundation
import WatchConnectivity

// MARK: - Data for the watch

/// What the Apple Watch needs to count a rosary: the mysteries of the coming days (in the language
/// of the rosary) and a few words of its interface (in the app language).
/// Must stay identical to the definition in PrayWatch Watch App/WatchSnapshot.swift.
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

// MARK: - Connection to the watch

/// Sends the watch what it shows and records the rosaries prayed on the watch in the history.
@MainActor
final class WatchBridge: NSObject, WCSessionDelegate {
    static let shared = WatchBridge()

    nonisolated static let snapshotKey = "snapshot"
    /// A rosary finished on the watch: the MysterySet rawValue, when it was started and finished
    nonisolated static let finishedSetKey = "finishedSet"
    nonisolated static let startedKey = "started"
    nonisolated static let finishedKey = "finished"

    private weak var app: AppState?
    private var lastSent: Data?

    func start(app: AppState) {
        self.app = app
        guard WCSession.isSupported(), !AppDefaults.isUITesting else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    static func snapshot(loc: Localizer, now: Date = .now, calendar: Calendar = .current) -> WatchSnapshot {
        let today = calendar.startOfDay(for: now)
        let days = (0..<8).compactMap { offset -> WatchSnapshot.Day? in
            guard let date = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            return WatchSnapshot.Day(date: date, mysterySet: MysterySet.forToday(date).rawValue)
        }
        let parts = MysterySet.allCases.map { set in
            WatchSnapshot.MysteryPart(id: set.rawValue, title: loc.string(set.titleKey, for: .rosary),
                                      mysteries: (1...5).map { loc.string(set.mysteryKey($0), for: .rosary) })
        }
        return WatchSnapshot(days: days, parts: parts, rosaryTitle: loc.title("text_rosary"),
                             dayMysteriesTitle: loc.title("text_day_mysteries"),
                             finishedTitle: loc.string("ui_completed"), startAgain: loc.string("ui_reset"))
    }

    /// Sends new texts to the watch (only when they changed); the watch gets the latest even if it is away now
    func update(loc: Localizer) {
        let session = WCSession.default
        guard WCSession.isSupported(), session.activationState == .activated, session.isPaired, session.isWatchAppInstalled,
              let data = try? JSONEncoder().encode(Self.snapshot(loc: loc)), data != lastSent else { return }
        try? session.updateApplicationContext([Self.snapshotKey: data])
        lastSent = data
    }

    // MARK: WCSessionDelegate

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {}

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        // A new watch was paired – connect to it
        session.activate()
    }

    /// A rosary prayed on the watch – into the history, as if prayed in the app
    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard let raw = userInfo[Self.finishedSetKey] as? String, let set = MysterySet(rawValue: raw),
              let finished = userInfo[Self.finishedKey] as? Date else { return }
        let started = userInfo[Self.startedKey] as? Date
        Task { @MainActor in
            self.app?.finishRosaryFromWatch(set, startedAt: started, finishedAt: finished)
        }
    }
}
