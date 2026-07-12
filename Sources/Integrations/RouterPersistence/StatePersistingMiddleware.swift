import Foundation
import LoggingKernel
import PersistenceFoundation
import RouterFoundation

/// A ``RouterMiddleware`` that persists the navigation stack after every
/// action that changes it.
///
/// The middleware runs `next(action)` first, then reads the post-mutation
/// snapshot via ``MiddlewareContext/currentSnapshot`` and writes it to a
/// ``PersistenceStore`` under the caller-supplied key as a
/// ``PersistedStack`` envelope. Only stack changes trigger a save — pure
/// modal or alert actions are skipped to avoid noise on the persistence
/// backend.
///
/// ## ⚠️ Restore is not free — read this
///
/// Persisting the navigation stack is **only half of the story**. The
/// restore path is where things get dangerous:
/// a route that crashes on presentation combined with a naïve restore
/// produces an unrecoverable crash loop — every relaunch replays the
/// same stack, reproduces the same crash, and the user can never open
/// the app again.
///
/// Prefer ``Router/restoreSafely(from:key:options:)`` over the plain
/// ``Router/restore(from:key:)`` in production code. The safe variant
/// guards against crash loops via a launch marker, a bounded
/// consecutive-crash counter, and an optional staleness TTL — see
/// ``CrashSafeRestoreOptions``.
///
/// ### Failure policy
///
/// Persistence errors are intentionally **swallowed** — a failed disk
/// write must never interrupt navigation. Provide `onError` to observe
/// failures.
///
/// ### Usage
///
/// ```swift
/// extension StorageKey where Value == PersistedStack<AppRoute> {
///     static let navStack = StorageKey<PersistedStack<AppRoute>>("router.nav.stack")
/// }
///
/// let store = PersistenceStore(storage: UserDefaultsStorage())
/// let options = CrashSafeRestoreOptions(stackTTL: .seconds(24 * 3600))
///
/// let initialStack = try await Router<AppRoute>.restoreSafely(
///     from: store,
///     key: .navStack,
///     options: options
/// )
///
/// let router = Router<AppRoute>(
///     initialStack: initialStack,
///     middlewares: [StatePersistingMiddleware(store: store, key: .navStack)]
/// )
///
/// // Later, once the app has proven itself alive (e.g. 3s after boot,
/// // or on the user's first meaningful interaction):
/// await Router<AppRoute>.markLaunchStable(store: store, options: options)
/// ```
public struct StatePersistingMiddleware<Route: RouteRepresentable>: RouterMiddleware {

    public let name = "StatePersistingMiddleware"

    private let store: PersistenceStore
    private let key: StorageKey<PersistedStack<Route>>
    private let onError: @Sendable (Error) -> Void
    private let logger: Logger

    public init(
        store: PersistenceStore,
        key: StorageKey<PersistedStack<Route>>,
        onError: @escaping @Sendable (Error) -> Void = { _ in },
        logger: Logger = Logger(label: "RouterPersistence")
    ) {
        self.store = store
        self.key = key
        self.onError = onError
        self.logger = logger
    }

    public func handle(
        action: RouterAction<Route>,
        context: MiddlewareContext<Route>,
        next: @Sendable (RouterAction<Route>) async throws -> Void
    ) async throws {
        try await next(action)

        guard mutatesStack(action) else { return }

        let stack = await MainActor.run { context.currentSnapshot.stack }
        do {
            try await store.save(PersistedStack(stack: stack), for: key)
        } catch {
            logger.warning(
                "failed to persist navigation stack; navigation continues, restore may be stale",
                metadata: ["key": key.name, "error": String(describing: error)]
            )
            onError(error)
        }
    }

    // MARK: - Filtering

    /// Whether an action can change the navigation stack — the reducer's
    /// contract, kept in sync with ``RouterAction``. Modal/alert actions
    /// leave the stack untouched and are skipped to spare I/O.
    private func mutatesStack(_ action: RouterAction<Route>) -> Bool {
        switch action {
        case .push, .pop, .popToRoot, .popTo, .setStack, .replaceTop:
            return true
        case .batch(let nested):
            return nested.contains(where: mutatesStack)
        case .present, .dismiss, .dismissAll, .showAlert, .showConfirmationDialog:
            return false
        }
    }
}
