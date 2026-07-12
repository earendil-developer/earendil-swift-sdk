import Foundation
import PermissionsFoundation
import RouterFoundation

/// A ``RouterMiddleware`` that blocks navigation to routes whose associated
/// capability is not currently granted.
///
/// The middleware is agnostic of **what** counts as a capability: the app
/// supplies a `requirement` closure mapping each route to an optional
/// ``PermissionProvider/Kind``. Routes returning `nil` are always allowed
/// through — everything else is gated on the provider's answer.
///
/// When a gated route is intercepted:
/// 1. The middleware reads the current status via
///    ``PermissionProvider/status(of:)``.
/// 2. If `autoRequest` is `true` and the status is
///    ``PermissionStatus/notDetermined``, it calls
///    ``PermissionProvider/request(_:)`` — typically triggering the
///    system prompt.
/// 3. If the resulting status is ``PermissionStatus/granted``, the action
///    is forwarded normally.
/// 4. Otherwise `onDenied(route, kind, status)` is invoked (typically to
///    present a "grant access in Settings" sheet) and
///    ``RouterError/blocked(reason:)`` is thrown so the router pipeline
///    short-circuits — the gated route never lands on the navigation stack.
///
/// ### Usage
///
/// ```swift
/// let router = Router<AppRoute>(
///     middlewares: [
///         PermissionGuardMiddleware(
///             provider: SystemPermissionProvider(),
///             requirement: { route in
///                 switch route {
///                 case .scanner:      .camera
///                 case .storeLocator: .locationWhenInUse
///                 default:            nil
///                 }
///             },
///             onDenied: { [weak router] route, kind, status in
///                 await router?.present(
///                     .permissionDenied(kind: kind, from: route),
///                     as: .sheet()
///                 )
///             }
///         )
///     ]
/// )
/// ```
///
/// ### Stacking with other guards
///
/// The middleware is generic over the provider's ``PermissionProvider/Kind``,
/// which means the same type can be stacked twice with two different
/// providers — e.g. a `SystemPermissionProvider` for OS-level permissions
/// and an `InMemoryPermissionProvider<FeatureCapability>` for
/// business-level feature gates. Order matters: the first middleware to
/// throw short-circuits the pipeline, so put the cheapest check first.
public struct PermissionGuardMiddleware<
    Route: RouteRepresentable,
    Provider: PermissionProvider
>: RouterMiddleware {

    public let name = "PermissionGuardMiddleware"

    private let provider: Provider
    private let requirement: @Sendable (Route) -> Provider.Kind?
    private let autoRequest: Bool
    private let onDenied: @MainActor @Sendable (Route, Provider.Kind, PermissionStatus) async -> Void

    /// - Parameters:
    ///   - provider: The backend consulted for every gated action.
    ///   - requirement: A pure function returning the capability a given
    ///     route needs, or `nil` if the route is public.
    ///   - autoRequest: When `true` (the default) the middleware calls
    ///     `provider.request(_:)` on a `notDetermined` capability —
    ///     typically triggering the system prompt inline. Set to `false`
    ///     to only *consult* an existing decision (e.g. when handling a
    ///     deep link where prompting out of UX context would be jarring).
    ///   - onDenied: Callback invoked when the capability is not (or no
    ///     longer) granted, right before the action is blocked. Receives
    ///     the intended route, the capability that was refused, and the
    ///     final status so the callback can distinguish
    ///     `denied` (offer Settings deeplink) from `restricted` (dead end).
    public init(
        provider: Provider,
        requirement: @escaping @Sendable (Route) -> Provider.Kind?,
        autoRequest: Bool = true,
        onDenied: @escaping @MainActor @Sendable (Route, Provider.Kind, PermissionStatus) async -> Void = { _, _, _ in }
    ) {
        self.provider = provider
        self.requirement = requirement
        self.autoRequest = autoRequest
        self.onDenied = onDenied
    }

    public func handle(
        action: RouterAction<Route>,
        context: MiddlewareContext<Route>,
        next: @Sendable (RouterAction<Route>) async throws -> Void
    ) async throws {
        guard let (route, kind) = requirement(in: action) else {
            try await next(action)
            return
        }

        var status = await provider.status(of: kind)
        if status == .notDetermined, autoRequest {
            status = await provider.request(kind)
        }

        guard status == .granted else {
            await onDenied(route, kind, status)
            throw RouterError.blocked(reason: "permission \(kind) not granted (\(status))")
        }

        try await next(action)
    }

    // MARK: - Extraction

    /// The first (route, kind) pair inside `action` that requires a
    /// capability, if any. We stop at the first hit — throwing here
    /// aborts the whole batch, so enumerating further would be misleading.
    private func requirement(in action: RouterAction<Route>) -> (Route, Provider.Kind)? {
        switch action {
        case .push(let route),
             .popTo(let route),
             .replaceTop(let route):
            return requirement(for: route)

        case .present(let route, _):
            return requirement(for: route)

        case .setStack(let routes):
            for route in routes {
                if let hit = requirement(for: route) { return hit }
            }
            return nil

        case .batch(let nested):
            for action in nested {
                if let hit = requirement(in: action) { return hit }
            }
            return nil

        case .pop, .popToRoot, .dismiss, .dismissAll,
             .showAlert, .showConfirmationDialog:
            return nil
        }
    }

    private func requirement(for route: Route) -> (Route, Provider.Kind)? {
        guard let kind = requirement(route) else { return nil }
        return (route, kind)
    }
}
