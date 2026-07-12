//
//  AsyncContentView.swift
//  DesignComponents
//

import SwiftUI

/// Renders a view for the current ``AsyncContentPhase`` of a value. A thin,
/// fully-typed dispatcher (à la `AsyncImage`): the `@ViewBuilder` closure
/// receives the phase and returns what to draw — you decide every state, no
/// built-in defaults, no `AnyView`.
///
/// ```swift
/// AsyncContentView(phase: viewModel.phase) { phase in
///     switch phase {
///     case .idle, .loading:       ProgressView()
///     case .loaded(let articles): ArticleList(articles: articles)
///     case .failed(let error):    ErrorView(error) { await viewModel.reload() }
///     }
/// }
/// ```
public struct AsyncContentView<Value, Content: View>: View {

    let phase: AsyncContentPhase<Value>
    @ViewBuilder let content: (AsyncContentPhase<Value>) -> Content

    public init(
        phase: AsyncContentPhase<Value>,
        @ViewBuilder content: @escaping (AsyncContentPhase<Value>) -> Content
    ) {
        self.phase = phase
        self.content = content
    }

    
    
    public var body: some View {
        content(phase)
    }
}


public extension AsyncContentView {
    
    init<Idle: View, Loading: View, Loaded: View, Failed: View>(
        phase: AsyncContentPhase<Value>,
        @ViewBuilder _ idle: @escaping () -> Idle,
        @ViewBuilder onLoading: @escaping () -> Loading,
        @ViewBuilder onLoaded: @escaping (Value) -> Loaded,
        @ViewBuilder onFailed: @escaping (any Error) -> Failed
    ) where Content == _ConditionalContent<_ConditionalContent<Idle, Loading>, _ConditionalContent<Loaded, Failed>> {
        self.init(phase: phase) { phase in
            switch phase {
            case .idle: idle()
            case .loading: onLoading()
            case .loaded(let value): onLoaded(value)
            case .failed(let error): onFailed(error)
            }
        }
    }
    
}
