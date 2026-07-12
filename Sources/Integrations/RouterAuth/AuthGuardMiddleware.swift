import Foundation
import AuthFoundation
import RouterFoundation

/// A ``RouterMiddleware`` that blocks navigation to protected routes when
/// no credential is currently held by the ``TokenStore``.
///
/// The middleware itself is agnostic of *what* makes a route "protected":
/// the app supplies a `requiresAuth` predicate, allowing per-case
/// granularity (some routes are always public, some depend on a computed
/// property, some flip based on remote configuration).
///
/// When a protected route is intercepted:
/// 1. The middleware reads the current credential from the store.
/// 2. If a credential exists, the action is forwarded normally.
/// 3. If not, `onUnauthorized(route)` is invoked (typically to present a
///    login sheet) and ``RouterError/blocked(reason:)`` is thrown so the
///    router pipeline short-circuits — the protected route never lands
///    on the navigation stack.
///
/// ### Usage
///
/// ```swift
/// let router = Router<AppRoute>(
///     middlewares: [
///         AuthGuardMiddleware(
///             tokenStore: KeychainTokenStore(service: "com.acme.tokens"),
///             requiresAuth: { route in
///                 switch route {
///                 case .profile, .settings, .checkout: true
///                 default:                             false
///                 }
///             },
///             onUnauthorized: { [weak router] blockedRoute in
///                 // Ex: present a login sheet and remember the intended destination.
///                 await router?.present(.login(returnTo: blockedRoute), as: .sheet())
///             }
///         )
///     ]
/// )
/// ```
public struct AuthGuardMiddleware<Route: RouteRepresentable>: RouterMiddleware {

    public let name = "AuthGuardMiddleware"

    private let tokenStore: any TokenStore
    private let requiresAuth: @Sendable (Route) -> Bool
    private let onUnauthorized: @MainActor @Sendable (Route) async -> Void

    public init(
        tokenStore: any TokenStore,
        requiresAuth: @escaping @Sendable (Route) -> Bool,
        onUnauthorized: @escaping @MainActor @Sendable (Route) async -> Void = { _ in }
    ) {
        self.tokenStore = tokenStore
        self.requiresAuth = requiresAuth
        self.onUnauthorized = onUnauthorized
    }

    public func handle(
        action: RouterAction<Route>,
        context: MiddlewareContext<Route>,
        next: @Sendable (RouterAction<Route>) async throws -> Void
    ) async throws {
        guard let protectedRoute = protectedTarget(in: action) else {
            try await next(action)
            return
        }

        if await tokenStore.currentCredential() != nil {
            try await next(action)
            return
        }

        await onUnauthorized(protectedRoute)
        throw RouterError.blocked(reason: "authentication required")
    }

    // MARK: - Extraction

    /// The *first* route inside `action` that requires authentication, if any.
    /// We stop at the first hit — throwing here aborts the whole batch, so
    /// enumerating further would be misleading.
    private func protectedTarget(in action: RouterAction<Route>) -> Route? {
        switch action {
        case .push(let route),
             .popTo(let route),
             .replaceTop(let route):
            return requiresAuth(route) ? route : nil

        case .present(let route, _):
            return requiresAuth(route) ? route : nil

        case .setStack(let routes):
            return routes.first(where: requiresAuth)

        case .batch(let nested):
            for action in nested {
                if let hit = protectedTarget(in: action) { return hit }
            }
            return nil

        case .pop, .popToRoot, .dismiss, .dismissAll, .showAlert, .showConfirmationDialog:
            return nil
        }
    }
}
