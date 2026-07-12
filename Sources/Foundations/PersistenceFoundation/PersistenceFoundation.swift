/// # PersistenceFoundation
///
/// A client-agnostic foundation library for local persistence on Apple
/// platforms.
///
/// `PersistenceFoundation` exposes a small, protocol-oriented storage stack
/// that mirrors the shape of `NetworkFoundation`:
///
/// - ``KeyValueStorage`` is the lowest-level abstraction — raw `Data` in,
///   raw `Data` out, keyed by `String`. Ship a real backend
///   (``UserDefaultsStorage``, ``KeychainStorage``) or ``InMemoryStorage``
///   for tests.
/// - ``PersistenceStore`` sits on top and turns a `KeyValueStorage` into a
///   typed façade for `Codable` values, keyed by a phantom-typed
///   ``StorageKey``.
///
/// ## Quickstart
///
/// ```swift
/// import PersistenceFoundation
///
/// struct Session: Codable, Sendable { let userID: String; let token: String }
///
/// extension StorageKey where Value == Session {
///     static let currentSession = StorageKey<Session>("session.current")
/// }
///
/// let store = PersistenceStore(
///     storage: KeychainStorage(service: "io.acme.app")
/// )
///
/// try await store.save(Session(userID: "42", token: "…"), for: .currentSession)
/// let session = try await store.load(.currentSession)
/// ```
public enum PersistenceFoundation {
    /// The current PersistenceFoundation package version.
    public static let version = "1.0.0"
}
