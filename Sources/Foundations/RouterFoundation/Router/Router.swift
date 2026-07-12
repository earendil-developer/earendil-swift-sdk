import Foundation
import LoggingKernel
import Observation

/// The heart of the library — an observable navigation coordinator.
///
/// A `Router` owns the mutable navigation state (stack + modal slots +
/// pending alert / confirmation dialog) and exposes a single dispatch
/// entry point. Every mutation flows through the middleware pipeline,
/// giving apps a single, testable, interceptable place to enforce
/// cross-cutting concerns (auth, analytics, feature flags, logging).
///
/// ### Threading
///
/// `Router` is `@MainActor`-isolated because it drives SwiftUI state.
/// Middlewares may await asynchronous work off the main actor; the router
/// re-enters the main actor before applying the reducer.
///
/// ### Life cycle
///
/// Create one router per navigation scope (usually one per tab, or a single
/// root router for simple apps). Long-lived routers should be owned by a
/// coordinator, feature flag layer, or an environment container — never by
/// a view, which would tie their identity to view refresh cycles.
@MainActor
@Observable
public final class Router<Route: RouteRepresentable> {

    // MARK: - Observable State

    /// The current navigation stack — bound directly to `NavigationStack(path:)`.
    public internal(set) var stack: [Route]

    /// The route currently presented as a bottom sheet, if any.
    public internal(set) var sheet: PresentedRoute<Route>?

    /// The route currently presented as a fullscreen cover, if any.
    public internal(set) var fullScreenCover: PresentedRoute<Route>?

    /// The route currently presented as a popover, if any.
    public internal(set) var popover: PresentedRoute<Route>?

    /// The alert queued for display, if any.
    public internal(set) var alert: RouterAlert?

    /// The confirmation dialog queued for display, if any.
    public internal(set) var confirmationDialog: RouterConfirmationDialog?

    // MARK: - Configuration

    private let middlewares: [any RouterMiddleware<Route>]
    private let deeplinkResolver: (any DeeplinkResolver<Route>)?
    private let logger: Logger

    // MARK: - Init

    public init(
        initialStack: [Route] = [],
        middlewares: [any RouterMiddleware<Route>] = [],
        deeplinkResolver: (any DeeplinkResolver<Route>)? = nil,
        logger: Logger = Logger(label: "RouterFoundation")
    ) {
        self.stack = initialStack
        self.middlewares = middlewares
        self.deeplinkResolver = deeplinkResolver
        self.logger = logger
    }

    // MARK: - Public Dispatch

    /// Dispatch an action through the middleware pipeline.
    ///
    /// - Throws: ``RouterError`` when a middleware short-circuits the pipeline
    ///   or the resolver rejects a deep link.
    public func dispatch(_ action: RouterAction<Route>) async throws {
        try await runPipeline(action: action)
    }

    /// Fire-and-forget variant that swallows middleware errors.
    ///
    /// Useful from SwiftUI callbacks (`Button` actions, `onTapGesture`) where
    /// error propagation is impractical. Errors are silently dropped — pair
    /// with a ``LoggingMiddleware`` (or your own) to observe failures.
    public func send(_ action: RouterAction<Route>) {
        Task { @MainActor in
            do {
                try await self.dispatch(action)
            } catch {
                self.logger.warning(
                    "fire-and-forget send failed; error dropped",
                    metadata: ["error": String(describing: error)]
                )
            }
        }
    }

    // MARK: - Convenience API

    public func push(_ route: Route) async throws {
        try await dispatch(.push(route))
    }

    public func pop(_ count: Int = 1) async throws {
        try await dispatch(.pop(count: count))
    }

    public func popToRoot() async throws {
        try await dispatch(.popToRoot)
    }

    public func popTo(_ route: Route) async throws {
        try await dispatch(.popTo(route))
    }

    public func setStack(_ routes: [Route]) async throws {
        try await dispatch(.setStack(routes))
    }

    public func replaceTop(with route: Route) async throws {
        try await dispatch(.replaceTop(route))
    }

    public func present(_ route: Route, as style: ModalStyle) async throws {
        try await dispatch(.present(route, style: style))
    }

    public func dismiss(_ slot: ModalStyle.Slot) async throws {
        try await dispatch(.dismiss(slot))
    }

    public func dismissAll() async throws {
        try await dispatch(.dismissAll)
    }

    public func showAlert(_ alert: RouterAlert) async throws {
        try await dispatch(.showAlert(alert))
    }

    public func showConfirmationDialog(_ dialog: RouterConfirmationDialog) async throws {
        try await dispatch(.showConfirmationDialog(dialog))
    }

    // MARK: - Deeplink

    /// Handle an incoming URL through the configured resolver.
    ///
    /// - Returns: `true` when the URL was recognised and its actions were
    ///   dispatched, `false` when the resolver returned `nil` or no resolver
    ///   was configured.
    @discardableResult
    public func handle(url: URL) async throws -> Bool {
        guard let resolver = deeplinkResolver else { return false }
        guard let actions = try resolver.resolve(url: url), !actions.isEmpty else { return false }
        try await dispatch(.batch(actions))
        return true
    }

    // MARK: - Pipeline

    private func runPipeline(action: RouterAction<Route>) async throws {
        let snapshot = makeSnapshot()
        let context = MiddlewareContext(
            snapshot: snapshot,
            currentSnapshot: { [weak self] in self?.makeSnapshot() ?? snapshot },
            dispatcher: { [weak self] action in
                guard let self else { return }
                do {
                    try await self.dispatch(action)
                } catch {
                    self.logger.warning(
                        "middleware re-entrant dispatch failed; error dropped",
                        metadata: ["error": String(describing: error)]
                    )
                }
            }
        )

        // Compose the chain right-to-left so `next` on middleware N calls middleware N+1,
        // and the final continuation lands in ``apply(_:)``.
        let terminal: @Sendable (RouterAction<Route>) async throws -> Void = { [weak self] action in
            guard let self else { return }
            await MainActor.run { self.apply(action) }
        }

        let chain = middlewares.reversed().reduce(terminal) { next, middleware in
            { action in
                do {
                    try await middleware.handle(action: action, context: context, next: next)
                } catch let error as RouterError {
                    throw error
                } catch {
                    throw RouterError.middlewareFailure(
                        name: middleware.name,
                        underlying: error.localizedDescription
                    )
                }
            }
        }

        try await chain(action)
    }

    private func makeSnapshot() -> RouterSnapshot<Route> {
        RouterSnapshot(
            stack: stack,
            sheet: sheet,
            fullScreenCover: fullScreenCover,
            popover: popover
        )
    }

    // MARK: - Reducer

    private func apply(_ action: RouterAction<Route>) {
        switch action {
        case .push(let route):
            stack.append(route)

        case .pop(let count):
            let effective = max(0, min(count, stack.count))
            stack.removeLast(effective)

        case .popToRoot:
            stack.removeAll()

        case .popTo(let target):
            guard let index = stack.lastIndex(of: target) else { return }
            let dropCount = stack.count - index - 1
            if dropCount > 0 { stack.removeLast(dropCount) }

        case .setStack(let routes):
            stack = routes

        case .replaceTop(let route):
            if stack.isEmpty {
                stack = [route]
            } else {
                stack[stack.count - 1] = route
            }

        case .present(let route, let style):
            let presented = PresentedRoute(route: route, style: style)
            switch style.slot {
            case .sheet:            sheet = presented
            case .fullScreenCover:  fullScreenCover = presented
            case .popover:          popover = presented
            }

        case .dismiss(let slot):
            switch slot {
            case .sheet:            sheet = nil
            case .fullScreenCover:  fullScreenCover = nil
            case .popover:          popover = nil
            }

        case .dismissAll:
            sheet = nil
            fullScreenCover = nil
            popover = nil
            alert = nil
            confirmationDialog = nil

        case .showAlert(let value):
            alert = value

        case .showConfirmationDialog(let value):
            confirmationDialog = value

        case .batch(let actions):
            for nested in actions { apply(nested) }
        }
    }
}
