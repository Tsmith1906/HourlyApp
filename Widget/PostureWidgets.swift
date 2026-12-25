import AppIntents
import SwiftUI
import WidgetKit

@main
struct PostureWidgets: WidgetBundle {
    var body: some Widget {
        LockScreenWidget()
        StopwatchActivityWidget()
        StopwatchControl()
    }
}

/// A button for Control Center, or for the bottom corners of the Lock Screen.
struct StopwatchControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "PostureControl") {
            ControlWidgetButton(action: ToggleStopwatchIntent()) {
                Label("Posture", systemImage: "stopwatch")
            }
        }
        .displayName("Posture Stopwatch")
        .description("Starts or stops a posture session.")
    }
}
