import Foundation

// MARK: - Asking for a rating

/// When to ask for a rating in the App Store: only someone who has been praying with the app for a
/// while and is in a streak, right after a finished prayer, never twice in one version and at most
/// every four months. The system shows the request itself at most three times a year anyway.
enum ReviewPrompt {
    static let minimumPrayerDays = 7
    static let minimumStreak = 3
    static let daysBetweenRequests = 120

    private static let versionKey = "reviewRequestVersion"
    private static let dateKey = "reviewRequestDate"

    static func shouldAsk(prayerDays: Int, streak: Int, version: String, lastVersion: String?,
                          lastDate: Date?, now: Date = .now) -> Bool {
        guard prayerDays >= minimumPrayerDays, streak >= minimumStreak, lastVersion != version else { return false }
        guard let lastDate else { return true }
        return now.timeIntervalSince(lastDate) >= Double(daysBetweenRequests) * 86_400
    }

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    /// Whether to ask now, with what this device remembers about earlier requests
    static func shouldAsk(prayerDays: Int, streak: Int, defaults: UserDefaults = AppDefaults.store) -> Bool {
        shouldAsk(prayerDays: prayerDays, streak: streak, version: currentVersion,
                  lastVersion: defaults.string(forKey: versionKey),
                  lastDate: defaults.object(forKey: dateKey) as? Date)
    }

    static func markAsked(defaults: UserDefaults = AppDefaults.store, now: Date = .now) {
        defaults.set(currentVersion, forKey: versionKey)
        defaults.set(now, forKey: dateKey)
    }
}
