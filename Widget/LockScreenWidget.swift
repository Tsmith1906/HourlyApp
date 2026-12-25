import AppIntents
import PostureCore
import SwiftUI
import WidgetKit

/// The widget added under the clock on the Lock Screen.
struct LockScreenWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PostureLockScreen", provider: Provider()) { entry in
            LockScreenWidgetView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Posture Stopwatch")
        .description("Shows the next reminder and starts or stops a session.")
        .supportedFamilies([.accessoryRectangular, .accessoryCircular])
    }
}

struct Entry: TimelineEntry {
    enum Content {
        case running(since: Date)
        case waiting(next: Date?, sessionsToday: Int)
        /// The sideloading tool removed the shared storage.
        case unknown
    }

    let date: Date
    let content: Content
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, content: .waiting(next: nil, sessionsToday: 0))
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(entry(at: .now, SharedState.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let state = SharedState.load()
        guard let state, state.runningSince == nil else {
            // The app reloads the widget whenever a session starts or stops.
            completion(Timeline(entries: [entry(at: .now, state)], policy: .never))
            return
        }
        // One entry per reminder, so "next" moves on by itself, plus midnight for the count.
        var dates = [Date.now] + state.schedule.upcoming(after: .now, count: 24)
        if let midnight = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: .now)) {
            dates.append(midnight)
        }
        completion(Timeline(entries: Set(dates).sorted().map { entry(at: $0, state) }, policy: .atEnd))
    }

    private func entry(at date: Date, _ state: SharedState?) -> Entry {
        guard let state else { return Entry(date: date, content: .unknown) }
        if let start = state.runningSince { return Entry(date: date, content: .running(since: start)) }
        let count = state.day == DayKey.string(for: date) ? state.sessionsToday : 0
        return Entry(date: date, content: .waiting(next: state.schedule.next(after: date), sessionsToday: count))
    }
}

struct LockScreenWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry

    var body: some View {
        if family == .accessoryCircular { circular } else { rectangular }
    }

    private var isRunning: Bool {
        if case .running = entry.content { true } else { false }
    }

    private var circular: some View {
        Button(intent: ToggleStopwatchIntent()) {
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: isRunning ? "stop.fill" : "stopwatch").font(.title2)
            }
            .clipShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isRunning ? "Stop posture stopwatch" : "Start posture stopwatch")
    }

    private var rectangular: some View {
        Button(intent: ToggleStopwatchIntent()) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    switch entry.content {
                    case .running(let start):
                        Text("Posture").font(.headline)
                        Text(timerInterval: start...start.addingTimeInterval(86_400), countsDown: false)
                            .font(.title3).monospacedDigit()
                    case .waiting(let next, let count):
                        Text("Posture").font(.headline)
                        if let next { Text("Next \(next, format: .dateTime.hour().minute())") }
                        Text("\(count) today").foregroundStyle(.secondary)
                    case .unknown:
                        Text("Posture").font(.headline)
                        Text("Start or stop")
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: isRunning ? "stop.circle.fill" : "play.circle.fill")
                    .font(.largeTitle)
                    .widgetAccentable()
            }
        }
        .buttonStyle(.plain)
    }
}
