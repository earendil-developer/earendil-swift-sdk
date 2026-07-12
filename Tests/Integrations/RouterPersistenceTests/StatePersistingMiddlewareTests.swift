import Foundation
import Testing
import PersistenceFoundation
import RouterFoundation
@testable import RouterPersistence

@Suite("State persisting middleware")
@MainActor
struct StatePersistingMiddlewareTests {

    private enum TestRoute: RouteRepresentable {
        case home
        case profile(id: String)
        case settings
    }

    private static let stackKey = StorageKey<PersistedStack<TestRoute>>("test.router.stack")

    private func makeStore() -> PersistenceStore {
        PersistenceStore(storage: InMemoryStorage())
    }

    // MARK: - Save path

    @Test("push persists the resulting stack")
    func pushPersists() async throws {
        let store = makeStore()
        let middleware = StatePersistingMiddleware<TestRoute>(store: store, key: Self.stackKey)
        let router = Router<TestRoute>(middlewares: [middleware])

        try await router.push(.profile(id: "42"))

        try await Task.sleep(for: .milliseconds(20))
        let saved = try await store.load(Self.stackKey)
        #expect(saved?.stack == [.profile(id: "42")])
    }

    @Test("setStack persists the full replacement")
    func setStackPersists() async throws {
        let store = makeStore()
        let middleware = StatePersistingMiddleware<TestRoute>(store: store, key: Self.stackKey)
        let router = Router<TestRoute>(middlewares: [middleware])

        try await router.setStack([.home, .settings])

        try await Task.sleep(for: .milliseconds(20))
        let saved = try await store.load(Self.stackKey)
        #expect(saved?.stack == [.home, .settings])
    }

    @Test("modal presentation does not touch the persisted stack")
    func modalDoesNotPersist() async throws {
        let store = makeStore()
        try await store.save(PersistedStack(stack: [TestRoute.home]), for: Self.stackKey)

        let middleware = StatePersistingMiddleware<TestRoute>(store: store, key: Self.stackKey)
        let router = Router<TestRoute>(
            initialStack: [.home],
            middlewares: [middleware]
        )

        try await router.present(.settings, as: .sheet())

        try await Task.sleep(for: .milliseconds(20))
        let saved = try await store.load(Self.stackKey)
        #expect(saved?.stack == [.home])
    }

    // MARK: - Restore (unsafe)

    @Test("Router.restore returns the previously saved stack")
    func restoreLoadsSavedStack() async throws {
        let store = makeStore()
        try await store.save(
            PersistedStack(stack: [TestRoute.home, .profile(id: "7")]),
            for: Self.stackKey
        )

        let restored = try await Router<TestRoute>.restore(from: store, key: Self.stackKey)
        #expect(restored == [.home, .profile(id: "7")])
    }

    @Test("Router.restore returns an empty stack when nothing is saved")
    func restoreEmptyWhenAbsent() async throws {
        let store = makeStore()
        let restored = try await Router<TestRoute>.restore(from: store, key: Self.stackKey)
        #expect(restored.isEmpty)
    }
}
