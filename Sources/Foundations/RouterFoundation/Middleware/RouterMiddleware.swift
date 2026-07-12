import Foundation

/// A composable interceptor sitting on the router's dispatch pipeline.
///
/// Middlewares run in the order they are registered. Each one receives the
/// incoming action along with a `next` continuation. Calling `next(action)`
/// forwards the action to the following middleware (or to the router's
/// reducer if it is the last one). Not calling `next` short-circuits the
/// pipeline — useful for auth guards, feature flag gating, or intercepting
/// certain routes to trigger side effects instead of navigating.
///
/// ```swift
/// struct AuthGuard<R: RouteRepresentable>: RouterMiddleware {
///     let isAuthenticated: @Sendable () async -> Bool
///     let onBlocked: @MainActor @Sendable () -> Void
///
///     func handle(
///         action: RouterAction<R>,
///         context: MiddlewareContext<R>,
///         next: @Sendable (RouterAction<R>) async throws -> Void
///     ) async throws {
///         if case .push(let route) = action, route.requiresAuth, await !isAuthenticated() {
///             await onBlocked()
///             throw RouterError.blocked(reason: "authentication required")
///         }
///         try await next(action)
///     }
/// }
/// ```
public protocol RouterMiddleware<Route>: Sendable {

    associatedtype Route: RouteRepresentable

    /// A stable identifier used in diagnostics and by ``middlewareFailure`` errors.
    var name: String { get }

    /// Intercept an action before it reaches the router's reducer.
    ///
    /// - Parameters:
    ///   - action: The incoming action.
    ///   - context: A read-only snapshot of the router state at the moment
    ///     of dispatch, plus utilities for side-effect dispatch.
    ///   - next: The continuation to forward the (possibly transformed) action
    ///     down the pipeline.
    func handle(
        action: RouterAction<Route>,
        context: MiddlewareContext<Route>,
        next: @Sendable (RouterAction<Route>) async throws -> Void
    ) async throws
}

public extension RouterMiddleware {

    var name: String { String(describing: Self.self) }
}

/// Read-only view of the router state provided to a middleware.
///
/// Middlewares should treat ``snapshot`` as a **before** view — the state
/// captured at the moment dispatch entered the pipeline. To observe the
/// **after** state (e.g. from a persistence or logging middleware that
/// forwards `next(action)` then reads the mutated stack), use
/// ``currentSnapshot`` — it re-reads the live router state on demand.
public struct MiddlewareContext<Route: RouteRepresentable>: Sendable {

    public let snapshot: RouterSnapshot<Route>
    private let snapshotProvider: @MainActor @Sendable () -> RouterSnapshot<Route>
    private let dispatcher: @MainActor @Sendable (RouterAction<Route>) async -> Void

    public init(
        snapshot: RouterSnapshot<Route>,
        currentSnapshot: @escaping @MainActor @Sendable () -> RouterSnapshot<Route>,
        dispatcher: @escaping @MainActor @Sendable (RouterAction<Route>) async -> Void
    ) {
        self.snapshot = snapshot
        self.snapshotProvider = currentSnapshot
        self.dispatcher = dispatcher
    }

    /// Read the router state as of this call. Use *after* awaiting
    /// `next(action)` to observe the reducer's effect.
    @MainActor
    public var currentSnapshot: RouterSnapshot<Route> {
        snapshotProvider()
    }

    /// Dispatch a new action through the full pipeline. Use sparingly to
    /// avoid infinite loops — typically only from analytics/logging paths.
    @MainActor
    public func dispatch(_ action: RouterAction<Route>) async {
        await dispatcher(action)
    }
}

/// An immutable snapshot of the router state passed to middlewares.
public struct RouterSnapshot<Route: RouteRepresentable>: Sendable {
    public let stack: [Route]
    public let sheet: PresentedRoute<Route>?
    public let fullScreenCover: PresentedRoute<Route>?
    public let popover: PresentedRoute<Route>?

    public init(
        stack: [Route],
        sheet: PresentedRoute<Route>?,
        fullScreenCover: PresentedRoute<Route>?,
        popover: PresentedRoute<Route>?
    ) {
        self.stack = stack
        self.sheet = sheet
        self.fullScreenCover = fullScreenCover
        self.popover = popover
    }
}
