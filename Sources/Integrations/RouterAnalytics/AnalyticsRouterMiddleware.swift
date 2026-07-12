import Foundation
import AnalyticsFoundation
import RouterFoundation

/// A ``RouterMiddleware`` that emits an analytics `screen` call every time
/// a route becomes visible.
///
/// The middleware tracks two navigation intents:
/// - ``RouterAction/push(_:)`` — the route that landed on the top of the stack.
/// - ``RouterAction/present(_:style:)`` — the route that became modal.
///
/// Modal `dismiss`, `pop`, and stack replacements are intentionally **not**
/// tracked — they surface an existing screen already accounted for. Apps
/// that want richer semantics (`pop_back`, `dismissed_sheet`) can compose a
/// second middleware alongside this one.
///
/// ### Ordering
///
/// The middleware forwards `next(action)` *before* firing analytics. This
/// guarantees the tracker only sees successfully applied actions —
/// short-circuits from other middlewares (e.g. auth guards) never leak
/// misleading events to the analytics backend.
///
/// ### Usage
///
/// ```swift
/// let router = Router<AppRoute>(
///     middlewares: [
///         AuthGuardMiddleware(...),                       // may block
///         AnalyticsRouterMiddleware(                      // observes what shipped
///             tracker: tracker,
///             namer: ClosureRouteNamer { route in ... }
///         )
///     ]
/// )
/// ```
public struct AnalyticsRouterMiddleware<Route: RouteRepresentable, Namer: RouteNamer>: RouterMiddleware
where Namer.Route == Route {

    public let name = "AnalyticsRouterMiddleware"

    private let tracker: any AnalyticsTracker
    private let namer: Namer
    private let extraProperties: @Sendable (Route) -> AnalyticsProperties

    public init(
        tracker: any AnalyticsTracker,
        namer: Namer,
        extraProperties: @escaping @Sendable (Route) -> AnalyticsProperties = { _ in [:] }
    ) {
        self.tracker = tracker
        self.namer = namer
        self.extraProperties = extraProperties
    }

    public func handle(
        action: RouterAction<Route>,
        context: MiddlewareContext<Route>,
        next: @Sendable (RouterAction<Route>) async throws -> Void
    ) async throws {
        try await next(action)

        guard let (route, kind) = navigationTarget(from: action) else { return }
        guard var metadata = namer.metadata(for: route) else { return }

        metadata = ScreenMetadata(
            name: metadata.name,
            properties: metadata.properties
                .merging(extraProperties(route))
                .merging(["navigation_kind": .string(kind.rawValue)])
        )

        await tracker.screen(metadata.name, properties: metadata.properties)
    }

    // MARK: - Extraction

    private enum NavigationKind: String {
        case push
        case present
    }

    private func navigationTarget(from action: RouterAction<Route>) -> (Route, NavigationKind)? {
        switch action {
        case .push(let route):
            return (route, .push)
        case .present(let route, _):
            return (route, .present)
        case .batch(let actions):
            for nested in actions {
                if let target = navigationTarget(from: nested) {
                    return target
                }
            }
            return nil
        default:
            return nil
        }
    }
}
