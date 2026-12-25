import SwiftUI

struct RootView: View {
    enum Screen: String { case stopwatch, history, reminders }

    @EnvironmentObject private var controller: SessionController
    @State private var screen: Screen = .stopwatch

    var body: some View {
        TabView(selection: $screen) {
            StopwatchView()
                .tabItem { Label("Stopwatch", systemImage: "stopwatch") }
                .tag(Screen.stopwatch)
            HistoryView()
                .tabItem { Label("History", systemImage: "chart.line.uptrend.xyaxis") }
                .tag(Screen.history)
            RemindersView()
                .tabItem { Label("Reminders", systemImage: "bell") }
                .tag(Screen.reminders)
        }
        .tint(.teal)
        #if DEBUG
        .onAppear {
            // Example: -sampleData YES -screen history
            let defaults = UserDefaults.standard
            if defaults.bool(forKey: "sampleData") { controller.loadSampleData() }
            if let name = defaults.string(forKey: "screen"), let wanted = Screen(rawValue: name) { screen = wanted }
        }
        #endif
    }
}
