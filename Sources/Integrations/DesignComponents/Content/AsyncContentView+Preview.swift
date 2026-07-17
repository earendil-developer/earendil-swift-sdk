//
//  AsyncContentView+Preview.swift
//  DesignComponents
//

#if DEBUG && !os(watchOS)
import SwiftUI

private struct AsyncContentViewPreview: View {

    /// What the next simulated load should resolve to.
    private enum Outcome: String, CaseIterable, Identifiable {
        case success, empty, failure
        var id: String { rawValue }
    }

    @State private var phase: AsyncContentPhase<[String]> = .idle
    @State private var outcome: Outcome = .success
    @State private var itemCount: Int = 3
    @State private var loadTask: Task<Void, Never>?

    // MARK: Body

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                controls
                Divider()
                demo
                Divider()
                debugRow
            }
            .padding(.horizontal)
            .navigationTitle("AsyncContentView")
            .navigationBarTitleDisplayMode(.inline)
        }
        .task { await load() }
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

            HStack {
                Button("Load", systemImage: "arrow.clockwise") { reload() }
                    .buttonStyle(.borderedProminent)
                Spacer()
                if outcome == .success {
                    Stepper("Items: \(itemCount)", value: $itemCount, in: 0...20)
                }
            }
        }
    }

    // MARK: Demo — every phase is drawn explicitly at the call site

    private var demo: some View {
        AsyncContentView(phase: phase) { phase in
            switch phase {
            case .idle:
                ContentUnavailableView("Tap Load to begin", systemImage: "hand.tap")
            case .loading:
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

    }

    // MARK: Debug row — exercises the phase accessors

    private var debugRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Phase accessors").font(.caption).foregroundStyle(.secondary)
            Text("isLoading: \(phase.isLoading ? "true" : "false")")
            Text("value: \(phase.value.map { "\($0.count) items" } ?? "nil")")
            Text("error: \(phase.error?.localizedDescription ?? "nil")")
        }
        .font(.footnote.monospaced())
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Simulated loading

    private func reload() {
        loadTask?.cancel()
        loadTask = Task { await load() }
    }

    private func load() async {
        phase = .loading
        try? await Task.sleep(for: .milliseconds(1200))
        guard !Task.isCancelled else { return }

        switch outcome {
        case .success:
            phase = .loaded((0..<itemCount).map { "Item \($0 + 1)" })
        case .empty:
            phase = .loaded([])
        case .failure:
            phase = .failed(PreviewError.offline)
        }
    }
}

// MARK: - Helpers

private enum PreviewError: LocalizedError {
    case offline
    var errorDescription: String? { "You appear to be offline." }
}

#Preview {
    AsyncContentViewPreview()
}
#endif
