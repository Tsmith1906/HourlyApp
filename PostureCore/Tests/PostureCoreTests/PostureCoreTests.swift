import XCTest
@testable import PostureCore

final class PostureCoreTests: XCTestCase {
    var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York")!
        return c
    }()

    func at(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int = 0, _ s: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi, second: s))!
    }

    // MARK: Reminders

    func testHourlyAndTwoHourlySlots() {
        XCTAssertEqual(ReminderSchedule(startMinute: 540, endMinute: 720, intervalMinutes: 60).slots, [540, 600, 660, 720])
        XCTAssertEqual(ReminderSchedule(startMinute: 540, endMinute: 840, intervalMinutes: 120).slots, [540, 660, 780])
    }

    func testWindowPastMidnight() {
        XCTAssertEqual(ReminderSchedule(startMinute: 22 * 60, endMinute: 60, intervalMinutes: 60).slots, [1320, 1380, 0, 60])
    }

    func testSameStartAndEndCoversWholeDayWithoutDuplicates() {
        let slots = ReminderSchedule(startMinute: 0, endMinute: 0, intervalMinutes: 60).slots
        XCTAssertEqual(slots, (0..<24).map { $0 * 60 })
    }

    func testNotificationLimit() {
        let s = ReminderSchedule(startMinute: 0, endMinute: 0, intervalMinutes: 15)
        XCTAssertTrue(s.exceedsLimit)
        XCTAssertEqual(s.slots.count, 60)
    }

    func testNextReminder() {
        let s = ReminderSchedule(startMinute: 540, endMinute: 720, intervalMinutes: 60)
        XCTAssertEqual(s.next(after: at(2026, 12, 25, 9), calendar: calendar), at(2026, 12, 25, 10))
        XCTAssertEqual(s.next(after: at(2026, 12, 25, 13), calendar: calendar), at(2026, 12, 26, 9))
        XCTAssertEqual(s.upcoming(after: at(2026, 12, 25, 11, 30), count: 3, calendar: calendar),
                       [at(2026, 12, 25, 12), at(2026, 12, 26, 9), at(2026, 12, 26, 10)])
        var off = s; off.isEnabled = false
        XCTAssertNil(off.next(after: at(2026, 12, 25, 9), calendar: calendar))
    }

    // MARK: Stopwatch

    func testStartStop() {
        var log = SessionLog()
        XCTAssertTrue(log.start(at: at(2026, 12, 25, 9)))
        XCTAssertFalse(log.start(at: at(2026, 12, 25, 9, 1)), "a second start must not reset the clock")
        XCTAssertEqual(log.stop(at: at(2026, 12, 25, 9, 2, 30), calendar: calendar)?.duration, 150)
        XCTAssertNil(log.stop(at: at(2026, 12, 25, 9, 3), calendar: calendar))
        XCTAssertEqual(log.sessions.count, 1)
    }

    func testAccidentalTapIsNotLogged() {
        var log = SessionLog()
        log.start(at: Date(timeIntervalSince1970: 0))
        XCTAssertNil(log.stop(at: Date(timeIntervalSince1970: 0.5)))
        XCTAssertNil(log.runningSince)
        XCTAssertTrue(log.sessions.isEmpty)
    }

    func testSessionAcrossMidnightBelongsToStartDay() {
        var log = SessionLog()
        log.start(at: at(2026, 12, 25, 23, 59))
        XCTAssertEqual(log.stop(at: at(2026, 12, 26, 0, 1), calendar: calendar)?.day, "2026-12-25")
    }

    func testSaveAndLoadKeepsRunningSession() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let file = LogFile(url: url)
        XCTAssertEqual(try file.load(), SessionLog())
        var log = sample()
        log.start(at: at(2026, 12, 27, 9))
        try file.save(log)
        XCTAssertEqual(try file.load(), log)
    }

    // MARK: Export

    func sample() -> SessionLog {
        var log = SessionLog()
        for (d, h, seconds) in [(24, 11, 90.0), (24, 9, 60.0), (25, 9, 125.0), (26, 9, 30.0)] {
            // The 11:00 session is logged first, to check ordering by start time.
            log.start(at: at(2026, 12, d, h))
            log.stop(at: at(2026, 12, d, h).addingTimeInterval(seconds), calendar: calendar)
        }
        return log
    }

    func testDaysAreRowsAndSessionsAreInOrder() {
        let days = sample().days
        XCTAssertEqual(days.map(\.day), ["2026-12-24", "2026-12-25", "2026-12-26"])
        XCTAssertEqual(days[0].sessions.map(\.duration), [60, 90])
    }

    func testSpreadsheetHelpers() {
        XCTAssertEqual([0, 25, 26, 701, 702].map(SpreadsheetExport.columnName), ["A", "Z", "AA", "ZZ", "AAA"])
        XCTAssertEqual(SpreadsheetExport.excelSerial("2026-12-25"), 46381)
        XCTAssertEqual(ZipArchive.crc32(Data("123456789".utf8)), 0xCBF4_3926)
    }

    func testWriteWorkbook() throws {
        let data = SpreadsheetExport.workbook(for: sample().days)
        XCTAssertEqual(Array(data.prefix(4)), [0x50, 0x4b, 0x03, 0x04])
        // Set POSTURE_XLSX_OUT to keep the file, so it can be opened in a real spreadsheet program.
        if let path = ProcessInfo.processInfo.environment["POSTURE_XLSX_OUT"] {
            try data.write(to: URL(fileURLWithPath: path))
        }
    }

    func testEmptyExportIsStillAFile() {
        XCTAssertGreaterThan(SpreadsheetExport.workbook(for: []).count, 1000)
    }

    func testFormatDuration() {
        XCTAssertEqual(formatDuration(65.4), "1:05")
        XCTAssertEqual(formatDuration(3725), "1:02:05")
    }
}
