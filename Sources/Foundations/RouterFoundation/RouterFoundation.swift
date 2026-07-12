import Foundation

/// # RouterFoundation
///
/// A business-logic-agnostic navigation coordinator for SwiftUI (iOS 26+, Swift 6).
///
/// The library provides:
/// - A generic ``Router`` observable driving `NavigationStack` + modal presentations.
/// - A composable ``RouterMiddleware`` pipeline (auth guards, analytics, logging, ...).
/// - Deep-link resolution via ``DeeplinkResolver``.
/// - SwiftUI integration through ``RouterHost`` and environment injection.
///
/// The consumer app defines its own `Route` enum (conforming to ``RouteRepresentable``)
/// and destination views — the library never encodes business logic.
public enum RouterFoundation {
    /// Semantic version of the library.
    public static let version = "1.0.0"
}
