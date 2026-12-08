import Foundation
import Observation
import WatchConnectivity

/// The connection to the iPhone: the prayers come from the phone (in its languages), the prayers
/// finished here go to the phone's history.
@MainActor
@Observable
final class WatchSession: NSObject, WCSessionDelegate {
    static let shared = WatchSession()

    private static let storedKey = "watchPrayers"
    /// Must match WatchBridge on the iPhone
    private static let snapshotKey = "prayers"

    private(set) var snapshot: WatchSnapshot?

    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: Self.storedKey) {
            snapshot = Self.decode(data)
            if let snapshot { Complication.update(from: snapshot) }
        }
    }

    func start() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    private static func decode(_ data: Data) -> WatchSnapshot? {
        guard let json = try? (data as NSData).decompressed(using: .lzfse) as Data else { return nil }
        return try? JSONDecoder().decode(WatchSnapshot.self, from: json)
    }

    /// The finished prayer – queued by the system until the phone is reachable
    func sendFinished(sessionId: String, startedAt: Date?, finishedAt: Date) {
        // A novena part counts as done here at once, before the phone sends the new day
        if var snapshot, let index = snapshot.sections.firstIndex(where: { $0.prayers.contains(sessionId) }) {
            snapshot.sections[index].done.append(sessionId)
            self.snapshot = snapshot
        }
        guard WCSession.isSupported() else { return }
        var info: [String: Any] = ["finishedSession": sessionId, "finished": finishedAt]
        if let startedAt { info["started"] = startedAt }
        let session = WCSession.default
        // At once when the phone is near; the queue as well, in case the message does not arrive
        // (the phone keeps each prayer once)
        if session.isReachable {
            session.sendMessage(info, replyHandler: nil, errorHandler: nil)
        }
        session.transferUserInfo(info)
    }

    private func take(_ context: [String: Any]) {
        guard let data = context[Self.snapshotKey] as? Data, let decoded = Self.decode(data) else { return }
        snapshot = decoded
        UserDefaults.standard.set(data, forKey: Self.storedKey)
        Complication.update(from: decoded)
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
