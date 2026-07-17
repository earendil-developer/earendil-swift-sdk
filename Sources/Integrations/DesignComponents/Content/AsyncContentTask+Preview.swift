//
//  AsyncContentTask+Preview.swift
//  DesignComponents
//

#if DEBUG && !os(watchOS)
import SwiftUI

private struct AsyncContentTaskPreview: View {

    /// What the next simulated load should resolve to.
    private enum Outcome: String, CaseIterable, Identifiable {
        case success, empty, failure
        var id: String { rawValue }
    }

    @State private var outcome: Outcome = .success
    @State private var itemCount: Int = 3

    // MARK: Body

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                controls
                Divider()
                demo
            }
            .padding(.horizontal)
            .navigationTitle("AsyncContentTask")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    // MARK: Controls

    private var controls: some View {
        VStack(spacing: 12) {
            Picker("Outcome", selection: $outcome) {
                Text("Success").tag(Outcome.success)
                Text("Empty").tag(Outcome.empty)
                Text("Failure").tag(Outcome.failure)
            }
            .pickerStyle(.segmented)

            if outcome == .success {
                Stepper("Items: \(itemCount)", value: $itemCount, in: 0...20)
            }
        }
    }

    // MARK: Demo — no @State phase, no Task, no reload plumbing

    private var demo: some View {
        // `id:` restarts the task when the controls change, so tweaking the
        // outcome re-runs the load — exactly like a fresh screen would.
        AsyncContentTask {
            try await load()
        } content: { phase, reload in
            switch phase {
            case .idle, .loading:
                ProgressView("Loading…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .loaded(let items) where items.isEmpty:
                ContentUnavailableView(
                    "No items",
                    systemImage: "tray",
                    description: Text("The loaded collection is empty.")
                )
            case .loaded(let items):
                List(items, id: \.self) { Text($0) }
            case .failed(let error):
                VStack(spacing: 12) {
                    Image(systemName: "wifi.slash").font(.largeTitle)
                    Text(error.localizedDescription)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button("Retry") { reload() }
                        .buttonStyle(.bordered)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .id("\(outcome.rawValue)-\(itemCount)")
    }

    // MARK: Simulated loading

    private func load() async throws -> [String] {
        try await Task.sleep(for: .milliseconds(1200))
        switch outcome {
        case .success: return (0..<itemCount).map { "Item \($0 + 1)" }
        case .empty:   return []
        case .failure: throw PreviewError.offline
        }
    }
}

// MARK: - Helpers

private enum PreviewError: LocalizedError {
    case offline
    var errorDescription: String? { "You appear to be offline." }
}

#Preview {
    AsyncContentTaskPreview()
}
#endif
