import Foundation
import Testing
import AnalyticsFoundation
import RouterFoundation
@testable import RouterAnalytics

@Suite("Analytics router middleware")
@MainActor
struct AnalyticsRouterMiddlewareTests {

    private enum TestRoute: RouteRepresentable {
        case home
        case profile(id: String)
        case debugOnly
    }

    private func makeMiddleware(
        tracker: any AnalyticsTracker
    ) -> AnalyticsRouterMiddleware<TestRoute, ClosureRouteNamer<TestRoute>> {
        AnalyticsRouterMiddleware(
            tracker: tracker,
            namer: ClosureRouteNamer { route in
                switch route {
                case .home:
                    return ScreenMetadata(name: "Home")
                case .profile(let id):
                    return ScreenMetadata(name: "Profile", properties: ["user_id": .string(id)])
                case .debugOnly:
                    return nil // opt-out route
                }
            }
        )
    }

    @Test("push emits a screen call named after the route")
    func pushEmitsScreen() async throws {
        let tracker = RecordingAnalyticsTracker()
        let router = Router<TestRoute>(middlewares: [makeMiddleware(tracker: tracker)])

        try await router.push(.profile(id: "42"))

        let screens = await tracker.screens
        #expect(screens.count == 1)
        #expect(screens.first?.name == "Profile")
        #expect(screens.first?.properties["user_id"] == .string("42"))
        #expect(screens.first?.properties["navigation_kind"] == .string("push"))
    }

    @Test("present emits a screen call flagged as present")
    func presentEmitsScreen() async throws {
        let tracker = RecordingAnalyticsTracker()
        let router = Router<TestRoute>(middlewares: [makeMiddleware(tracker: tracker)])

        try await router.present(.home, as: .sheet())

        let screens = await tracker.screens
        #expect(screens.count == 1)
        #expect(screens.first?.properties["navigation_kind"] == .string("present"))
    }

    @Test("pop and dismiss do not emit screen events")
    func popDoesNotEmit() async throws {
        let tracker = RecordingAnalyticsTracker()
        let router = Router<TestRoute>(
            initialStack: [.home, .profile(id: "1")],
            middlewares: [makeMiddleware(tracker: tracker)]
        )

        try await router.pop()
        try await router.dismissAll()

        let screens = await tracker.screens
        #expect(screens.isEmpty)
    }

    @Test("returning nil metadata opts a route out of tracking")
    func nilMetadataSkips() async throws {
        let tracker = RecordingAnalyticsTracker()
        let router = Router<TestRoute>(middlewares: [makeMiddleware(tracker: tracker)])

        try await router.push(.debugOnly)

        let screens = await tracker.screens
        #expect(screens.isEmpty)
    }

    @Test("blocked actions do not leak into analytics")
    func blockedActionsNotTracked() async throws {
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

        let tracker = RecordingAnalyticsTracker()
        // Order matters: Blocker runs first, then Analytics. Since Blocker throws,
        // Analytics never sees a completed action.
        let router = Router<TestRoute>(middlewares: [
            Blocker(),
            makeMiddleware(tracker: tracker)
        ])

        _ = try? await router.push(.home)

        let screens = await tracker.screens
        #expect(screens.isEmpty)
    }
}
