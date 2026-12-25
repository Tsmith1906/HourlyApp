import Foundation

public struct PostureSession: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var start: Date
    /// Seconds.
    public var duration: TimeInterval
    /// Local calendar day on which the session started, as yyyy-MM-dd. Stored so
    /// that travelling to another time zone never moves old sessions to another day.
    public var day: String

    public init(id: UUID = UUID(), start: Date, duration: TimeInterval, calendar: Calendar = .current) {
        self.id = id
        self.start = start
        self.duration = duration
        self.day = DayKey.string(for: start, calendar: calendar)
    }
}

public enum DayKey {
    public static func string(for date: Date, calendar: Calendar = .current) -> String {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let c = gregorian.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Midnight at the start of the day, in the given calendar's time zone.
    public static func date(from key: String, timeZone: TimeZone = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = timeZone
        return gregorian.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}

public struct DayRecord: Equatable, Identifiable, Sendable {
    public var day: String
    /// In the order they were started.
    public var sessions: [PostureSession]
    public var id: String { day }
    public var total: TimeInterval { sessions.reduce(0) { $0 + $1.duration } }
    public var longest: TimeInterval { sessions.map(\.duration).max() ?? 0 }
    public var average: TimeInterval { sessions.isEmpty ? 0 : total / Double(sessions.count) }
}

/// Everything the app saves: finished sessions and the one in progress.
public struct SessionLog: Codable, Equatable, Sendable {
    public private(set) var sessions: [PostureSession] = []
    public private(set) var runningSince: Date?

    public init() {}

    /// Returns false if a session was already running.
    @discardableResult
    public mutating func start(at date: Date) -> Bool {
        guard runningSince == nil else { return false }
        runningSince = date
        return true
    }

    /// Ends the running session. Anything under a second counts as an accidental tap.
    @discardableResult
    public mutating func stop(at date: Date, calendar: Calendar = .current) -> PostureSession? {
        guard let start = runningSince else { return nil }
        runningSince = nil
        let duration = date.timeIntervalSince(start)
        guard duration >= 1 else { return nil }
        let session = PostureSession(start: start, duration: duration, calendar: calendar)
        sessions.append(session)
        return session
    }

    public mutating func discardRunning() { runningSince = nil }

    public mutating func delete(_ id: UUID) { sessions.removeAll { $0.id == id } }

    public mutating func setDuration(_ duration: TimeInterval, for id: UUID) {
        guard duration >= 1, let i = sessions.firstIndex(where: { $0.id == id }) else { return }
        sessions[i].duration = duration
    }

    /// Oldest day first.
    public var days: [DayRecord] {
        Dictionary(grouping: sessions, by: \.day)
            .map { DayRecord(day: $0.key, sessions: $0.value.sorted { $0.start < $1.start }) }
            .sorted { $0.day < $1.day }
    }

    public func sessions(on day: String) -> [PostureSession] {
        sessions.filter { $0.day == day }.sorted { $0.start < $1.start }
    }
}

/// Saves the log as a JSON file.
public struct LogFile: Sendable {
    public let url: URL
    public init(url: URL) { self.url = url }

    public func load() throws -> SessionLog {
        guard FileManager.default.fileExists(atPath: url.path) else { return SessionLog() }
        return try JSONDecoder().decode(SessionLog.self, from: Data(contentsOf: url))
    }

    public func save(_ log: SessionLog) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(log).write(to: url, options: .atomic)
    }
}

public func formatDuration(_ seconds: TimeInterval) -> String {
    let s = Int(seconds.rounded())
    return s >= 3600
        ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
        : String(format: "%d:%02d", s / 60, s % 60)
}
