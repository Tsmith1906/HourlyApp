import Foundation

/// Evenly spaced reminders between a start and an end time, repeated every day.
public struct ReminderSchedule: Codable, Equatable, Sendable {
    /// iOS keeps at most 64 pending notifications per app; a few are left spare.
    public static let maxPerDay = 60

    public var isEnabled: Bool
    /// Minutes after midnight.
    public var startMinute: Int
    /// Minutes after midnight. At or before `startMinute` means the next day.
    public var endMinute: Int
    public var intervalMinutes: Int

    public init(isEnabled: Bool = true, startMinute: Int = 9 * 60, endMinute: Int = 21 * 60, intervalMinutes: Int = 60) {
        self.isEnabled = isEnabled
        self.startMinute = startMinute
        self.endMinute = endMinute
        self.intervalMinutes = intervalMinutes
    }

    /// Every reminder the settings ask for, as minutes after midnight, in firing order.
    public var requestedSlots: [Int] {
        guard intervalMinutes > 0 else { return [] }
        let day = 24 * 60
        let end = endMinute > startMinute ? endMinute : endMinute + day
        return stride(from: startMinute, through: end, by: intervalMinutes)
            .filter { $0 < startMinute + day }
            .map { $0 % day }
    }

    /// The reminders that can really be scheduled.
    public var slots: [Int] { Array(requestedSlots.prefix(Self.maxPerDay)) }

    public var exceedsLimit: Bool { requestedSlots.count > Self.maxPerDay }

    /// The next reminders strictly after `date`.
    public func upcoming(after date: Date, count: Int, calendar: Calendar = .current) -> [Date] {
        guard isEnabled, count > 0, !slots.isEmpty else { return [] }
        let sorted = slots.sorted()
        let today = calendar.startOfDay(for: date)
        var result: [Date] = []
        var offset = 0
        while result.count < count, offset <= count + 1 {
            if let day = calendar.date(byAdding: .day, value: offset, to: today) {
                for slot in sorted {
                    guard let fire = calendar.date(bySettingHour: slot / 60, minute: slot % 60, second: 0, of: day),
                          fire > date else { continue }
                    result.append(fire)
                }
            }
            offset += 1
        }
        return Array(result.prefix(count))
    }

    public func next(after date: Date, calendar: Calendar = .current) -> Date? {
        upcoming(after: date, count: 1, calendar: calendar).first
    }
}
