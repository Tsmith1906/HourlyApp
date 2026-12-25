import Foundation
import PostureCore

/// What the Lock Screen widget needs to know. Passed through an App Group.
///
/// Sideloading tools rename App Groups or drop them. If no group is available,
/// `load()` returns nil and the widget shows a plain start/stop button instead.
/// The session log itself never depends on the group.
struct SharedState: Codable {
    var runningSince: Date?
    var schedule: ReminderSchedule
    var sessionsToday: Int
    var day: String

    private static let key = "sharedState"

    private static let defaults: UserDefaults? = {
        // AltStore and similar tools list the renamed groups under this key.
        let renamed = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] ?? []
        for group in renamed + ["group.com.personal.posturestopwatch"]
        where FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil {
            return UserDefaults(suiteName: group)
        }
        return nil
    }()

    static func load() -> SharedState? {
        guard let data = defaults?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(SharedState.self, from: data)
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        Self.defaults?.set(data, forKey: Self.key)
    }
}
