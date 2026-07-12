import SwiftUI

public extension View {

    /// Inject a router into the environment for descendants to read via
    /// `@Environment(Router<Route>.self)`.
    ///
    /// `RouterHost` already performs this injection — call this modifier
    /// only when composing custom container hierarchies (for example, when
    /// exposing a parent router alongside a nested one).
    func router<Route: RouteRepresentable>(_ router: Router<Route>) -> some View {
        environment(router)
    }

    /// Route every incoming URL through the router's deep-link resolver.
    ///
    /// Convenience wrapper around `.onOpenURL` that traps deep-link errors
    /// through the provided `onError` closure — defaulting to a no-op so
    /// call sites stay uncluttered.
    func onDeeplink<Route: RouteRepresentable>(
        _ router: Router<Route>,
        onError: @escaping @MainActor @Sendable (Error) -> Void = { _ in }
    ) -> some View {
        onOpenURL { url in
            Task { @MainActor in
                do {
                    try await router.handle(url: url)
                } catch {
                    onError(error)
                }
            }
        }
    }
}
