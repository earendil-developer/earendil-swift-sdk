//
//  AsyncContentPhase.swift
//  DesignComponents
//

/// The lifecycle phase of an async operation whose result should be rendered
/// by an ``AsyncContentView``.
///
/// Model a screen's state as an `AsyncContentPhase<Value>` and let the view
/// pick the appropriate rendering. The phases are the four that apply to *any*
/// value — scalar or collection. Emptiness is deliberately **not** a phase: it
/// is a property of a loaded collection, handled at render time by
/// ``AsyncContentView``'s convenience initialiser rather than polluting the
/// lifecycle of values (like a fetched `User`) that can never be "empty".
public enum AsyncContentPhase<Value> {
    /// Nothing has been requested yet — typically the initial state.
    case idle
    /// A load is in flight.
    case loading
    /// The load succeeded and produced ``value``.
    case loaded(Value)
    /// The load failed with the associated error.
    case failed(any Error)
}

extension AsyncContentPhase: Sendable where Value: Sendable {}

public extension AsyncContentPhase {
    /// True when a load is currently in flight.
    var isLoading: Bool {
        if case .loading = self { return true } else { return false }
    }

    /// The loaded value if the phase is ``loaded(_:)``, `nil` otherwise.
    var value: Value? {
        if case .loaded(let value) = self { return value } else { return nil }
    }

    /// The error if the phase is ``failed(_:)``, `nil` otherwise.
    var error: (any Error)? {
        if case .failed(let error) = self { return error } else { return nil }
    }
}
