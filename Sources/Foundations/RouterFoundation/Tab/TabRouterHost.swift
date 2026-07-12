import SwiftUI

/// SwiftUI wrapper that binds a ``TabRouter`` to a `TabView`.
///
/// The app supplies a single builder that renders the content for each tab
/// given its identifier and its owning `Router`. Attaching `.tabItem` (or
/// `.tag`, which is auto-applied here) inside that builder is the caller's
/// responsibility — it keeps this container decoupled from tab presentation.
///
/// ```swift
/// TabRouterHost(tabRouter) { tab, router in
///     switch tab {
///     case .home:
///         RouterHost(router: router) { HomeScreen() } destination: { ... }
///             .tabItem { Label("Home", systemImage: "house") }
///     case .profile:
///         RouterHost(router: router) { ProfileScreen() } destination: { ... }
///             .tabItem { Label("Profile", systemImage: "person") }
///     }
/// }
/// .onDeeplink(tabRouter)   // extension provided below
/// ```
public struct TabRouterHost<Tab: Hashable & Sendable, Route: RouteRepresentable, TabContent: View>: View {

    @Bindable private var tabRouter: TabRouter<Tab, Route>
    private let tabContent: (Tab, Router<Route>) -> TabContent

    public init(
        _ tabRouter: TabRouter<Tab, Route>,
        @ViewBuilder tabContent: @escaping (Tab, Router<Route>) -> TabContent
    ) {
        self._tabRouter = Bindable(tabRouter)
        self.tabContent = tabContent
    }

    public var body: some View {
        TabView(selection: $tabRouter.selectedTab) {
            ForEach(tabRouter.tabs, id: \.self) { tab in
                if let router = tabRouter.router(for: tab) {
                    tabContent(tab, router).tag(tab)
                }
            }
        }
        .environment(tabRouter)
    }
}

public extension View {

    /// Bridge incoming URLs to a ``TabRouter`` — automatically switches tab
    /// and dispatches deep-link actions to the correct child router.
    func onDeeplink<Tab: Hashable & Sendable, Route: RouteRepresentable>(
        _ tabRouter: TabRouter<Tab, Route>,
        onError: @escaping @MainActor @Sendable (Error) -> Void = { _ in }
    ) -> some View {
        onOpenURL { url in
            Task { @MainActor in
                do {
                    try await tabRouter.handle(url: url)
                } catch {
                    onError(error)
                }
            }
        }
    }
}
