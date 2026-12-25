import PostureCore
import SwiftUI

struct StopwatchView: View {
    @EnvironmentObject private var controller: SessionController
    @State private var confirmDiscard = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 28) {
                    clock
                    button
                    if controller.runningSince != nil {
                        Button("Discard this session", role: .destructive) { confirmDiscard = true }
                            .font(.subheadline)
                    }
                    if let error = controller.saveError {
                        Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
                    }
                    today
                }
                .padding()
            }
            .navigationTitle("Posture")
            .confirmationDialog("Discard this session?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Discard", role: .destructive) { Task { await controller.discardRunning() } }
            } message: {
                Text("It will not be added to your log.")
            }
        }
    }

    private var clock: some View {
        VStack(spacing: 6) {
            Group {
                if let start = controller.runningSince {
                    Text(timerInterval: start...start.addingTimeInterval(86_400), countsDown: false)
                } else {
                    Text("0:00")
                }
            }
            .font(.system(size: 76, weight: .light, design: .rounded))
            .monospacedDigit()
            .minimumScaleFactor(0.5)
            .lineLimit(1)

            TimelineView(.everyMinute) { context in
                Group {
                    if controller.runningSince != nil {
                        Text("Hold until you feel fatigue or pain")
                    } else if let next = controller.schedule.next(after: context.date) {
                        Text("Next reminder \(next, format: .dateTime.hour().minute())")
                    } else {
                        Text("Reminders are off")
                    }
                }
                .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 32)
    }

    private var button: some View {
        let running = controller.runningSince != nil
        return Button {
            Task { await controller.toggle(from: .app) }
        } label: {
            Label(running ? "Stop" : "Start", systemImage: running ? "stop.fill" : "play.fill")
                .font(.title2.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
        }
        .buttonStyle(.borderedProminent)
        .tint(running ? .red : .teal)
        .sensoryFeedback(.impact, trigger: running)
    }

    @ViewBuilder private var today: some View {
        let sessions = controller.sessionsToday
        if !sessions.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Today").font(.headline)
                ForEach(Array(sessions.enumerated()), id: \.element.id) { index, session in
                    HStack {
                        Text("Session \(index + 1)")
                        Text(session.start, format: .dateTime.hour().minute()).foregroundStyle(.secondary)
                        Spacer()
                        Text(formatDuration(session.duration)).monospacedDigit()
                    }
                }
            }
            .padding()
            .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 16))
        }
    }
}
