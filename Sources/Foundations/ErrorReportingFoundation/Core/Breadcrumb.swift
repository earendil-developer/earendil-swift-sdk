import Foundation

/// A discrete event captured in the timeline that will be attached to
/// the next reported error.
///
/// Breadcrumbs are the answer to "how did we get here?" — a rolling log
/// of navigations, network calls, feature-flag reads, and other signals
/// that a support engineer needs to reproduce the failure. Each
/// reporter implementation buffers its own trail and flushes it
/// alongside the next ``ErrorReporter/report(_:severity:context:)`` call.
public struct Breadcrumb: Sendable, Hashable {

    public let timestamp: Date
    public let category: String
    public let message: String
    public let severity: ErrorSeverity
    public let data: [String: String]

    public init(
        timestamp: Date = .now,
        category: String,
        message: String,
        severity: ErrorSeverity = .info,
        data: [String: String] = [:]
    ) {
        self.timestamp = timestamp
        self.category = category
        self.message = message
        self.severity = severity
        self.data = data
    }
}
