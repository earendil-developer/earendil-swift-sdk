import Foundation
import OSLog

/// A ready-to-use middleware that logs every dispatched action via `os.Logger`.
///
/// Attach it at the *end* of the middleware chain so it observes the action
/// exactly as the reducer will see it (after any transformation by earlier
/// middlewares).
public struct LoggingMiddleware<Route: RouteRepresentable>: RouterMiddleware {

    public let name = "LoggingMiddleware"

    private let logger: Logger
    private let level: OSLogType

    public init(
        subsystem: String = "com.earendil.router",
        category: String = "navigation",
        level: OSLogType = .debug
    ) {
        self.logger = Logger(subsystem: subsystem, category: category)
        self.level = level
    }

    public func handle(
        action: RouterAction<Route>,
        context: MiddlewareContext<Route>,
        next: @Sendable (RouterAction<Route>) async throws -> Void
    ) async throws {
        let label = action.diagnosticLabel
        let depth = context.snapshot.stack.count
        logger.log(level: level, "→ \(label, privacy: .public) (stack depth: \(depth))")

        do {
            try await next(action)
            logger.log(level: level, "✓ \(label, privacy: .public)")
        } catch {
            logger.error("✗ \(label, privacy: .public) — \(error.localizedDescription, privacy: .public)")
            throw error
        }
    }
}
