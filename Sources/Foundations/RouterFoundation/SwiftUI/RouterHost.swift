import SwiftUI

/// The single view every screen graph should be wrapped in.
///
/// `RouterHost` wires a ``Router`` to a `NavigationStack` and installs the
/// modal / alert / confirmation-dialog bindings — everything an app needs
/// for a scope-complete navigation setup. The `destination` closure is the
/// only mapping the app must provide: given a route value, return the view
/// to render. This preserves the library's business-logic-agnostic contract.
///
/// ```swift
/// @State private var router = Router<AppRoute>(
///     middlewares: [LoggingMiddleware()],
///     deeplinkResolver: AppDeeplinkResolver()
/// )
///
/// var body: some View {
///     RouterHost(router: router) {
///         HomeScreen()
///     } destination: { route in
///         switch route {
///         case .home:                 HomeScreen()
///         case .profile(let userID):  ProfileScreen(userID: userID)
///         case .settings:             SettingsScreen()
///         }
///     }
///     .onOpenURL { url in
///         Task { try? await router.handle(url: url) }
///     }
/// }
/// ```
public struct RouterHost<Route: RouteRepresentable, Root: View, Destination: View>: View {

    @Bindable private var router: Router<Route>
    private let root: Root
    private let destination: (Route) -> Destination

    public init(
        router: Router<Route>,
        @ViewBuilder root: () -> Root,
        @ViewBuilder destination: @escaping (Route) -> Destination
    ) {
        self._router = Bindable(router)
        self.root = root()
        self.destination = destination
    }

    public var body: some View {
        NavigationStack(path: $router.stack) {
            root.navigationDestination(for: Route.self, destination: destination)
        }
        .modifier(RouterPresentationModifier(router: router, destination: destination))
        .environment(router)
    }
}
