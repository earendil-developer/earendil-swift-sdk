import Foundation
import Testing
import PersistenceFoundation
import RouterFoundation
@testable import RouterPersistence

@Suite("Crash-safe restore")
@MainActor
struct CrashSafeRestoreTests {

    private enum TestRoute: RouteRepresentable {
        case home
        case profile(id: String)
    }

    private static let stackKey = StorageKey<PersistedStack<TestRoute>>("test.safe.stack")

    private func makeStore() -> PersistenceStore {
        PersistenceStore(storage: InMemoryStorage())
    }

    private func makeOptions(
        maxCrashes: Int = 2,
        ttl: Duration? = nil
    ) -> CrashSafeRestoreOptions {
        CrashSafeRestoreOptions(
            launchMarkerKey: StorageKey<Bool>("test.safe.marker"),
            crashCounterKey: StorageKey<Int>("test.safe.counter"),
            maxConsecutiveCrashes: maxCrashes,
            stackTTL: ttl
        )
    }

    // MARK: - Happy path

    @Test("fresh install restores the persisted stack normally")
    func freshInstall() async throws {
        let store = makeStore()
        let options = makeOptions()
        try await store.save(PersistedStack(stack: [TestRoute.home, .profile(id: "1")]), for: Self.stackKey)

        let restored = try await Router<TestRoute>.restoreSafely(
            from: store,
            key: Self.stackKey,
            options: options
        )
        #expect(restored == [.home, .profile(id: "1")])
    }

    @Test("markLaunchStable clears the launch marker and crash counter")
    func markLaunchStableResets() async throws {
        let store = makeStore()
        let options = makeOptions()

        // Simulate a prior suspicious boot leaving artifacts behind.
        try await store.save(true, for: options.launchMarkerKey)
        try await store.save(1, for: options.crashCounterKey)

        await Router<TestRoute>.markLaunchStable(store: store, options: options)

        let marker = try await store.load(options.launchMarkerKey)
        let counter = try await store.load(options.crashCounterKey)
        #expect(marker == false)
        #expect(counter == 0)
    }

    // MARK: - Crash suspicion

    @Test("subsequent boot with the marker still set restores but bumps the counter")
    func suspiciousBootBumpsCounter() async throws {
        let store = makeStore()
        let options = makeOptions(maxCrashes: 3) // give room before flushing
        try await store.save(PersistedStack(stack: [TestRoute.home]), for: Self.stackKey)

        // Simulate a previous boot that crashed before markLaunchStable
        try await store.save(true, for: options.launchMarkerKey)

        let restored = try await Router<TestRoute>.restoreSafely(
            from: store,
            key: Self.stackKey,
            options: options
        )

        #expect(restored == [.home]) // still restored (budget not exhausted)
        let counter = try await store.load(options.crashCounterKey)
        #expect(counter == 1)
    }

    @Test("crash budget exhaustion flushes the persisted stack and returns empty")
    func exhaustedBudgetFlushes() async throws {
        let store = makeStore()
        let options = makeOptions(maxCrashes: 2)
        try await store.save(PersistedStack(stack: [TestRoute.home]), for: Self.stackKey)

        // Precondition: marker set (previous boot didn't stabilise) and
        // we've already crashed once — this boot will hit the budget.
        try await store.save(true, for: options.launchMarkerKey)
        try await store.save(1, for: options.crashCounterKey)

        let restored = try await Router<TestRoute>.restoreSafely(
            from: store,
            key: Self.stackKey,
            options: options
        )

        #expect(restored.isEmpty)
        let stillPersisted = try await store.load(Self.stackKey)
        #expect(stillPersisted == nil) // flushed
        let counter = try await store.load(options.crashCounterKey)
        #expect(counter == 0) // reset
    }

    // MARK: - TTL

    @Test("stack older than the TTL is rejected")
    func staleStackRejected() async throws {
        let store = makeStore()
        let options = makeOptions(ttl: .seconds(60))

        // Persist a stack with an artificially aged timestamp
        let aged = PersistedStack(
            stack: [TestRoute.home],
            savedAt: Date.now.addingTimeInterval(-120) // 2 minutes ago
        )
        try await store.save(aged, for: Self.stackKey)

        let restored = try await Router<TestRoute>.restoreSafely(
            from: store,
            key: Self.stackKey,
            options: options
        )
        #expect(restored.isEmpty)
    }

    @Test("stack within the TTL is accepted")
    func freshStackAccepted() async throws {
        let store = makeStore()
        let options = makeOptions(ttl: .seconds(3600))

        try await store.save(PersistedStack(stack: [TestRoute.home]), for: Self.stackKey)

        let restored = try await Router<TestRoute>.restoreSafely(
            from: store,
            key: Self.stackKey,
            options: options
        )
        #expect(restored == [.home])
    }

    // MARK: - Marker lifecycle

    @Test("restoreSafely sets the launch marker for the current boot")
    func markerSetOnRestore() async throws {
        let store = makeStore()
        let options = makeOptions()

        _ = try await Router<TestRoute>.restoreSafely(
            from: store,
            key: Self.stackKey,
            options: options
        )

        let marker = try await store.load(options.launchMarkerKey)
        #expect(marker == true)
    }
}
