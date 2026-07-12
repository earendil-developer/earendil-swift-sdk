import Foundation

/// A phantom-typed key used to load and save values through a
/// ``PersistenceStore``.
///
/// Attaching the value type to the key gives you compile-time checked
/// round-trips without threading generics through every call site:
///
/// ```swift
/// extension StorageKey where Value == Session {
///     static let currentSession = StorageKey<Session>("session.current")
/// }
///
/// try await store.save(session, for: .currentSession)
/// let session: Session? = try await store.load(.currentSession)
/// ```
public struct StorageKey<Value: Codable & Sendable>: Sendable, Hashable {

    /// The raw string identifier passed to the underlying ``KeyValueStorage``.
    public let name: String

    /// Create a typed key. The `name` is used verbatim by the backing
    /// storage — namespace it (e.g. `"auth.token"`) rather than relying on
    /// the storage to add prefixes.
    public init(_ name: String) {
        self.name = name
    }
}
