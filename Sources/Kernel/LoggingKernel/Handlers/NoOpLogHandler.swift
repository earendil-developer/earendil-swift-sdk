import Foundation

/// Discards every entry. The safe default for previews, tests, and
/// runtimes that opt out of logging entirely.
public struct NoOpLogHandler: LogHandler {
    public init() {}
    public func log(_ entry: LogEntry) {}
}
