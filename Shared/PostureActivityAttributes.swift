import ActivityKit
import Foundation

/// The live stopwatch on the Lock Screen. It stays there between sessions,
/// so the next one can be started without opening the app.
struct PostureActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// nil while waiting for the next session.
        var runningSince: Date?
        var lastDuration: TimeInterval?
        var nextReminder: Date?
        var sessionsToday: Int
    }
}
