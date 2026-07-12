import Foundation

/// # ErrorReportingFoundation
///
/// A provider-agnostic contract for shipping errors to a crash / error
/// reporting backend (Sentry, Bugsnag, Crashlytics, Datadog RUM, or a
/// custom HTTP endpoint).
///
/// The library defines *what* an error reporter must do — report an
/// error with severity and context, drop breadcrumbs, attach user
/// identity — and ships three ready-to-use implementations:
///
/// - ``NoOpErrorReporter`` for previews, tests, and opted-out runtimes.
/// - ``CompositeErrorReporter`` to fan out one report to several sinks.
/// - ``RecordingErrorReporter`` for unit tests that assert on the
///   sequence of dispatched reports.
///
/// Concrete provider adapters (SentryReporter, CrashlyticsReporter, ...)
/// live in each app — this package intentionally ships zero vendor deps.
public enum ErrorReportingFoundation {
    public static let version = "1.0.0"
}
