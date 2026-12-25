import Charts
import PostureCore
import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var controller: SessionController
    @State private var editing: PostureSession?
    @State private var export: ExportFile?
    @State private var exportError: String?

    private struct ExportFile: Identifiable {
        let url: URL
        var id: URL { url }
    }

    var body: some View {
        let days = controller.log.days
        NavigationStack {
            List {
                if days.count > 1 {
                    Section("Average session, in minutes") { chart(days) }
                }
                ForEach(days.reversed()) { day in
                    Section {
                        ForEach(Array(day.sessions.enumerated()), id: \.element.id) { index, session in
                            Button { editing = session } label: { row(index, session) }
                                .tint(.primary)
                                .swipeActions {
                                    Button("Delete", role: .destructive) { controller.delete(session) }
                                }
                        }
                    } header: {
                        HStack {
                            Text(DayKey.date(from: day.day) ?? .now, format: .dateTime.weekday().day().month())
                            Spacer()
                            Text("Total \(formatDuration(day.total))")
                        }
                    }
                }
            }
            .overlay {
                if days.isEmpty {
                    ContentUnavailableView("No sessions yet", systemImage: "stopwatch",
                                           description: Text("Finished sessions show up here."))
                }
            }
            .navigationTitle("History")
            .toolbar {
                Button("Export", systemImage: "square.and.arrow.up") {
                    do { export = ExportFile(url: try controller.exportSpreadsheet()) }
                    catch { exportError = error.localizedDescription }
                }
                .disabled(days.isEmpty)
            }
            .sheet(item: $export) { ShareSheet(url: $0.url).presentationDetents([.medium, .large]) }
            .sheet(item: $editing) { EditSessionView(session: $0).presentationDetents([.medium]) }
            .alert("Export failed", isPresented: .constant(exportError != nil)) {
                Button("OK") { exportError = nil }
            } message: {
                Text(exportError ?? "")
            }
        }
    }

    private func row(_ index: Int, _ session: PostureSession) -> some View {
        HStack {
            Text("Session \(index + 1)")
            Text(session.start, format: .dateTime.hour().minute()).foregroundStyle(.secondary)
            Spacer()
            Text(formatDuration(session.duration)).monospacedDigit()
        }
    }

    private func chart(_ days: [DayRecord]) -> some View {
        Chart(days) { day in
            LineMark(x: .value("Day", DayKey.date(from: day.day) ?? .now, unit: .day),
                     y: .value("Minutes", day.average / 60))
            PointMark(x: .value("Day", DayKey.date(from: day.day) ?? .now, unit: .day),
                      y: .value("Minutes", day.average / 60))
        }
        .foregroundStyle(.teal)
        .frame(height: 180)
        .padding(.vertical, 8)
    }
}

/// Corrects a session, for example when the stopwatch was left running.
private struct EditSessionView: View {
    let session: PostureSession
    @EnvironmentObject private var controller: SessionController
    @Environment(\.dismiss) private var dismiss
    @State private var minutes: Int
    @State private var seconds: Int

    init(session: PostureSession) {
        self.session = session
        let total = Int(session.duration.rounded())
        _minutes = State(initialValue: total / 60)
        _seconds = State(initialValue: total % 60)
    }

    var body: some View {
        NavigationStack {
            HStack(spacing: 0) {
                Picker("Minutes", selection: $minutes) {
                    ForEach(0...max(240, minutes), id: \.self) { Text("\($0) min").tag($0) }
                }
                Picker("Seconds", selection: $seconds) {
                    ForEach(0..<60, id: \.self) { Text("\($0) sec").tag($0) }
                }
            }
            .pickerStyle(.wheel)
            .navigationTitle("Edit session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        controller.setDuration(TimeInterval(minutes * 60 + seconds), for: session)
                        dismiss()
                    }
                    .disabled(minutes == 0 && seconds == 0)
                }
            }
        }
    }
}

private struct ShareSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
