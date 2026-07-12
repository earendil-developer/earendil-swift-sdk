import Foundation
import Testing
@testable import PersistenceFoundation

@Suite("InMemoryStorage")
struct InMemoryStorageTests {

    @Test("Read after write returns the stored bytes")
    func readWriteRoundTrip() async throws {
        let storage = InMemoryStorage()
        let payload = Data([0x01, 0x02, 0x03])

        try await storage.setData(payload, forKey: "flag")
        let value = try await storage.data(forKey: "flag")

        #expect(value == payload)
    }

    @Test("Reading a missing key returns nil")
    func missingKeyReturnsNil() async throws {
        let storage = InMemoryStorage()
        let value = try await storage.data(forKey: "missing")
        #expect(value == nil)
    }

    @Test("Writing nil removes the entry")
    func writingNilRemoves() async throws {
        let storage = InMemoryStorage(initialValues: ["k": Data([0x01])])
        try await storage.setData(nil, forKey: "k")
        let value = try await storage.data(forKey: "k")
        #expect(value == nil)
    }

    @Test("remove(forKey:) drops the entry")
    func removeDropsEntry() async throws {
        let storage = InMemoryStorage(initialValues: ["k": Data([0x01])])
        try await storage.remove(forKey: "k")
        #expect(try await storage.data(forKey: "k") == nil)
    }

    @Test("removeAll empties the storage")
    func removeAllEmpties() async throws {
        let storage = InMemoryStorage(initialValues: [
            "a": Data([0x01]),
            "b": Data([0x02])
        ])
        try await storage.removeAll()
        #expect(try await storage.allKeys().isEmpty)
    }

    @Test("allKeys returns every stored key")
    func allKeysReturnsAll() async throws {
        let storage = InMemoryStorage(initialValues: [
            "a": Data([0x01]),
            "b": Data([0x02])
        ])
        let keys = try await storage.allKeys()
        #expect(Set(keys) == Set(["a", "b"]))
    }
}
