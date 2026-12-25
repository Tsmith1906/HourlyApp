import AppIntents
import SwiftUI
import UserNotifications

@main
struct PostureApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var controller = SessionController.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(controller)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active else { return }
            Task { await controller.appBecameActive() }
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Reminders.registerCategories()
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse) async {
        let category = response.notification.request.content.categoryIdentifier
        switch response.actionIdentifier {
        case Reminders.startAction:
            await SessionController.shared.start(from: .notification)
        case Reminders.stopAction:
            await SessionController.shared.stop(from: .notification)
        case UNNotificationDefaultActionIdentifier where category == Reminders.reminderCategory:
            // Tapping the reminder itself opens the app and starts right away.
            await SessionController.shared.start(from: .app)
        default:
            break
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        // No reminder on top of the app while a session is already running.
        let running = await SessionController.shared.runningSince != nil
        return running ? [] : [.banner, .sound]
    }
}

/// Makes the stopwatch available to Siri, Shortcuts and the Action Button.
struct PostureShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: ToggleStopwatchIntent(),
                    phrases: ["Start or stop \(.applicationName)", "Toggle \(.applicationName)"],
                    shortTitle: "Start or Stop",
                    systemImageName: "stopwatch")
    }
}
