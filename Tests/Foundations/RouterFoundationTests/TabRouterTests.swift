import Foundation
import Testing
@testable import RouterFoundation

@Suite("TabRouter coordination")
@MainActor
struct TabRouterTests {

    private enum Tab: Hashable, Sendable {
        case home, profile
    }

    private enum TestRoute: RouteRepresentable {
        case home
        case feed
        case profile(id: String)
    }

    private func makeRouters() -> (home: Router<TestRoute>, profile: Router<TestRoute>) {
        (Router<TestRoute>(), Router<TestRoute>())
    }

    @Test("dispatch(_:to:) switches tab and forwards the action")
    func dispatchToTab() async throws {
        let (home, profile) = makeRouters()
        let tabRouter = TabRouter<Tab, TestRoute>(
            initialTab: .home,
            tabs: [(.home, home), (.profile, profile)]
        )

        try await tabRouter.dispatch(.push(.profile(id: "42")), to: .profile)

        #expect(tabRouter.selectedTab == .profile)
        #expect(profile.stack == [.profile(id: "42")])
        #expect(home.stack.isEmpty)
    }

    @Test("selectTab on the current tab pops its stack to root")
    func reselectPopsToRoot() async throws {
        let (home, profile) = makeRouters()
        try await home.setStack([.home, .feed])

        let tabRouter = TabRouter<Tab, TestRoute>(
            initialTab: .home,
            tabs: [(.home, home), (.profile, profile)]
        )

        try await tabRouter.selectTab(.home)
        #expect(home.stack.isEmpty)
    }

    @Test("selectTab on a different tab just switches the selection")
    func switchTabPreservesStacks() async throws {
        let (home, profile) = makeRouters()
        try await home.push(.feed)

        let tabRouter = TabRouter<Tab, TestRoute>(
            initialTab: .home,
            tabs: [(.home, home), (.profile, profile)]
        )

        try await tabRouter.selectTab(.profile)
        #expect(tabRouter.selectedTab == .profile)
        #expect(home.stack == [.feed])
    }

    @Test("handle(url:) routes the deep link to the tab returned by tabForRoute")
    func handleURL() async throws {
        let (home, profile) = makeRouters()
        let resolver = ClosureDeeplinkResolver<TestRoute> { url in
            guard url.host == "profile" else { return nil }
            let id = url.pathComponents.dropFirst().first ?? ""
            return [.push(.profile(id: id))]
        }

        let tabRouter = TabRouter<Tab, TestRoute>(
            initialTab: .home,
            tabs: [(.home, home), (.profile, profile)],
            tabForRoute: { route in
                if case .profile = route { return .profile }
                return .home
            },
            deeplinkResolver: resolver
        )

        let handled = try await tabRouter.handle(url: URL(string: "aura://profile/42")!)
        #expect(handled)
        #expect(tabRouter.selectedTab == .profile)
        #expect(profile.stack == [.profile(id: "42")])
    }

    @Test("handle(url:) falls back to the current tab when no mapping is found")
    func handleURLFallsBackToCurrentTab() async throws {
        let (home, profile) = makeRouters()
        let resolver = ClosureDeeplinkResolver<TestRoute> { _ in [.push(.feed)] }

        let tabRouter = TabRouter<Tab, TestRoute>(
            initialTab: .home,
            tabs: [(.home, home), (.profile, profile)],
            tabForRoute: { _ in nil },
            deeplinkResolver: resolver
        )

        try await tabRouter.handle(url: URL(string: "aura://anything")!)
        #expect(tabRouter.selectedTab == .home)
        #expect(home.stack == [.feed])
    }
}
