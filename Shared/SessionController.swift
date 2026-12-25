import Combine
import Foundation
import PostureCore
import WidgetKit

/// The one place that starts, stops and saves sessions. The app, the Lock Screen
/// buttons and the notification buttons all go through it.
@MainActor
final class SessionController: ObservableObject {
    static let shared = SessionController()

    enum Source {
        /// The app is open.
        case app
        /// A button in the widget, Live Activity, Control Center or Shortcuts.
        case intent
        /// A button on a reminder, handled in the background.
        case notification

        /// iOS lets a new Live Activity begin only from these.
        var canBeginActivity: Bool { self != .notification }
    }

    @Published private(set) var log: SessionLog
    @Published private(set) var saveError: String?
    @Published var schedule: ReminderSchedule {
        didSet { if schedule != oldValue { scheduleChanged() } }
    }
    /// Keep the stopwatch on the Lock Screen between sessions.
    @Published var keepOnLockScreen: Bool {
        didSet {
            guard keepOnLockScreen != oldValue else { return }
            UserDefaults.standard.set(keepOnLockScreen, forKey: Keys.keepOnLockScreen)
            Task { await refreshLockScreen(from: .app) }
        }
    }

    private enum Keys {
        static let schedule = "schedule"
        static let keepOnLockScreen = "keepOnLockScreen"
    }

    private let file: LogFile

    private init() {
        let file = LogFile(url: URL.documentsDirectory.appending(path: "sessions.json"))
        var loaded = SessionLog()
        var problem: String?
        do {
            loaded = try file.load()
        } catch {
            // Never overwrite a log that could not be read: set it aside first.
            let backup = URL.documentsDirectory.appending(path: "sessions-unreadable-\(Int(Date.now.timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: file.url, to: backup)
            problem = "The saved log could not be read. A copy was kept as \(backup.lastPathComponent)."
        }
        let defaults = UserDefaults.standard
        self.file = file
        _log = Published(initialValue: loaded)
        _saveError = Published(initialValue: problem)
        _schedule = Published(initialValue: defaults.data(forKey: Keys.schedule)
            .flatMap { try? JSONDecoder().decode(ReminderSchedule.self, from: $0) } ?? ReminderSchedule())
        _keepOnLockScreen = Published(initialValue: defaults.object(forKey: Keys.keepOnLockScreen) as? Bool ?? true)
    }

    var runningSince: Date? { log.runningSince }
    var sessionsToday: [PostureSession] { log.sessions(on: DayKey.string(for: .now)) }

    // MARK: Stopwatch

    func start(from source: Source) async {
        guard log.start(at: .now) else { return }
        save()
        Reminders.clearDelivered()
        let visible = await refreshLockScreen(from: source, renew: true)
        if !visible { await Reminders.showRunningNotice() }
    }

    func stop(from source: Source) async {
        guard log.runningSince != nil else { return }
        log.stop(at: .now)
        save()
        Reminders.clearDelivered()
        await refreshLockScreen(from: source)
    }

    func toggle(from source: Source) async {
        if runningSince == nil { await start(from: source) } else { await stop(from: source) }
    }

    func discardRunning() async {
        log.discardRunning()
        save()
        Reminders.clearDelivered()
        await refreshLockScreen(from: .app)
    }

    // MARK: Editing the log

    func delete(_ session: PostureSession) {
        log.delete(session.id)
        logEdited()
    }

    func setDuration(_ duration: TimeInterval, for session: PostureSession) {
        log.setDuration(duration, for: session.id)
        logEdited()
    }

    private func logEdited() {
        save()
        Task { await refreshLockScreen(from: .app) }
    }

    // MARK: Lock Screen and reminders

    /// Called whenever the app comes to the front.
    func appBecameActive() async {
        Reminders.clearDelivered()
        await Reminders.reschedule(schedule)
        await refreshLockScreen(from: .app, renew: LockScreenActivity.isOld)
    }

    @discardableResult
    private func refreshLockScreen(from source: Source, renew: Bool = false) async -> Bool {
        let today = sessionsToday
        SharedState(runningSince: runningSince, schedule: schedule,
                    sessionsToday: today.count, day: DayKey.string(for: .now)).save()
        WidgetCenter.shared.reloadAllTimelines()

        let state = PostureActivityAttributes.ContentState(
            runningSince: runningSince,
            lastDuration: today.last?.duration,
            nextReminder: schedule.next(after: .now),
            sessionsToday: today.count
        )
        if runningSince == nil && !keepOnLockScreen {
            await LockScreenActivity.end(with: state)
            return false
        }
        return await LockScreenActivity.show(state, canBegin: source.canBeginActivity, renew: renew)
    }

    private func scheduleChanged() {
        if let data = try? JSONEncoder().encode(schedule) {
            UserDefaults.standard.set(data, forKey: Keys.schedule)
        }
        let schedule = self.schedule
        Task {
            await Reminders.reschedule(schedule)
            await refreshLockScreen(from: .app)
        }
    }

    private func save() {
        do {
            try file.save(log)
            saveError = nil
        } catch {
            saveError = "Could not save: \(error.localizedDescription)"
        }
    }

    // MARK: Export

    func exportSpreadsheet() throws -> URL {
        let url = URL.temporaryDirectory.appending(path: "Posture sessions \(DayKey.string(for: .now)).xlsx")
        try SpreadsheetExport.workbook(for: log.days).write(to: url, options: .atomic)
        return url
    }

    #if DEBUG
    /// Sample sessions for the simulator screenshots made by the cloud build.
    func loadSampleData() {
        var sample = SessionLog()
        for daysAgo in (0..<14).reversed() {
            for n in 0..<(3 + daysAgo % 3) {
                let start = Calendar.current.startOfDay(for: .now)
                    .addingTimeInterval(Double(-daysAgo * 86_400 + n * 3600))
                sample.start(at: start)
                sample.stop(at: start.addingTimeInterval(Double(420 - daysAgo * 18 + n * 25)))
            }
        }
        log = sample
    }
    #endif
}
