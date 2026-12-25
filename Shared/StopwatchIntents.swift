import AppIntents

// These conform to LiveActivityIntent, so iOS runs them inside the app's own
// process even when the button is in the widget. That is what allows a session
// to start from the Lock Screen and gives them access to the saved log.

struct StartStopwatchIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Start Posture Stopwatch"

    func perform() async throws -> some IntentResult {
        await SessionController.shared.start(from: .intent)
        return .result()
    }
}

struct StopStopwatchIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Stop Posture Stopwatch"

    func perform() async throws -> some IntentResult {
        await SessionController.shared.stop(from: .intent)
        return .result()
    }
}

struct ToggleStopwatchIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Start or Stop Posture Stopwatch"

    func perform() async throws -> some IntentResult {
        await SessionController.shared.toggle(from: .intent)
        return .result()
    }
}
