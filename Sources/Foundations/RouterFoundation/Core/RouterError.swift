import Foundation

/// Errors that can flow out of the router pipeline.
///
/// The router itself never throws on legitimate navigation intents (a
/// `pop` on an empty stack is a no-op, not an error). Errors originate
/// from middlewares that guard actions — e.g. an authentication
/// middleware may throw ``blocked`` to interrupt propagation.
public enum RouterError: Error, LocalizedError, Sendable, Equatable {

    /// A middleware refused to forward the action.
    case blocked(reason: String)

    /// A deep-link URL could not be resolved to any known route.
    case unresolvedDeeplink(url: URL)

    /// The URL did not match the expected scheme/host contract.
    case invalidDeeplinkFormat(url: URL, reason: String)

    /// A middleware threw an unexpected underlying error.
    case middlewareFailure(name: String, underlying: String)

    public var errorDescription: String? {
        switch self {
        case .blocked(let reason):
            "Navigation blocked by middleware: \(reason)"
        case .unresolvedDeeplink(let url):
            "Deep link could not be resolved: \(url.absoluteString)"
        case .invalidDeeplinkFormat(let url, let reason):
            "Invalid deep link \(url.absoluteString) — \(reason)"
        case .middlewareFailure(let name, let underlying):
            "Middleware '\(name)' failed: \(underlying)"
        }
    }
}
