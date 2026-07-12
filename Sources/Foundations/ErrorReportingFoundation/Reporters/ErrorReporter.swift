import Foundation

/// The contract every crash / error reporting sink must satisfy.
///
/// The protocol captures the intersection of features shared by Sentry,
/// Bugsnag, Crashlytics, Datadog RUM, and equivalent backends. Provider
/// adapters translate each call to the vendor's SDK; features that don't
/// exist in a given provider degrade to a no-op.
///
/// All methods are `async` for the same reasons as
/// ``AnalyticsFoundation.AnalyticsTracker`` — actor conformance, safe
/// composition, and support for network-backed sinks.
public protocol ErrorReporter: Sendable {

    /// Report an error with severity and structured context.
    func report(
        _ error: any Error,
        severity: ErrorSeverity,
        context: ErrorContext
    ) async

    /// Attach a breadcrumb to the trail that will accompany the next
    /// reported error.
    func addBreadcrumb(_ breadcrumb: Breadcrumb) async

    /// Set the current user identity. Passing `nil` clears it.
    /// Adapters typically attach this to every subsequent report.
    func setUser(_ userID: String?, traits: [String: String]) async

    /// Set a tag applied to every subsequent report until cleared or
    /// overwritten. Use for cross-cutting context — build number,
    /// A/B cohort, feature-flag snapshot.
    func setTag(_ key: String, value: String?) async

    /// Reset user identity, tags, and the breadcrumb trail. Typically
    /// invoked on logout.
    func clearContext() async
}

// MARK: - Ergonomic call sites

public extension ErrorReporter {

    /// Convenience: report an error at ``ErrorSeverity/error`` with no context.
    func report(_ error: any Error) async {
        await report(error, severity: .error, context: .empty)
    }

    /// Convenience: report with severity only.
    func report(_ error: any Error, severity: ErrorSeverity) async {
        await report(error, severity: severity, context: .empty)
    }

    /// Convenience: drop a `.info` breadcrumb with a message.
    func breadcrumb(_ message: String, category: String = "app") async {
        await addBreadcrumb(Breadcrumb(category: category, message: message))
    }
}
