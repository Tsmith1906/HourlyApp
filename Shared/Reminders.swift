import Foundation
import PostureCore
import UserNotifications

/// Local notifications. Each reminder repeats daily, so they keep coming even
/// if the app is never opened.
enum Reminders {
    static let startAction = "start"
    static let stopAction = "stop"
    static let reminderCategory = "reminder"
    static let runningCategory = "running"
    private static let prefix = "reminder-"
    private static let runningID = "running"

    static func registerCategories() {
        UNUserNotificationCenter.current().setNotificationCategories([
            UNNotificationCategory(
                identifier: reminderCategory,
                actions: [UNNotificationAction(identifier: startAction, title: "Start stopwatch",
                                               icon: UNNotificationActionIcon(systemImageName: "play.fill"))],
                intentIdentifiers: []),
            UNNotificationCategory(
                identifier: runningCategory,
                actions: [UNNotificationAction(identifier: stopAction, title: "Stop",
                                               icon: UNNotificationActionIcon(systemImageName: "stop.fill"))],
                intentIdentifiers: []),
        ])
    }

    @discardableResult
    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func reschedule(_ schedule: ReminderSchedule) async {
        let center = UNUserNotificationCenter.current()
        let wanted = schedule.isEnabled ? schedule.slots : []
        let wantedIDs = Set(wanted.map { "\(prefix)\($0)" })
        let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: pending.filter { !wantedIDs.contains($0) })

        for minute in wanted {
            let content = UNMutableNotificationContent()
            content.title = "Posture check"
            content.body = "Sit or stand tall and start the stopwatch."
            content.sound = .default
            content.categoryIdentifier = reminderCategory
            content.threadIdentifier = "reminders"
            let time = DateComponents(hour: minute / 60, minute: minute % 60)
            let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: true)
            try? await center.add(UNNotificationRequest(identifier: "\(prefix)\(minute)", content: content, trigger: trigger))
        }
    }

    /// Used only when a session starts but iOS will not show the live stopwatch.
    static func showRunningNotice() async {
        let content = UNMutableNotificationContent()
        content.title = "Stopwatch running"
        content.body = "Started at \(Date.now.formatted(date: .omitted, time: .shortened)). Touch and hold to stop."
        content.categoryIdentifier = runningCategory
        try? await UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: runningID, content: content, trigger: nil))
    }

    static func clearDelivered() {
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
    }
}
