import ActivityKit
import PostureCore
import SwiftUI
import UserNotifications

struct RemindersView: View {
    @EnvironmentObject private var controller: SessionController
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @State private var permission: UNAuthorizationStatus = .notDetermined

    private let intervals = [15, 20, 30, 45, 60, 90, 120, 180, 240]

    var body: some View {
        NavigationStack {
            Form {
                if permission == .notDetermined {
                    Button("Allow reminders") {
                        Task {
                            await Reminders.requestPermission()
                            await updatePermission()
                        }
                    }
                } else if permission == .denied {
                    Section {
                        Button("Open iPhone Settings") { openSettings() }
                    } footer: {
                        Text("Notifications are turned off for this app, so reminders cannot appear.")
                    }
                }

                Section {
                    Toggle("Reminders", isOn: $controller.schedule.isEnabled)
                    Picker("Every", selection: $controller.schedule.intervalMinutes) {
                        ForEach(intervals, id: \.self) { Text(label($0)).tag($0) }
                    }
                    DatePicker("From", selection: time(\.startMinute), displayedComponents: .hourAndMinute)
                    DatePicker("Until", selection: time(\.endMinute), displayedComponents: .hourAndMinute)
                } footer: {
                    if controller.schedule.exceedsLimit {
                        Text("iOS limits how many reminders an app can set. Only the first \(ReminderSchedule.maxPerDay) of each day will arrive, so pick a longer interval.")
                            .foregroundStyle(.red)
                    } else {
                        Text("\(controller.schedule.slots.count) reminders a day")
                    }
                }

                Section {
                    Toggle("Stay on Lock Screen", isOn: $controller.keepOnLockScreen)
                    if !ActivityAuthorizationInfo().areActivitiesEnabled {
                        Button("Turn on Live Activities in Settings") { openSettings() }
                    }
                } footer: {
                    Text("Keeps the stopwatch on the Lock Screen between sessions. iOS removes it after about eight hours. Starting a session from the Lock Screen button or opening the app brings it back.")
                }
            }
            .navigationTitle("Reminders")
            .task(id: scenePhase) { await updatePermission() }
        }
    }

    private func updatePermission() async {
        permission = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }

    private func label(_ minutes: Int) -> String {
        switch minutes {
        case ..<60: "\(minutes) minutes"
        case 60: "Hour"
        default: "\((Double(minutes) / 60).formatted()) hours"
        }
    }

    private func time(_ field: WritableKeyPath<ReminderSchedule, Int>) -> Binding<Date> {
        Binding {
            let minute = controller.schedule[keyPath: field]
            return Calendar.current.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: .now) ?? .now
        } set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            controller.schedule[keyPath: field] = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        }
    }
}
