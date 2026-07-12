import Foundation

/// # RouterAnalytics
///
/// Cross-target glue between ``RouterFoundation`` and ``AnalyticsFoundation``.
///
/// Registering an ``AnalyticsRouterMiddleware`` on your router tracks every
/// navigation event as a screen view — no per-screen `.trackScreen(...)`
/// modifier required. The library never assumes the shape of your routes:
/// the app supplies a ``RouteNamer`` that maps each route to a screen
/// name plus optional properties.
public enum RouterAnalytics {
    public static let version = "1.0.0"
}
