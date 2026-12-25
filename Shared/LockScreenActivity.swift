import ActivityKit
import Foundation

typealias PostureActivity = Activity<PostureActivityAttributes>

/// Shows, updates and ends the Live Activity.
@MainActor
enum LockScreenActivity {
    private static let beganKey = "activityBegan"

    private static var live: [PostureActivity] {
        PostureActivity.activities.filter { $0.activityState == .active || $0.activityState == .stale }
    }

    /// iOS ends a Live Activity after eight hours, so it is replaced now and then.
    static var isOld: Bool {
        let began = UserDefaults.standard.object(forKey: beganKey) as? Date ?? .distantPast
        return Date.now.timeIntervalSince(began) > 3600
    }

    /// Returns whether the stopwatch is now on the Lock Screen.
    static func show(_ state: PostureActivityAttributes.ContentState, canBegin: Bool, renew: Bool) async -> Bool {
        // Once the reminder is due the content turns stale, and the view then
        // asks for a session instead of announcing the next reminder.
        let content = ActivityContent(state: state, staleDate: state.runningSince == nil ? state.nextReminder : nil)
        let existing = live

        if canBegin, renew || existing.isEmpty,
           (try? PostureActivity.request(attributes: PostureActivityAttributes(), content: content)) != nil {
            UserDefaults.standard.set(Date.now, forKey: beganKey)
            for activity in existing { await activity.end(nil, dismissalPolicy: .immediate) }
            return true
        }
        for activity in existing { await activity.update(content) }
        return !existing.isEmpty
    }

    static func end(with state: PostureActivityAttributes.ContentState) async {
        for activity in live {
            await activity.end(ActivityContent(state: state, staleDate: nil),
                               dismissalPolicy: .after(.now.addingTimeInterval(60)))
        }
    }
}
