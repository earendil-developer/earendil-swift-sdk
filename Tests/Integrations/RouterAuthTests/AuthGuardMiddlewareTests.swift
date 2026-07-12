import Foundation
import Testing
import AuthFoundation
import RouterFoundation
@testable import RouterAuth

@Suite("Auth guard middleware")
@MainActor
struct AuthGuardMiddlewareTests {

    private enum TestRoute: RouteRepresentable {
        case home
        case profile
        case settings

        var requiresAuth: Bool {
            switch self {
            case .home: false
            case .profile, .settings: true
            }
        }
    }

    /// Actor-based stub — enough to satisfy the ``TokenStore`` protocol.
    private actor StubTokenStore: TokenStore {
        private var credential: Credential?

        init(credential: Credential? = nil) {
            self.credential = credential
        }

        func currentCredential() async -> Credential? { credential }
        func refreshCredential() async throws -> Credential? { credential }

        func setCredential(_ credential: Credential?) {
            self.credential = credential
        }
    }

    private func makeCredential() -> Credential {
        .bearer("test-token")
    }

    // MARK: - Blocked path

    @Test("push of an auth-required route is blocked when no credential exists")
    func blocksWhenUnauthenticated() async throws {
        let store = StubTokenStore(credential: nil)
        let unauthorizedCalls = Recorder<TestRoute>()

        let middleware = AuthGuardMiddleware<TestRoute>(
            tokenStore: store,
            requiresAuth: \.requiresAuth,
            onUnauthorized: { route in
                await unauthorizedCalls.append(route)
            }
        )
        let router = Router<TestRoute>(middlewares: [middleware])

        await #expect(throws: RouterError.self) {
            try await router.push(.profile)
        }

        #expect(router.stack.isEmpty)
        #expect(await unauthorizedCalls.snapshot() == [.profile])
    }

    // MARK: - Allowed paths

    @Test("push of a public route is never gated")
    func allowsPublicRoutes() async throws {
        let store = StubTokenStore(credential: nil)
        let middleware = AuthGuardMiddleware<TestRoute>(
            tokenStore: store,
            requiresAuth: \.requiresAuth
        )
        let router = Router<TestRoute>(middlewares: [middleware])

        try await router.push(.home)
        #expect(router.stack == [.home])
    }

    @Test("push of an auth-required route succeeds when a credential exists")
    func allowsWhenAuthenticated() async throws {
        let store = StubTokenStore(credential: makeCredential())
        let middleware = AuthGuardMiddleware<TestRoute>(
            tokenStore: store,
            requiresAuth: \.requiresAuth
        )
        let router = Router<TestRoute>(middlewares: [middleware])

        try await router.push(.profile)
        #expect(router.stack == [.profile])
    }

    // MARK: - Batch

    @Test("batch containing any protected route is blocked as a whole")
    func batchBlockedIfAnyProtected() async throws {
        let store = StubTokenStore(credential: nil)
        let middleware = AuthGuardMiddleware<TestRoute>(
            tokenStore: store,
            requiresAuth: \.requiresAuth
        )
        let router = Router<TestRoute>(middlewares: [middleware])

        await #expect(throws: RouterError.self) {
            try await router.dispatch(.batch([.push(.home), .push(.settings)]))
        }
        #expect(router.stack.isEmpty)
    }
}

// MARK: - Test helpers

/// Actor to safely collect callback invocations across concurrency boundaries.
private actor Recorder<Value: Sendable & Equatable> {
    private var values: [Value] = []
    func append(_ value: Value) { values.append(value) }
    func snapshot() -> [Value] { values }
}
