import Foundation
import Observation
import WatchConnectivity

/// The connection to the iPhone: the mysteries and words come from the phone, the rosaries prayed
/// here go to the phone's history. Without a phone the watch still counts, with numbers only.
@MainActor
@Observable
final class WatchSession: NSObject, WCSessionDelegate {
    static let shared = WatchSession()

    private static let storedKey = "watchSnapshot"
    /// Must match WatchBridge on the iPhone
    private static let snapshotKey = "snapshot"

    private(set) var snapshot: WatchSnapshot?

    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: Self.storedKey) {
            snapshot = try? JSONDecoder().decode(WatchSnapshot.self, from: data)
        }
    }

    func start() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// The finished rosary – queued by the system until the phone is reachable
    func sendFinished(set: String, startedAt: Date?, finishedAt: Date) {
        guard WCSession.isSupported() else { return }
        var info: [String: Any] = ["finishedSet": set, "finished": finishedAt]
        if let startedAt { info["started"] = startedAt }
        WCSession.default.transferUserInfo(info)
    }

    private func take(_ context: [String: Any]) {
        guard let data = context[Self.snapshotKey] as? Data,
              let decoded = try? JSONDecoder().decode(WatchSnapshot.self, from: data) else { return }
        snapshot = decoded
        UserDefaults.standard.set(data, forKey: Self.storedKey)
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        let context = session.receivedApplicationContext
        Task { @MainActor in self.take(context) }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        Task { @MainActor in self.take(applicationContext) }
    }
}
