import Foundation

/// A reporter that discards every call.
///
/// Use as the default environment value, in SwiftUI previews, or in unit
/// tests that don't need to observe reporter interactions.
public struct NoOpErrorReporter: ErrorReporter {

    public init() {}

    public func report(_ error: any Error, severity: ErrorSeverity, context: ErrorContext) async {}
    public func addBreadcrumb(_ breadcrumb: Breadcrumb) async {}
    public func setUser(_ userID: String?, traits: [String: String]) async {}
    public func setTag(_ key: String, value: String?) async {}
    public func clearContext() async {}
}
