import Foundation
import Observation
import WatchKit

/// Counting the Hail Marys of a rosary: five decades of ten beads. The place is kept,
/// so the rosary can be continued after leaving the app.
@MainActor
@Observable
final class RosaryCounter {
    static let decades = 5
    static let beadsPerDecade = 10
    static let total = decades * beadsPerDecade

    private static let key = "rosaryCounter"

    private struct Saved: Codable {
        var set: String
        var count: Int
        var started: Date?
    }

    /// MysterySet rawValue of the rosary being prayed; nil – choosing
    private(set) var set: String?
    /// Beads prayed so far (0…50)
    private(set) var count = 0
    private(set) var started: Date?

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode(Saved.self, from: data) {
            set = saved.set
            count = saved.count
            started = saved.started
        }
    }

    var isFinished: Bool { count >= Self.total }
    /// 1…5
    var decade: Int { min(count / Self.beadsPerDecade + 1, Self.decades) }
    /// 0…10 within the current decade
    var bead: Int { isFinished ? Self.beadsPerDecade : count % Self.beadsPerDecade }

    func begin(_ set: String) {
        self.set = set
        count = 0
        started = .now
        save()
    }

    /// One bead on; a different tap at the end of a decade and at the end of the rosary
    func advance() {
        guard set != nil, !isFinished else { return }
        count += 1
        if isFinished {
            WKInterfaceDevice.current().play(.success)
            if let set { WatchSession.shared.sendFinished(set: set, startedAt: started, finishedAt: .now) }
        } else if count % Self.beadsPerDecade == 0 {
            WKInterfaceDevice.current().play(.directionUp)
        } else {
            WKInterfaceDevice.current().play(.click)
        }
        save()
    }

    /// One bead back (a mistaken tap)
    func back() {
        guard count > 0, !isFinished else { return }
        count -= 1
        save()
    }

    func close() {
        set = nil
        count = 0
        started = nil
        UserDefaults.standard.removeObject(forKey: Self.key)
    }

    private func save() {
        guard let set, let data = try? JSONEncoder().encode(Saved(set: set, count: count, started: started)) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
    }
}
