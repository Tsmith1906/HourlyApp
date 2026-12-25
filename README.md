# Posture Stopwatch

An iPhone app for timing how long you can hold an upright posture.

- **Reminders** at an even interval between two times of day, repeated daily.
- **Stopwatch** you can start and stop from the Lock Screen.
- **History** with a chart, and an `.xlsx` export: one row per day, one column per session, in minutes. A second sheet has daily totals and averages.

## Get it onto an iPhone from Windows

1. Every push to `main` builds the app on a GitHub Mac and publishes it under **Releases**. Download `PostureStopwatch.ipa` from the newest one. Each release also has simulator screenshots.
2. Install it with [Sideloadly](https://sideloadly.io). Leave **Remove app extensions** off, because the widget is an extension.
3. If that file will not install, use `PostureStopwatch-no-app-group.ipa`. The widget's button should still work, but the widget cannot show the next reminder or the running time. The live stopwatch card can.
4. Open the app once and tap **Allow reminders** on the Reminders tab.

A free Apple account's install lasts 7 days. Reinstall with the same Apple account, over the old copy, to keep your log. Deleting the app deletes the log, so export first.

## Lock Screen

- **Live stopwatch card**: appears by itself after you open the app.
- **Widget under the clock**: touch and hold the Lock Screen, then Customize, Lock Screen, Add Widgets, Posture.
- **Corner button**: on the same screen, replace the flashlight or camera with Posture Stopwatch.

iOS ignores widget and card buttons until Face ID has unlocked the phone. You can stay on the Lock Screen; a glance is enough.

## Code

| Folder | Contents |
| --- | --- |
| `PostureCore` | Reminder times, session log and `.xlsx` writer. Runs and is tested without a Mac: `swift test`. |
| `Shared` | Code used by both the app and the widget. |
| `App` | The app's screens. |
| `Widget` | Lock Screen widget, live stopwatch and control button. |
