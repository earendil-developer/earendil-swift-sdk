import Foundation
import LoggingKernel

/// A ``LogHandler`` that turns log entries into ``Breadcrumb``s on an
/// ``ErrorReporter``, so the diagnostic log stream feeds the "how did we
/// get here?" trail attached to the next reported error.
///
/// This is the one sanctioned coupling between the two observability
/// tiers, and it points in the safe direction: `ErrorReportingFoundation`
/// (an edge Foundation) depends on `LoggingKernel` (the Kernel
/// façade) — never the reverse. Install it as one leaf of a
/// ``CompositeLogHandler`` alongside your real sink:
///
/// ```swift
/// let reporter = SentryReporter(...)
/// LoggingSystem.bootstrap { label in
///     Logger(label: label, handler: CompositeLogHandler([
///         OSLogHandler(),
///         BreadcrumbLogHandler(reporter: reporter)   // warning+ → breadcrumbs
///     ]))
/// }
/// ```
///
/// Only entries at or above ``minimumLevel`` (default ``LogLevel/warning``)
/// become breadcrumbs — trace/debug/info noise would drown the trail.
public struct BreadcrumbLogHandler: LogHandler {

    private let reporter: any ErrorReporter
    private let minimumLevel: LogLevel

    public init(reporter: any ErrorReporter, minimumLevel: LogLevel = .warning) {
        self.reporter = reporter
        self.minimumLevel = minimumLevel
    }

    public func log(_ entry: LogEntry) {
        guard entry.level >= minimumLevel else { return }

        let breadcrumb = Breadcrumb(
            timestamp: entry.timestamp,
            category: entry.label,
            message: entry.message,
            severity: Self.severity(for: entry.level),
            data: entry.metadata
        )

        // `LogHandler/log(_:)` is synchronous and never blocks the caller;
        // `ErrorReporter/addBreadcrumb(_:)` is async. Fire-and-forget onto a
        // task — breadcrumbs are best-effort context, not control flow.
        let reporter = reporter
        Task { await reporter.addBreadcrumb(breadcrumb) }
    }

    /// Map a ``LogLevel`` onto the reporter's ``ErrorSeverity``. Only
    /// `.warning` and above reach here in practice, but the full table
    /// keeps a custom ``minimumLevel`` honest.
    private static func severity(for level: LogLevel) -> ErrorSeverity {
        switch level {
        case .trace, .debug: .debug
        case .info, .notice: .info
        case .warning:       .warning
        case .error:         .error
        case .critical:      .fatal
        }
    }
}
