import Foundation

/// Turns an incoming `URL` into a sequence of router actions.
///
/// A resolver is stateless and pure: given the same URL it must produce the
/// same resolution. When multiple actions are returned, they are dispatched
/// as a ``RouterAction/batch(_:)`` so the router applies them atomically —
/// useful for links that must both switch tab *and* push a detail route.
public protocol DeeplinkResolver<Route>: Sendable {

    associatedtype Route: RouteRepresentable

    /// Attempt to resolve a URL into a batch of router actions.
    ///
    /// - Returns: `nil` when the URL is not handled by this resolver — the
    ///   caller may fall through to another resolver or emit
    ///   ``RouterError/unresolvedDeeplink(url:)``.
    func resolve(url: URL) throws -> [RouterAction<Route>]?
}

/// Combines several resolvers into one, trying each in order until one
/// returns a non-`nil` resolution. Useful when the app is composed of
/// several feature modules each contributing their own URL patterns.
public struct CompositeDeeplinkResolver<Route: RouteRepresentable>: DeeplinkResolver {

    private let resolvers: [any DeeplinkResolver<Route>]

    public init(_ resolvers: [any DeeplinkResolver<Route>]) {
        self.resolvers = resolvers
    }

    public func resolve(url: URL) throws -> [RouterAction<Route>]? {
        for resolver in resolvers {
            if let actions = try resolver.resolve(url: url) {
                return actions
            }
        }
        return nil
    }
}

/// A closure-based resolver — convenient for small apps or inline tests.
///
/// ```swift
/// let resolver = ClosureDeeplinkResolver<AppRoute> { url in
///     guard url.host == "profile" else { return nil }
///     let userID = url.pathComponents.dropFirst().first ?? ""
///     return [.push(.profile(userID: userID))]
/// }
/// ```
public struct ClosureDeeplinkResolver<Route: RouteRepresentable>: DeeplinkResolver {

    private let block: @Sendable (URL) throws -> [RouterAction<Route>]?

    public init(_ block: @escaping @Sendable (URL) throws -> [RouterAction<Route>]?) {
        self.block = block
    }

    public func resolve(url: URL) throws -> [RouterAction<Route>]? {
        try block(url)
    }
}
