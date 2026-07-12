import Foundation

/// The contract every app-defined route must satisfy.
///
/// A route is a lightweight, value-typed identifier for a destination in the
/// navigation graph. It carries just enough information (identifiers, parameters)
/// for a destination view to render itself — never the view itself, never the
/// dependencies it needs to fetch data. Keeping routes as plain values ensures
/// they are `Hashable` (for `NavigationStack`), `Sendable` (safe across actors),
/// and `Codable` (state restoration, deep-link round-trips).
///
/// ```swift
/// enum AppRoute: RouteRepresentable {
///     case home
///     case profile(userID: String)
///     case settings
/// }
/// ```
public protocol RouteRepresentable: Hashable, Sendable, Codable {}
