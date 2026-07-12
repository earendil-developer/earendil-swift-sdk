import Foundation

/// An actor-backed reporter that captures every dispatched call for
/// later inspection.
///
/// Mirrors ``AnalyticsFoundation.RecordingAnalyticsTracker`` — designed
/// for unit tests. Errors are captured as a `SendableError` projection so
/// assertions can compare types and messages without wrestling with the
/// (non-`Sendable`) `any Error` existential.
public actor RecordingErrorReporter: ErrorReporter {

    /// Snapshot of one report call.
    public struct Report: Sendable, Hashable {
        public let errorType: String
        public let message: String
        public let severity: ErrorSeverity
        public let context: ErrorContext
    }

    /// Snapshot of one setUser call.
    public struct UserChange: Sendable, Hashable {
        public let userID: String?
        public let traits: [String: String]
    }

    public private(set) var reports: [Report] = []
    public private(set) var breadcrumbs: [Breadcrumb] = []
    public private(set) var userChanges: [UserChange] = []
    public private(set) var tags: [String: String] = [:]
    public private(set) var clearCount: Int = 0

    public init() {}

    public func report(_ error: any Error, severity: ErrorSeverity, context: ErrorContext) async {
        let localized = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        reports.append(Report(
            errorType: String(reflecting: type(of: error)),
            message: localized,
            severity: severity,
            context: context
        ))
    }

    public func addBreadcrumb(_ breadcrumb: Breadcrumb) async {
        breadcrumbs.append(breadcrumb)
    }

    public func setUser(_ userID: String?, traits: [String: String]) async {
        userChanges.append(UserChange(userID: userID, traits: traits))
    }

    public func setTag(_ key: String, value: String?) async {
        if let value {
            tags[key] = value
        } else {
            tags.removeValue(forKey: key)
        }
    }

    public func clearContext() async {
        tags.removeAll()
        breadcrumbs.removeAll()
        clearCount += 1
    }

    /// Drop every recorded call — for reusing an instance across tests.
    public func clear() {
        reports.removeAll()
        breadcrumbs.removeAll()
        userChanges.removeAll()
        tags.removeAll()
        clearCount = 0
    }
}
