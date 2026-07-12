import Foundation
import AnalyticsFoundation
import RouterFoundation

/// Maps a route value to the metadata an analytics provider expects.
///
/// The library never inspects route contents — the app owns naming
/// conventions, property extraction, and any privacy-sensitive filtering
/// (e.g. hashing user identifiers before they leave the device).
public protocol RouteNamer<Route>: Sendable {

    associatedtype Route: RouteRepresentable

    /// The screen name and properties for `route`, or `nil` to skip
    /// tracking this particular route (e.g. transient / debug routes).
    func metadata(for route: Route) -> ScreenMetadata?
}

/// The result of naming a route — a screen title and an optional bag of
/// analytics properties to attach to the resulting `screen` call.
public struct ScreenMetadata: Sendable, Hashable {

    public let name: String
    public let properties: AnalyticsProperties

    public init(name: String, properties: AnalyticsProperties = [:]) {
        self.name = name
        self.properties = properties
    }
}

/// A closure-based route namer — the common case when the naming logic is
/// a simple `switch` over the route enum.
///
/// ```swift
/// let namer = ClosureRouteNamer<AppRoute> { route in
///     switch route {
///     case .home:                 ScreenMetadata(name: "Home")
///     case .profile(let userID):  ScreenMetadata(name: "Profile", properties: ["user_id": .string(userID)])
///     case .settings:             ScreenMetadata(name: "Settings")
///     }
/// }
/// ```
public struct ClosureRouteNamer<Route: RouteRepresentable>: RouteNamer {

    private let block: @Sendable (Route) -> ScreenMetadata?

    public init(_ block: @escaping @Sendable (Route) -> ScreenMetadata?) {
        self.block = block
    }

    public func metadata(for route: Route) -> ScreenMetadata? {
        block(route)
    }
}
