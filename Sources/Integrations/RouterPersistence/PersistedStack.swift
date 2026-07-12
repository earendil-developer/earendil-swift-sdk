import Foundation
import RouterFoundation

/// The on-disk envelope written by ``StatePersistingMiddleware``.
///
/// Wrapping the raw stack in a typed envelope buys three properties that
/// pay off for real production apps:
///
/// - **Staleness detection** — the ``savedAt`` timestamp lets
///   ``Router/restoreSafely(from:key:options:)`` reject a stack that is
///   older than the configured TTL.
/// - **Forward compatibility** — the enveloping type can grow new fields
///   (schema version, feature flags snapshot, ...) without changing the
///   ``StorageKey`` at call sites.
/// - **Explicit intent at the storage boundary** — a `StorageKey<[Route]>`
///   could point at anything Codable; `StorageKey<PersistedStack<Route>>`
///   only accepts stacks written by this library.
public struct PersistedStack<Route: RouteRepresentable>: Codable, Sendable, Hashable {

    public let stack: [Route]
    public let savedAt: Date

    public init(stack: [Route], savedAt: Date = .now) {
        self.stack = stack
        self.savedAt = savedAt
    }
}
