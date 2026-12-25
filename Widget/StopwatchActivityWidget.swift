import ActivityKit
import AppIntents
import PostureCore
import SwiftUI
import WidgetKit

/// The live stopwatch card on the Lock Screen.
struct StopwatchActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PostureActivityAttributes.self) { context in
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    StatusText(state: context.state, isDue: context.isStale)
                        .font(.subheadline).foregroundStyle(.secondary)
                    ClockText(state: context.state)
                        .font(.system(size: 40, weight: .medium, design: .rounded))
                }
                Spacer(minLength: 0)
                StartStopButton(isRunning: context.state.runningSince != nil)
            }
            .padding()
            .activityBackgroundTint(.black.opacity(0.6))
            .activitySystemActionForegroundColor(.white)
            .foregroundStyle(.white)
        } dynamicIsland: { context in
            // The iPhone 16e has no Dynamic Island, but iOS requires these views.
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { ClockText(state: context.state).font(.title) }
                DynamicIslandExpandedRegion(.trailing) { StartStopButton(isRunning: context.state.runningSince != nil) }
                DynamicIslandExpandedRegion(.bottom) { StatusText(state: context.state, isDue: context.isStale) }
            } compactLeading: {
                Image(systemName: "stopwatch")
            } compactTrailing: {
                ClockText(state: context.state).frame(maxWidth: 56)
            } minimal: {
                Image(systemName: "stopwatch")
            }
        }
    }
}

private struct ClockText: View {
    let state: PostureActivityAttributes.ContentState

    var body: some View {
        Group {
            if let start = state.runningSince {
                Text(timerInterval: start...start.addingTimeInterval(86_400), countsDown: false)
            } else {
                Text(formatDuration(state.lastDuration ?? 0))
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }
}

private struct StatusText: View {
    let state: PostureActivityAttributes.ContentState
    /// The reminder time has passed.
    let isDue: Bool

    var body: some View {
        if state.runningSince != nil {
            Text("Hold your posture")
        } else if isDue {
            Text("Time for a posture check")
        } else if let next = state.nextReminder {
            Text("\(state.sessionsToday) today, next at \(next, format: .dateTime.hour().minute())")
        } else {
            Text("\(state.sessionsToday) today")
        }
    }
}

private struct StartStopButton: View {
    let isRunning: Bool

    var body: some View {
        if isRunning {
            Button(intent: StopStopwatchIntent()) { label("Stop", "stop.fill") }.tint(.red)
        } else {
            Button(intent: StartStopwatchIntent()) { label("Start", "play.fill") }.tint(.teal)
        }
    }

    private func label(_ title: String, _ symbol: String) -> some View {
        Label(title, systemImage: symbol).font(.headline).padding(.vertical, 6)
    }
}
