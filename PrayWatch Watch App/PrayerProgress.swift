import Foundation
import Observation
import WatchKit

/// The prayer open on the watch and the step it is at. The place is kept,
/// so the prayer can be continued after leaving the app.
@MainActor
@Observable
final class PrayerProgress {
    private static let key = "watchPrayerProgress"

    private struct Saved: Codable {
        var id: String
        var step: Int
        var started: Date?
    }

    /// The id of the prayer being prayed; nil – choosing
    private(set) var prayerId: String?
    /// The current step; equal to the number of steps once the prayer is finished
    private(set) var step = 0
    private(set) var started: Date?

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode(Saved.self, from: data) {
            prayerId = saved.id
            step = saved.step
            started = saved.started
        }
    }

    func begin(_ id: String) {
        prayerId = id
        step = 0
        started = .now
        save()
    }

    /// One step on; a different tap at a new decade and at the end
    func advance(in prayer: WatchSnapshot.Prayer) {
        guard step < prayer.steps.count else { return }
        step += 1
        if step == prayer.steps.count {
            WKInterfaceDevice.current().play(.success)
            WatchSession.shared.sendFinished(sessionId: prayer.id, startedAt: started, finishedAt: .now)
        } else if prayer.steps[step].heading != prayer.steps[step - 1].heading, prayer.steps[step].heading != nil {
            WKInterfaceDevice.current().play(.directionUp)
        } else {
            WKInterfaceDevice.current().play(.click)
        }
        save()
    }

    /// One step back (a mistaken tap)
    func back() {
        guard step > 0 else { return }
        step -= 1
        save()
    }

    func close() {
        prayerId = nil
        step = 0
        started = nil
        UserDefaults.standard.removeObject(forKey: Self.key)
    }

    private func save() {
        guard let prayerId, let data = try? JSONEncoder().encode(Saved(id: prayerId, step: step, started: started)) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
    }
}
