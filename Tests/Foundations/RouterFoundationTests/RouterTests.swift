import Foundation
import Testing
@testable import RouterFoundation

/// Baseline reducer-level tests for the ``Router``. Middleware and deep-link
/// integrations live in dedicated suites next to their concerns; these
/// exercise the state machine directly through the public dispatch API.
@Suite("Router reducer")
@MainActor
struct RouterTests {

    private enum TestRoute: RouteRepresentable {
        case home
        case profile(id: String)
        case settings
    }

    // MARK: - Stack

    @Test("push appends to the stack")
    func push() async throws {
        let router = Router<TestRoute>()
        try await router.push(.profile(id: "42"))
        #expect(router.stack == [.profile(id: "42")])
    }

    @Test("pop with a count greater than the stack is a no-op instead of a crash")
    func popOverflow() async throws {
        let router = Router<TestRoute>(initialStack: [.home])
        try await router.pop(10)
        #expect(router.stack.isEmpty)
    }

    @Test("popTo drops routes above the target")
    func popTo() async throws {
        let router = Router<TestRoute>(initialStack: [
            .home, .profile(id: "1"), .settings, .profile(id: "2")
        ])
        try await router.popTo(.profile(id: "1"))
        #expect(router.stack == [.home, .profile(id: "1")])
    }

    @Test("replaceTop substitutes the deepest route without leaving a gap")
    func replaceTop() async throws {
        let router = Router<TestRoute>(initialStack: [.home, .settings])
        try await router.replaceTop(with: .profile(id: "9"))
        #expect(router.stack == [.home, .profile(id: "9")])
    }

    // MARK: - Modals

    @Test("present populates the matching slot")
    func present() async throws {
        let router = Router<TestRoute>()
        try await router.present(.settings, as: .sheet())
        #expect(router.sheet?.route == .settings)
        #expect(router.fullScreenCover == nil)
    }

    @Test("dismissAll clears every modal slot")
    func dismissAll() async throws {
        let router = Router<TestRoute>()
        try await router.present(.home, as: .sheet())
        try await router.present(.settings, as: .fullScreenCover)
        try await router.dismissAll()
        #expect(router.sheet == nil)
        #expect(router.fullScreenCover == nil)
    }

    // MARK: - Middleware

    @Test("middleware can short-circuit dispatch")
    func middlewareBlocks() async throws {
        struct Blocker: RouterMiddleware {
            typealias Route = TestRoute
            func handle(
                action: RouterAction<Route>,
                context: MiddlewareContext<Route>,
                next: @Sendable (RouterAction<Route>) async throws -> Void
            ) async throws {
                throw RouterError.blocked(reason: "test")
            }
        }

        let router = Router<TestRoute>(middlewares: [Blocker()])
        await #expect(throws: RouterError.self) {
            try await router.push(.home)
        }
        #expect(router.stack.isEmpty)
    }

    // MARK: - Deeplink

    @Test("handle(url:) dispatches resolver actions as a batch")
    func deeplink() async throws {
        let resolver = ClosureDeeplinkResolver<TestRoute> { url in
            guard url.host == "profile" else { return nil }
            let id = url.pathComponents.dropFirst().first ?? ""
            return [.push(.profile(id: id))]
        }
        let router = Router<TestRoute>(deeplinkResolver: resolver)
        let handled = try await router.handle(url: URL(string: "aura://profile/42")!)
        #expect(handled)
        #expect(router.stack == [.profile(id: "42")])
    }
}
