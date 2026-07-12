import Foundation
import Testing
@testable import PersistenceFoundation

@Suite("KeychainStorage")
struct KeychainStorageTests {

    private func makeStorage() -> KeychainStorage {
        KeychainStorage(
            service: "PersistenceFoundationTests." + UUID().uuidString,
            accessibility: .whenUnlocked
        )
    }

    @Test("Read after write returns the stored bytes")
    func readWriteRoundTrip() async throws {
        let storage = makeStorage()
        defer { Task { try? await storage.removeAll() } }

        let payload = Data("hunter2".utf8)
        try await storage.setData(payload, forKey: "token")

        #expect(try await storage.data(forKey: "token") == payload)
    }

    @Test("Writing twice under the same key updates the value")
    func writeReplacesExisting() async throws {
        let storage = makeStorage()
        defer { Task { try? await storage.removeAll() } }

        try await storage.setData(Data([0x01]), forKey: "k")
        try await storage.setData(Data([0x02, 0x03]), forKey: "k")

        #expect(try await storage.data(forKey: "k") == Data([0x02, 0x03]))
    }

    @Test("Missing key returns nil")
    func missingKeyReturnsNil() async throws {
        let storage = makeStorage()
        #expect(try await storage.data(forKey: "absent") == nil)
    }

    @Test("remove drops the entry")
    func removeDropsEntry() async throws {
        let storage = makeStorage()
        defer { Task { try? await storage.removeAll() } }

        try await storage.setData(Data([0x01]), forKey: "k")
        try await storage.remove(forKey: "k")

        #expect(try await storage.data(forKey: "k") == nil)
    }

    @Test("removeAll drops every entry in the service scope")
    func removeAllEmpties() async throws {
        let storage = makeStorage()

        try await storage.setData(Data([0x01]), forKey: "a")
        try await storage.setData(Data([0x02]), forKey: "b")

        try await storage.removeAll()

        #expect(try await storage.allKeys().isEmpty)
    }

    @Test("allKeys returns every stored account name")
    func allKeysListsAccounts() async throws {
        let storage = makeStorage()
        defer { Task { try? await storage.removeAll() } }

        try await storage.setData(Data([0x01]), forKey: "a")
        try await storage.setData(Data([0x02]), forKey: "b")

        let keys = Set(try await storage.allKeys())
        #expect(keys == Set(["a", "b"]))
    }

    @Test("Empty key throws invalidKey")
    func emptyKeyThrows() async throws {
        let storage = makeStorage()
        await #expect(throws: PersistenceFoundationError.invalidKey("")) {
            try await storage.setData(Data([0x01]), forKey: "")
        }
    }
}
