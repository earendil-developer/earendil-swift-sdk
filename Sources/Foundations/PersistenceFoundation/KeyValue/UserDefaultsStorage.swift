import Foundation

/// A ``KeyValueStorage`` backed by a `UserDefaults` instance.
///
/// Use this for non-secret preferences and small application state. For
/// tokens and credentials, prefer ``KeychainStorage``.
///
/// A `keyPrefix` scopes reads, writes, and ``removeAll()`` to a subset of
/// the underlying suite — safer than sharing `.standard` with the rest of
/// the app or with framework code that also writes to it.
///
/// ```swift
/// let storage = UserDefaultsStorage(
///     defaults: UserDefaults(suiteName: "group.io.acme.shared") ?? .standard,
///     keyPrefix: "session."
/// )
/// try await storage.setData(payload, forKey: "user") // stored as "session.user"
/// ```
public struct UserDefaultsStorage: KeyValueStorage, @unchecked Sendable {

    private let defaults: UserDefaults
    private let keyPrefix: String

    /// Create a storage backed by the given `UserDefaults` instance.
    ///
    /// - Parameters:
    ///   - defaults: The suite to read from and write to. Defaults to
    ///     `.standard`.
    ///   - keyPrefix: A string prepended to every key. Used to scope
    ///     ``removeAll()`` and ``allKeys()`` to values written by this
    ///     storage. Defaults to an empty prefix.
    public init(defaults: UserDefaults = .standard, keyPrefix: String = "") {
        self.defaults = defaults
        self.keyPrefix = keyPrefix
    }

    public func data(forKey key: String) async throws -> Data? {
        try validate(key)
        return defaults.data(forKey: prefixed(key))
    }

    public func setData(_ data: Data?, forKey key: String) async throws {
        try validate(key)
        if let data {
            defaults.set(data, forKey: prefixed(key))
        } else {
            defaults.removeObject(forKey: prefixed(key))
        }
    }

    public func remove(forKey key: String) async throws {
        try validate(key)
        defaults.removeObject(forKey: prefixed(key))
    }

    public func removeAll() async throws {
        for key in try await allKeys() {
            defaults.removeObject(forKey: prefixed(key))
        }
    }

    public func allKeys() async throws -> [String] {
        let representation = defaults.dictionaryRepresentation()
        guard !keyPrefix.isEmpty else {
            return Array(representation.keys)
        }
        return representation.keys.compactMap { key in
            guard key.hasPrefix(keyPrefix) else { return nil }
            return String(key.dropFirst(keyPrefix.count))
        }
    }

    private func prefixed(_ key: String) -> String {
        keyPrefix.isEmpty ? key : keyPrefix + key
    }

    private func validate(_ key: String) throws {
        if key.isEmpty {
            throw PersistenceFoundationError.invalidKey(key)
        }
    }
}
