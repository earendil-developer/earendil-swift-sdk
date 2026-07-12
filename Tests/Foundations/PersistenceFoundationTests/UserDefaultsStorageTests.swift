import Foundation
import Testing
@testable import PersistenceFoundation

@Suite("UserDefaultsStorage")
struct UserDefaultsStorageTests {

    private func makeStorage(prefix: String = "") -> (UserDefaultsStorage, UserDefaults, String) {
        let suiteName = "PersistenceFoundationTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suiteName)!
        let storage = UserDefaultsStorage(defaults: defaults, keyPrefix: prefix)
        return (storage, defaults, suiteName)
    }

    private func teardown(defaults: UserDefaults, suiteName: String) {
        defaults.removePersistentDomain(forName: suiteName)
    }

    @Test("Read after write returns the stored bytes")
    func readWriteRoundTrip() async throws {
        let (storage, defaults, suite) = makeStorage()
        defer { teardown(defaults: defaults, suiteName: suite) }

        let payload = Data([0xAA, 0xBB])
        try await storage.setData(payload, forKey: "k")
        #expect(try await storage.data(forKey: "k") == payload)
    }

    @Test("Missing key returns nil")
    func missingKeyReturnsNil() async throws {
        let (storage, defaults, suite) = makeStorage()
        defer { teardown(defaults: defaults, suiteName: suite) }

        #expect(try await storage.data(forKey: "absent") == nil)
    }

    @Test("Key prefix scopes reads and writes")
    func prefixNamespacesWrites() async throws {
        let (storage, defaults, suite) = makeStorage(prefix: "auth.")
        defer { teardown(defaults: defaults, suiteName: suite) }

        try await storage.setData(Data([0x01]), forKey: "token")
        #expect(defaults.data(forKey: "auth.token") == Data([0x01]))
        #expect(defaults.data(forKey: "token") == nil)
    }

    @Test("allKeys returns unprefixed keys under the prefix scope")
    func allKeysStripsPrefix() async throws {
        let (storage, defaults, suite) = makeStorage(prefix: "auth.")
        defer { teardown(defaults: defaults, suiteName: suite) }

        try await storage.setData(Data([0x01]), forKey: "a")
        try await storage.setData(Data([0x02]), forKey: "b")
        defaults.set(Data([0xFF]), forKey: "outside")

        let keys = Set(try await storage.allKeys())
        #expect(keys == Set(["a", "b"]))
    }

    @Test("removeAll only removes keys under the prefix scope")
    func removeAllRespectsScope() async throws {
        let (storage, defaults, suite) = makeStorage(prefix: "auth.")
        defer { teardown(defaults: defaults, suiteName: suite) }

        try await storage.setData(Data([0x01]), forKey: "a")
        defaults.set(Data([0xFF]), forKey: "outside")

        try await storage.removeAll()

        #expect(try await storage.allKeys().isEmpty)
        #expect(defaults.data(forKey: "outside") == Data([0xFF]))
    }

    @Test("Empty key throws invalidKey")
    func emptyKeyThrows() async throws {
        let (storage, defaults, suite) = makeStorage()
        defer { teardown(defaults: defaults, suiteName: suite) }

        await #expect(throws: PersistenceFoundationError.invalidKey("")) {
            try await storage.setData(Data([0x01]), forKey: "")
        }
    }
}
