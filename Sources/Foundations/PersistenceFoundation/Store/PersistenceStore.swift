import Foundation
import LoggingKernel

/// A typed persistence façade built on top of a raw ``KeyValueStorage``.
///
/// `PersistenceStore` wraps a `KeyValueStorage`, applies JSON encoding and
/// decoding, and exposes a small, type-checked API keyed by ``StorageKey``.
/// It plays the same role that `RESTClient` plays over `NetworkClient` in
/// `NetworkFoundation`: the underlying storage stays generic, while the
/// façade handles the ergonomics.
///
/// ```swift
/// struct Session: Codable, Sendable { let userID: String; let token: String }
///
/// extension StorageKey where Value == Session {
///     static let currentSession = StorageKey<Session>("session.current")
/// }
///
/// let store = PersistenceStore(storage: KeychainStorage(service: "io.acme.app"))
///
/// try await store.save(Session(userID: "42", token: "…"), for: .currentSession)
/// let session = try await store.load(.currentSession)
/// ```
public actor PersistenceStore {

    private let storage: any KeyValueStorage
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private let logger: Logger

    /// Create a store backed by any ``KeyValueStorage``.
    ///
    /// - Parameters:
    ///   - storage: The underlying key-value backend.
    ///   - encoder: JSON encoder used for every ``save(_:for:)`` call.
    ///     Defaults to ISO8601 dates.
    ///   - decoder: JSON decoder used for every ``load(_:)`` call.
    ///     Defaults to ISO8601 dates.
    public init(
        storage: any KeyValueStorage,
        encoder: JSONEncoder = PersistenceStore.defaultEncoder(),
        decoder: JSONDecoder = PersistenceStore.defaultDecoder(),
        logger: Logger = Logger(label: "PersistenceFoundation")
    ) {
        self.storage = storage
        self.encoder = encoder
        self.decoder = decoder
        self.logger = logger
    }

    /// Load the value stored under `key`, or `nil` if the key is absent.
    ///
    /// Throws ``PersistenceFoundationError/decodingFailed(key:reason:)`` if
    /// the stored bytes cannot be decoded as `T`, and forwards any error
    /// thrown by the underlying storage.
    public func load<T>(_ key: StorageKey<T>) async throws -> T? {
        guard let data = try await storage.data(forKey: key.name) else {
            return nil
        }
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            logger.error(
                "Failed to decode stored value",
                metadata: ["key": key.name, "error": String(describing: error)]
            )
            throw PersistenceFoundationError.decodingFailed(
                key: key.name,
                reason: String(describing: error)
            )
        }
    }

    /// Encode `value` and write it under `key`, replacing any existing
    /// entry.
    ///
    /// Throws ``PersistenceFoundationError/encodingFailed(key:reason:)`` if
    /// the value cannot be encoded, and forwards any error thrown by the
    /// underlying storage.
    public func save<T>(_ value: T, for key: StorageKey<T>) async throws {
        let data: Data
        do {
            data = try encoder.encode(value)
        } catch {
            logger.error(
                "Failed to encode value for storage",
                metadata: ["key": key.name, "error": String(describing: error)]
            )
            throw PersistenceFoundationError.encodingFailed(
                key: key.name,
                reason: String(describing: error)
            )
        }
        try await storage.setData(data, forKey: key.name)
    }

    /// Remove the value stored at `key`, if any.
    public func remove<T>(_ key: StorageKey<T>) async throws {
        try await storage.remove(forKey: key.name)
    }

    /// The default `JSONEncoder` used by ``PersistenceStore`` — ISO8601
    /// dates, no output formatting.
    public static func defaultEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    /// The default `JSONDecoder` used by ``PersistenceStore`` — ISO8601
    /// dates.
    public static func defaultDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
