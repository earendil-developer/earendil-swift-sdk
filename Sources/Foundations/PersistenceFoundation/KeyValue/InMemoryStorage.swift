import Foundation

/// An in-memory ``KeyValueStorage`` backed by an actor-guarded dictionary.
///
/// Ideal both as a default for previews / SwiftUI development and as the
/// go-to seam for unit tests that need a real (not stubbed) storage but
/// don't want to touch the Keychain or `UserDefaults`.
///
/// ```swift
/// let storage = InMemoryStorage()
/// try await storage.setData(Data([0x01, 0x02]), forKey: "flag")
/// let value = try await storage.data(forKey: "flag") // Data([0x01, 0x02])
/// ```
public actor InMemoryStorage: KeyValueStorage {

    private var storage: [String: Data]

    /// Create an empty in-memory storage, or seed it with initial key/value
    /// pairs.
    public init(initialValues: [String: Data] = [:]) {
        self.storage = initialValues
    }

    public func data(forKey key: String) async throws -> Data? {
        storage[key]
    }

    public func setData(_ data: Data?, forKey key: String) async throws {
        if let data {
            storage[key] = data
        } else {
            storage.removeValue(forKey: key)
        }
    }

    public func remove(forKey key: String) async throws {
        storage.removeValue(forKey: key)
    }

    public func removeAll() async throws {
        storage.removeAll()
    }

    public func allKeys() async throws -> [String] {
        Array(storage.keys)
    }
}
