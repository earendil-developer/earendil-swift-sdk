import Foundation
import Observation

/// A coordinator sitting one level above ``Router`` that owns one child
/// router per tab and the currently selected tab.
///
/// ### Why a dedicated type
///
/// A tab-based app is not simply "N independent routers". Deep links routinely
/// need to switch tab *and* push a detail route — a job neither a lone
/// `Router` nor an ad-hoc `@State var selectedTab` can perform coherently.
/// `TabRouter` centralises that concern:
///
/// - It owns the selected tab as observable state.
/// - It holds the child routers (in the order the app registered them).
/// - It exposes a deep-link entry point that resolves the URL, infers the
///   target tab from the resolved routes via a caller-supplied mapping,
///   switches tab, then dispatches the actions to the correct child router
///   — atomically from the caller's point of view.
///
/// ```swift
/// enum Tab: Hashable, Sendable { case home, search, profile }
///
/// let tabRouter = TabRouter<Tab, AppRoute>(
///     initialTab: .home,
///     tabs: [
///         (.home, Router(middlewares: [LoggingMiddleware()])),
///         (.search, Router()),
///         (.profile, Router())
///     ],
///     tabForRoute: { route in
///         switch route {
///         case .profile:  .profile
///         case .search:   .search
///         default:        .home
///         }
///     },
///     deeplinkResolver: AppDeeplinkResolver()
/// )
/// ```
@MainActor
@Observable
public final class TabRouter<Tab: Hashable & Sendable, Route: RouteRepresentable> {

    // MARK: - Observable State

    /// The currently selected tab. Bind directly to a `TabView(selection:)`.
    public var selectedTab: Tab

    // MARK: - Configuration

    /// The tabs in the order they were registered — drives deterministic
    /// iteration in view builders.
    public let tabs: [Tab]

    private let routers: [Tab: Router<Route>]
    private let tabForRoute: @Sendable (Route) -> Tab?
    private let deeplinkResolver: (any DeeplinkResolver<Route>)?

    // MARK: - Init

    public init(
        initialTab: Tab,
        tabs: [(Tab, Router<Route>)],
        tabForRoute: @escaping @Sendable (Route) -> Tab? = { _ in nil },
        deeplinkResolver: (any DeeplinkResolver<Route>)? = nil
    ) {
        precondition(tabs.contains { $0.0 == initialTab }, "initialTab must be part of the registered tabs")
        self.selectedTab = initialTab
        self.tabs = tabs.map(\.0)
        self.routers = Dictionary(uniqueKeysWithValues: tabs)
        self.tabForRoute = tabForRoute
        self.deeplinkResolver = deeplinkResolver
    }

    // MARK: - Router Access

    /// The router registered for `tab`, or `nil` when the tab is unknown.
    public func router(for tab: Tab) -> Router<Route>? {
        routers[tab]
    }

    /// The router that owns the current navigation surface.
    public var activeRouter: Router<Route>? {
        routers[selectedTab]
    }

    // MARK: - Tab Selection

    /// Programmatically switch to `tab`. Selecting the *already* selected
    /// tab pops that tab's stack to its root — a familiar iOS UX shortcut.
    public func selectTab(_ tab: Tab) async throws {
        if tab == selectedTab {
            try await routers[tab]?.popToRoot()
        } else {
            selectedTab = tab
        }
    }

    // MARK: - Dispatch

    /// Switch to `tab` and dispatch an action to its router. Both operations
    /// resolve within the same main-actor turn so observers see a consistent
    /// state transition.
    public func dispatch(_ action: RouterAction<Route>, to tab: Tab) async throws {
        guard let router = routers[tab] else { return }
        selectedTab = tab
        try await router.dispatch(action)
    }

    /// Convenience push: switch tab and push a route.
    public func push(_ route: Route, to tab: Tab) async throws {
        try await dispatch(.push(route), to: tab)
    }

    // MARK: - Deeplink

    /// Handle an incoming URL. Resolves the URL via the configured resolver,
    /// determines the target tab from the resulting routes (using
    /// `tabForRoute`), switches to that tab, and dispatches the actions as a
    /// single batch on the target router.
    ///
    /// - Returns: `true` when the URL was recognised and dispatched.
    @discardableResult
    public func handle(url: URL) async throws -> Bool {
        guard let resolver = deeplinkResolver else { return false }
        guard let actions = try resolver.resolve(url: url), !actions.isEmpty else { return false }

        let targetTab = actions
            .lazy
            .compactMap(firstRoute(in:))
            .compactMap(tabForRoute)
            .first ?? selectedTab

        guard let router = routers[targetTab] else { return false }
        selectedTab = targetTab
        try await router.dispatch(.batch(actions))
        return true
    }

    // MARK: - Helpers

    private func firstRoute(in action: RouterAction<Route>) -> Route? {
        switch action {
        case .push(let route),
             .popTo(let route),
             .replaceTop(let route):
            return route
        case .present(let route, _):
            return route
        case .setStack(let routes):
            return routes.first
        case .batch(let nested):
            return nested.lazy.compactMap(firstRoute(in:)).first
        case .pop, .popToRoot, .dismiss, .dismissAll, .showAlert, .showConfirmationDialog:
            return nil
        }
    }
}
