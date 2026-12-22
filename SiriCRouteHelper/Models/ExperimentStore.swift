import Foundation
import SiriCRouteCore

/// Persists ExperimentState as JSON in the app Documents directory.
/// No network, no MobileGestalt writes anywhere in this app.
final class ExperimentStore: ObservableObject {
    @Published var state: ExperimentState {
        didSet { scheduleSave() }
    }
    /// Last imported Gestalt inspection; kept in memory, summarized in report.
    @Published var gestaltInspection: GestaltPlist.Inspection?
    @Published var gestaltReadError: String?

    private let fileURL: URL
    private var saveWorkItem: DispatchWorkItem?

    init() {
        let documents = FileManager.default.urls(
            for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        fileURL = documents.appendingPathComponent("experiment-state.json")
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(ExperimentState.self, from: data) {
            state = decoded
        } else {
            state = ExperimentState()
        }
    }

    /// Debounced: TextField bindings mutate state per keystroke; writing
    /// the whole JSON (incl. last log markdown) each time is wasteful.
    private func scheduleSave() {
        saveWorkItem?.cancel()
        let snapshot = state
        let url = fileURL
        let work = DispatchWorkItem {
            guard let data = try? JSONEncoder().encode(snapshot) else { return }
            try? data.write(to: url, options: [.atomic])
        }
        saveWorkItem = work
        DispatchQueue.global(qos: .utility)
            .asyncAfter(deadline: .now() + 0.5, execute: work)
    }

    /// Flush immediately (call before sharing a report / leaving a group).
    func saveNow() {
        saveWorkItem?.cancel()
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: fileURL, options: [.atomic])
    }

    func binding(forGroup id: String) -> ExperimentState.GroupRecord {
        state.groupRecords[id] ?? ExperimentState.GroupRecord()
    }

    func updateGroup(_ id: String, _ mutate: (inout ExperimentState.GroupRecord) -> Void) {
        var record = binding(forGroup: id)
        mutate(&record)
        record.updatedAt = ISO8601DateFormatter().string(from: Date())
        state.groupRecords[id] = record
    }
}
