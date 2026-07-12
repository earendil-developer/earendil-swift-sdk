import Foundation
import Testing
@testable import PersistenceFoundation

@Suite("PersistenceStore")
struct PersistenceStoreTests {

    struct Session: Codable, Sendable, Equatable {
        let userID: String
        let token: String
        let expiresAt: Date
    }

    private static let sessionKey = StorageKey<Session>("session.current")

    private func fixtureSession() -> Session {
        Session(
            userID: "42",
            token: "tk_abcdef",
            expiresAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
    }

    @Test("save + load round-trips a Codable value")
    func roundTripsCodableValue() async throws {
        let storage = InMemoryStorage()
        let store = PersistenceStore(storage: storage)
        let session = fixtureSession()

        try await store.save(session, for: Self.sessionKey)
        let loaded = try await store.load(Self.sessionKey)

        #expect(loaded == session)
    }

    @Test("load returns nil when the key is absent")
    func loadReturnsNilForMissingKey() async throws {
        let store = PersistenceStore(storage: InMemoryStorage())
        let loaded = try await store.load(Self.sessionKey)
        #expect(loaded == nil)
    }

    @Test("remove drops the underlying entry")
    func removeDropsEntry() async throws {
        let store = PersistenceStore(storage: InMemoryStorage())

        try await store.save(fixtureSession(), for: Self.sessionKey)
        try await store.remove(Self.sessionKey)

        #expect(try await store.load(Self.sessionKey) == nil)
    }

    @Test("Corrupt bytes surface as decodingFailed")
    func corruptDataThrowsDecodingFailed() async throws {
        let storage = InMemoryStorage(initialValues: [
            Self.sessionKey.name: Data("not json".utf8)
        ])
        let store = PersistenceStore(storage: storage)

        await #expect(throws: PersistenceFoundationError.self) {
            _ = try await store.load(Self.sessionKey)
        }
    }

    @Test("Backend read errors propagate")
    func backendReadErrorPropagates() async throws {
        let storage = StubKeyValueStorage()
        await storage.setReadError(
            PersistenceFoundationError.keychainFailure(status: -25300, operation: "copy")
        )
        let store = PersistenceStore(storage: storage)

        await #expect(throws: PersistenceFoundationError.self) {
            _ = try await store.load(Self.sessionKey)
        }
    }

    @Test("save writes JSON bytes to the underlying storage")
    func saveWritesEncodedBytes() async throws {
        let storage = StubKeyValueStorage()
        let store = PersistenceStore(storage: storage)

        try await store.save(fixtureSession(), for: Self.sessionKey)

        let handled = await storage.handled
        #expect(handled.count == 1)
        #expect(handled[0].key == Self.sessionKey.name)
        if case .write(let data?) = handled[0].kind {
            #expect(!data.isEmpty)
        } else {
            Issue.record("Expected a write with non-nil data")
        }
    }
}
