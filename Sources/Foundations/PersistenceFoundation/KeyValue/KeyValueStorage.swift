import Foundation

/// The lowest-level abstraction in `PersistenceFoundation` — a `String`-keyed
/// blob store for raw `Data`.
///
/// Everything above (``PersistenceStore``, typed ``StorageKey`` accessors)
/// is built on top of this single protocol. Substitute a stub in tests to
/// observe reads and writes deterministically.
///
/// ```swift
/// struct StaticStorage: KeyValueStorage {
///     let payload: [String: Data]
///     func data(forKey key: String) async throws -> Data? { payload[key] }
///     func setData(_ data: Data?, forKey key: String) async throws {}
///     func remove(forKey key: String) async throws {}
///     func removeAll() async throws {}
///     func allKeys() async throws -> [String] { Array(payload.keys) }
/// }
/// ```
public protocol KeyValueStorage: Sendable {

    /// Read the raw bytes stored under `key`. Returns `nil` when the key is
    /// absent — throwing is reserved for real transport / backend failures.
    func data(forKey key: String) async throws -> Data?

    /// Write `data` under `key`, replacing any existing value. Passing `nil`
    /// removes the entry (equivalent to ``remove(forKey:)``).
    func setData(_ data: Data?, forKey key: String) async throws

    /// Remove the value stored at `key`. A no-op if no value exists.
    func remove(forKey key: String) async throws

    /// Remove every value owned by this storage. Scope is defined by the
    /// concrete implementation (a `UserDefaults` suite, a Keychain service,
    /// an in-memory dict…).
    func removeAll() async throws

    /// Return every key currently stored. Order is unspecified.
    func allKeys() async throws -> [String]
}
