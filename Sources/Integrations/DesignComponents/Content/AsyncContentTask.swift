//
//  AsyncContentTask.swift
//  DesignComponents
//

import SwiftUI

/// A self-driving companion to ``AsyncContentView``: give it an async
/// `operation` and it owns the resulting ``AsyncContentPhase`` for you —
/// running the load on appear, exposing a `reload`, and cancelling in-flight
/// work when the view disappears or a reload supersedes it.
///
/// Where ``AsyncContentView`` renders a phase you already hold (typically in an
/// `@Observable` view model), `AsyncContentTask` produces the phase itself.
/// It is the `AsyncImage(url:)` to ``AsyncContentView``'s `Image`: reach for it
/// on simple "fetch → render" screens with no dedicated view model. The content
/// closure receives both the current phase and a `reload` callback, so failure
/// states can offer a retry without any external plumbing:
///
/// ```swift
/// AsyncContentTask {
///     try await api.fetchArticles()
/// } content: { phase, reload in
///     switch phase {
///     case .idle, .loading:       ProgressView()
///     case .loaded(let articles): ArticleList(articles: articles)
///     case .failed(let error):    ErrorView(error, retry: reload)
///     }
/// }
/// ```
///
/// Rendering is delegated to ``AsyncContentView`` so there is a single dispatch
/// point across the two components.
public struct AsyncContentTask<Value, Content: View>: View {

    private let operation: () async throws -> Value
    @ViewBuilder private let content: (AsyncContentPhase<Value>, @escaping () -> Void) -> Content

    @State private var phase: AsyncContentPhase<Value> = .idle
    @State private var reloadToken = 0

    public init(
        operation: @escaping () async throws -> Value,
        @ViewBuilder content: @escaping (AsyncContentPhase<Value>, @escaping () -> Void) -> Content
    ) {
        self.operation = operation
        self.content = content
    }

    public var body: some View {
        AsyncContentView(phase: phase) { phase in
            content(phase) { reloadToken += 1 }
        }
        // `.task(id:)` runs the initial load and every reload, and cancels the
        // in-flight task automatically on disappear or when the token changes.
        .task(id: reloadToken) { await run() }
    }

    private func run() async {
        phase = .loading
        if let resolved = await Self.resolvedPhase(for: operation) {
            phase = resolved
        }
    }

    /// Runs `operation` and maps its outcome to a terminal phase.
    ///
    /// Returns `nil` when the work was cancelled — a superseding reload or a
    /// disappearance — signalling that the phase should be left untouched
    /// rather than transitioned to a stale `.loaded`/`.failed`.
    static func resolvedPhase(
        for operation: () async throws -> Value
    ) async -> AsyncContentPhase<Value>? {
        do {
            let value = try await operation()
            if Task.isCancelled { return nil }
            return .loaded(value)
        } catch is CancellationError {
            return nil
        } catch {
            if Task.isCancelled { return nil }
            return .failed(error)
        }
    }
}

public extension AsyncContentTask {

    /// Convenience initialiser mirroring ``AsyncContentView``'s per-phase form,
    /// with `reload` handed to the failure branch for retry.
    init<Idle: View, Loading: View, Loaded: View, Failed: View>(
        operation: @escaping () async throws -> Value,
        @ViewBuilder onIdle: @escaping () -> Idle,
        @ViewBuilder onLoading: @escaping () -> Loading,
        @ViewBuilder onLoaded: @escaping (Value) -> Loaded,
        @ViewBuilder onFailed: @escaping (any Error, @escaping () -> Void) -> Failed
    ) where Content == _ConditionalContent<_ConditionalContent<Idle, Loading>, _ConditionalContent<Loaded, Failed>> {
        self.init(operation: operation) { phase, reload in
            switch phase {
            case .idle: onIdle()
            case .loading: onLoading()
            case .loaded(let value): onLoaded(value)
            case .failed(let error): onFailed(error, reload)
            }
        }
    }
}
