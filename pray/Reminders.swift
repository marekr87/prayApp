import SwiftUI
import UserNotifications

/// Notification setting keys (the same as in @AppStorage in SettingsView).
enum ReminderKeys {
    static let dailyOn = "notifyDaily"
    static let dailyTime = "notifyDailyTime"            // seconds since midnight
    static let unfinishedOn = "notifyUnfinished"
    static let unfinishedTime = "notifyUnfinishedTime"  // seconds since midnight

    static let roseOn = "notifyRose"
    static let roseTime = "notifyRoseTime"              // seconds since midnight

    static let defaultDailyTime: Double = 20 * 3600       // 20:00
    static let defaultUnfinishedTime: Double = 21 * 3600  // 21:00
    static let defaultRoseTime: Double = 19 * 3600        // 19:00

    static let angelusOn = "notifyAngelus"
    static let angelusTime = "notifyAngelusTime"          // seconds since midnight
    static let defaultAngelusTime: Double = 12 * 3600     // noon

    static let saintOn = "notifySaint"
    static let saintTime = "notifySaintTime"              // seconds since midnight
    static let defaultSaintTime: Double = 8 * 3600        // 8:00
    /// The saints already in the collection (written by the app state, read when scheduling)
    static let collectedSaints = "collectedSaints"
}

@MainActor
enum Reminders {
    private static let dailyId = "daily"
    private static let unfinishedId = "unfinished"
    private static let roseDailyId = "rose.daily"
    private static let roseChangeId = "rose.change"
    /// Identifiers of the rose notifications currently scheduled
    private static let scheduledRoseIdsKey = "scheduledRoseNotifications"
    private static let angelusId = "angelus"
    private static let saintId = "saint"
    /// The Angelus reminders are planned day by day, because the name changes in the Easter season
    nonisolated static let angelusDaysAhead = 21

    private static var center: UNUserNotificationCenter { .current() }
    private static var defaults: UserDefaults { AppDefaults.store }

    // MARK: Permission

    /// Asks for notification permission; returns false if the user declined.
    static func requestPermission() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        default:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        }
    }

    // MARK: Scheduling

    static func rescheduleAll(_ loc: Localizer) {
        // UI tests must not change the real scheduled reminders
        guard !AppDefaults.isUITesting else { return }
        scheduleDaily(loc)
        refreshUnfinished(loc)
        scheduleRose(loc)
        scheduleAngelus(loc)
        scheduleSaints(loc)
    }

    /// The saints of the collection on their memorials: who is remembered today and – while the card
    /// is still missing – that a prayer today brings it. Planned for the next weeks like the Angelus.
    static func scheduleSaints(_ loc: Localizer, now: Date = .now, calendar: Calendar = .current) {
        guard !AppDefaults.isUITesting else { return }
        center.removePendingNotificationRequests(withIdentifiers: (0..<angelusDaysAhead).map { "\(saintId).\($0)" })
        guard defaults.bool(forKey: ReminderKeys.saintOn) else { return }
        let collected = Set(defaults.stringArray(forKey: ReminderKeys.collectedSaints) ?? [])
        let (hour, minute) = time(ReminderKeys.saintTime, default: ReminderKeys.defaultSaintTime)
        for (offset, fireDate) in angelusDates(hour: hour, minute: minute, now: now, calendar: calendar).enumerated() {
            let saints = saintsRemembered(on: fireDate, calendar: calendar)
            guard !saints.isEmpty else { continue }
            let missing = saints.filter { !collected.contains($0.id) }
            let content = UNMutableNotificationContent()
            content.title = loc.string("notif_saint_title")
            let names = saints.map { $0.name(in: loc.language) }.joined(separator: " · ")
            content.body = missing.isEmpty ? names : "\(names)\n\(loc.string("notif_saint_missing"))"
            content.userInfo = ["url": (missing.isEmpty && saints.count == 1 ? DeepLink.card(saints[0].id) : DeepLink.collection).absoluteString]
            content.sound = .default
            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            center.add(UNNotificationRequest(identifier: "\(saintId).\(offset)", content: content, trigger: trigger),
                       withCompletionHandler: nil)
        }
    }

    /// The saints of the collection whose memorial falls on that day (29 February counts as 1 March,
    /// as in the collection)
    nonisolated static func saintsRemembered(on date: Date, calendar: Calendar) -> [Card] {
        let today = CardCollection.dayOfYear(calendar.component(.month, from: date), calendar.component(.day, from: date))
        return (CardCollection.byCategory[.saints] ?? []).filter { card in
            card.month.map { CardCollection.dayOfYear($0, card.day ?? 1) } == today
        }
    }

    /// The Angelus at noon (or the chosen time); from Easter to Pentecost it is the Regina Caeli.
    /// Only the name of the prayer is in the notification. Planned for the next weeks and
    /// renewed whenever the app opens.
    static func scheduleAngelus(_ loc: Localizer, now: Date = .now, calendar: Calendar = .current) {
        guard !AppDefaults.isUITesting else { return }
        center.removePendingNotificationRequests(withIdentifiers: (0..<angelusDaysAhead).map { "\(angelusId).\($0)" })
        guard defaults.bool(forKey: ReminderKeys.angelusOn) else { return }
        let (hour, minute) = time(ReminderKeys.angelusTime, default: ReminderKeys.defaultAngelusTime)
        for (offset, fireDate) in angelusDates(hour: hour, minute: minute, now: now, calendar: calendar).enumerated() {
            let content = UNMutableNotificationContent()
            content.title = "Pray"
            content.body = loc.string(Liturgy.isEasterSeason(fireDate, calendar: calendar) ? "notif_regina_body" : "notif_angelus_body")
            // A tap opens the prayer
            content.userInfo = ["url": DeepLink.angelus.absoluteString]
            content.sound = .default
            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            center.add(UNNotificationRequest(identifier: "\(angelusId).\(offset)", content: content, trigger: trigger),
                       withCompletionHandler: nil)
        }
    }

    /// The next times of the Angelus reminder – today's only if it is still ahead
    nonisolated static func angelusDates(hour: Int, minute: Int, now: Date, calendar: Calendar) -> [Date] {
        let today = calendar.startOfDay(for: now)
        return (0...angelusDaysAhead).compactMap { offset -> Date? in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let time = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day),
                  time > now else { return nil }
            return time
        }
        .prefix(angelusDaysAhead)
        .map { $0 }
    }

    /// The Living Rosary: one daily reminder for all roses and, for each rose, a notice on its
    /// next change day with the new mystery (rescheduled whenever the app becomes active).
    static func scheduleRose(_ loc: Localizer) {
        guard !AppDefaults.isUITesting else { return }
        let roses = RoseMembership.loadAll(from: defaults)
        var requests: [UNNotificationRequest] = []

        if defaults.bool(forKey: ReminderKeys.roseOn), !roses.isEmpty {
            let (hour, minute) = time(ReminderKeys.roseTime, default: ReminderKeys.defaultRoseTime)

            let daily = UNMutableNotificationContent()
            daily.title = "Pray"
            daily.body = loc.string("notif_rose_daily")
            daily.sound = .default
            let everyDay = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: hour, minute: minute),
                                                         repeats: true)
            requests.append(UNNotificationRequest(identifier: roseDailyId, content: daily, trigger: everyDay))

            let calendar = Calendar.current
            for rose in roses {
                let change = rose.nextChange()
                guard let fireDate = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: change) else {
                    continue
                }
                let notice = UNMutableNotificationContent()
                notice.title = "Pray"
                let mystery = loc.roseMysteryFullTitle(rose.mystery(at: change))
                let text = loc.string("notif_rose_change").replacingOccurrences(of: "%@", with: mystery)
                notice.body = roses.count > 1 ? "\(loc.roseName(rose, in: roses)): \(text)" : text
                notice.sound = .default
                let onChangeDay = UNCalendarNotificationTrigger(
                    dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate),
                    repeats: false)
                requests.append(UNNotificationRequest(identifier: "\(roseChangeId).\(rose.id)", content: notice,
                                                      trigger: onChangeDay))
            }
        }

        // Remove the rose notifications scheduled last time (also of roses left since then),
        // then add the current ones and remember their identifiers for next time
        let previous = defaults.stringArray(forKey: scheduledRoseIdsKey) ?? [roseDailyId, roseChangeId]
        center.removePendingNotificationRequests(withIdentifiers: previous)
        for request in requests { center.add(request, withCompletionHandler: nil) }
        defaults.set(requests.map(\.identifier), forKey: scheduledRoseIdsKey)
    }

    /// Daily reminder at the chosen time.
    static func scheduleDaily(_ loc: Localizer) {
        // UI tests must not change the real scheduled reminders
        guard !AppDefaults.isUITesting else { return }
        center.removePendingNotificationRequests(withIdentifiers: [dailyId])
        guard defaults.bool(forKey: ReminderKeys.dailyOn) else { return }

        let (hour, minute) = time(ReminderKeys.dailyTime, default: ReminderKeys.defaultDailyTime)
        var components = DateComponents()
        components.hour = hour
        components.minute = minute

        let content = UNMutableNotificationContent()
        // The app name as the title, so it is clear where the notification comes from
        content.title = "Pray"
        content.body = loc.string("notif_daily_body")
        content.sound = .default

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        center.add(UNNotificationRequest(identifier: dailyId, content: content, trigger: trigger),
                   withCompletionHandler: nil)
    }

    /// Evening reminder if a prayer started today has not been finished.
    /// Called after every step, after finishing a prayer and when the app opens.
    static func refreshUnfinished(_ loc: Localizer) {
        // UI tests must not change the real scheduled reminders
        guard !AppDefaults.isUITesting else { return }
        center.removePendingNotificationRequests(withIdentifiers: [unfinishedId])
        guard defaults.bool(forKey: ReminderKeys.unfinishedOn) else { return }

        let calendar = Calendar.current
        let now = Date.now

        // Paused prayers (step > 0) that changed today
        let unfinished = (SessionInfo.allIds + RoseMembership.loadAll(from: defaults).map(\.sessionId)).filter { id in
            guard SessionProgress.index(id) > 0, let last = SessionProgress.lastActivity(id) else { return false }
            return calendar.isDateInToday(last)
        }
        guard let latest = unfinished.max(by: {
            (SessionProgress.lastActivity($0) ?? .distantPast) < (SessionProgress.lastActivity($1) ?? .distantPast)
        }) else { return }

        let (hour, minute) = time(ReminderKeys.unfinishedTime, default: ReminderKeys.defaultUnfinishedTime)
        guard var fireDate = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: now) else { return }

        // The chosen time has already passed – remind once more at 23:30 if that is still before midnight
        if fireDate <= now {
            guard let late = calendar.date(bySettingHour: 23, minute: 30, second: 0, of: now),
                  late > now.addingTimeInterval(60) else { return }
            fireDate = late
        }

        let name = loc.sessionTitle(latest)
        let content = UNMutableNotificationContent()
        content.title = "Pray"
        content.body = loc.string("notif_unfinished_body").replacingOccurrences(of: "%@", with: name)
        content.sound = .default

        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        center.add(UNNotificationRequest(identifier: unfinishedId, content: content, trigger: trigger),
                   withCompletionHandler: nil)
    }

    // MARK: Helpers

    private static func time(_ key: String, default value: Double) -> (Int, Int) {
        let seconds = Int(defaults.object(forKey: key) as? Double ?? value)
        return (seconds / 3600, (seconds % 3600) / 60)
    }
}

// MARK: - Opening a notification

/// A tap on a notification with a link (e.g. the Angelus) opens that prayer; while the app is open,
/// notifications are still shown as a banner.
@MainActor
final class NotificationOpener: NSObject, @preconcurrency UNUserNotificationCenterDelegate {
    static let shared = NotificationOpener()

    // The completion-handler versions run on the main thread and call back there – the async ones
    // finished off the main thread, which made UIKit stop the app after a tap on a notification
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        if let link = response.notification.request.content.userInfo["url"] as? String,
           let url = URL(string: link), let routes = DeepLink.routes(for: url), !routes.isEmpty {
            IntentNavigation.shared.pending = routes
        }
        completionHandler()
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}
