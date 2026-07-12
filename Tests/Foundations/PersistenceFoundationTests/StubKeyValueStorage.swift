import Foundation
@testable import PersistenceFoundation

/// A deterministic ``KeyValueStorage`` used by tests.
///
/// Behaves like ``InMemoryStorage`` for the happy path but supports
/// per-operation error injection so tests can exercise the failure branches
/// of ``PersistenceStore`` without touching a real backend.
actor StubKeyValueStorage: KeyValueStorage {

    struct Handled: Sendable, Equatable {
        enum Kind: Sendable, Equatable {
            case read
            case write(Data?)
            case remove
            case removeAll
            case allKeys
        }
        let kind: Kind
        let key: String?
    }

    private var store: [String: Data]
    private var _handled: [Handled] = []
    private var readError: Error?
    private var writeError: Error?

    init(initialValues: [String: Data] = [:]) {
        self.store = initialValues
    }

    func setReadError(_ error: Error?) {
        readError = error
    }

    func setWriteError(_ error: Error?) {
        writeError = error
    }

    var handled: [Handled] { _handled }

    func data(forKey key: String) async throws -> Data? {
        _handled.append(Handled(kind: .read, key: key))
        if let readError { throw readError }
        return store[key]
    }

    func setData(_ data: Data?, forKey key: String) async throws {
        _handled.append(Handled(kind: .write(data), key: key))
        if let writeError { throw writeError }
        if let data {
            store[key] = data
        } else {
            store.removeValue(forKey: key)
        }
    }

    func remove(forKey key: String) async throws {
        _handled.append(Handled(kind: .remove, key: key))
        if let writeError { throw writeError }
        store.removeValue(forKey: key)
    }

    func removeAll() async throws {
        _handled.append(Handled(kind: .removeAll, key: nil))
        if let writeError { throw writeError }
        store.removeAll()
    }

    func allKeys() async throws -> [String] {
        _handled.append(Handled(kind: .allKeys, key: nil))
        if let readError { throw readError }
        return Array(store.keys)
    }
}
