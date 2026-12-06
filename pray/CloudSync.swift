import Foundation
import Observation

// MARK: - What is synced

enum SyncKeys {
    /// Whether the user turned on iCloud sync (a setting of this device)
    static let enabled = "iCloudSync"
    /// Ids of deleted history entries and intentions, so that other devices do not bring them back
    static let removedLog = "sync.removedLog"
    static let removedIntentions = "sync.removedIntentions"
    /// When the novena and the roses were last changed on this device
    static let pompeianUpdated = "sync.pompeianUpdated"
    static let rosesUpdated = "sync.rosesUpdated"
    /// The key in the iCloud key-value store
    static let cloud = "pray.sync.v1"
}

/// The prayer data of one device: the history, the intentions, the novena, the roses and the counters.
/// Settings (theme, font, reminders) stay on each device.
struct SyncPayload: Codable, Equatable {
    var log: [PrayerLogEntry]
    var removedLog: Set<UUID>
    var intentions: [PrayerIntention]
    var removedIntentions: Set<UUID>
    var pompeian: PompeianProgress
    var pompeianUpdated: Date?
    var roses: [RoseMembership]
    var rosesUpdated: Date?
    var completedRosaries: Int
    var completedChaplets: Int

    /// Prayers and intentions from both devices (without deleted ones); the newer version of an
    /// intention; the novena and the roses from the device that changed them last; the higher counters.
    static func merge(local: SyncPayload, remote: SyncPayload) -> SyncPayload {
        let removedLog = local.removedLog.union(remote.removedLog)
        var entries: [UUID: PrayerLogEntry] = [:]
        for entry in local.log + remote.log where !removedLog.contains(entry.id) {
            entries[entry.id] = entries[entry.id] ?? entry
        }
        let log = entries.values.sorted { $0.date < $1.date }

        let removedIntentions = local.removedIntentions.union(remote.removedIntentions)
        var intentions: [UUID: PrayerIntention] = [:]
        for intention in local.intentions + remote.intentions where !removedIntentions.contains(intention.id) {
            if let known = intentions[intention.id], known.lastChange >= intention.lastChange { continue }
            intentions[intention.id] = intention
        }
        // Newest first, as in the app
        let sortedIntentions = intentions.values.sorted { $0.created > $1.created }

        let remoteNovenaIsNewer = (remote.pompeianUpdated ?? .distantPast) > (local.pompeianUpdated ?? .distantPast)
        let remoteRosesAreNewer = (remote.rosesUpdated ?? .distantPast) > (local.rosesUpdated ?? .distantPast)

        return SyncPayload(
            log: log, removedLog: removedLog,
            intentions: sortedIntentions, removedIntentions: removedIntentions,
            pompeian: remoteNovenaIsNewer ? remote.pompeian : local.pompeian,
            pompeianUpdated: remoteNovenaIsNewer ? remote.pompeianUpdated : local.pompeianUpdated,
            roses: remoteRosesAreNewer ? remote.roses : local.roses,
            rosesUpdated: remoteRosesAreNewer ? remote.rosesUpdated : local.rosesUpdated,
            completedRosaries: max(local.completedRosaries, remote.completedRosaries),
            completedChaplets: max(local.completedChaplets, remote.completedChaplets))
    }
}

// MARK: - iCloud key-value store

/// Syncs the prayer data through the user's own iCloud (key-value store) – only when turned on
/// in settings. The data goes to the user's iCloud account, never to the developer.
@MainActor
@Observable
final class CloudSync {
    static let shared = CloudSync()

    private let store = NSUbiquitousKeyValueStore.default
    private weak var app: AppState?
    private var observer: NSObjectProtocol?

    var isEnabled: Bool { AppDefaults.store.bool(forKey: SyncKeys.enabled) }

    /// Whether the device is signed in to iCloud
    var isAvailable: Bool { FileManager.default.ubiquityIdentityToken != nil }

    /// Starts listening for changes from other devices and takes in what is already there
    func start(_ app: AppState) {
        self.app = app
        guard isEnabled, !AppDefaults.isUITesting else { return }
        if observer == nil {
            observer = NotificationCenter.default.addObserver(
                forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: store, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.pull() }
            }
        }
        store.synchronize()
        pull()
    }

    func stop() {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
    }

    /// Merges the data from iCloud into the app, then sends back the result
    func pull() {
        guard isEnabled, let app else { return }
        if let data = store.data(forKey: SyncKeys.cloud),
           let remote = try? JSONDecoder().decode(SyncPayload.self, from: data) {
            app.merge(remote)
        }
        push()
    }

    /// Sends the data of this device to iCloud (only when it differs from what is there)
    func push() {
        guard isEnabled, !AppDefaults.isUITesting, let app,
              let data = try? JSONEncoder().encode(app.syncPayload),
              data != store.data(forKey: SyncKeys.cloud) else { return }
        store.set(data, forKey: SyncKeys.cloud)
    }

    /// Turning on takes in the data from iCloud first, so nothing on either side is lost
    func setEnabled(_ enabled: Bool, app: AppState) {
        AppDefaults.store.set(enabled, forKey: SyncKeys.enabled)
        if enabled {
            start(app)
        } else {
            stop()
        }
    }
}
