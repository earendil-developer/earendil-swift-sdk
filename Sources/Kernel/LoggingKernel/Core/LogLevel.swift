import Foundation

/// Severity of a log entry, ordered from most to least verbose.
///
/// Levels are `Comparable`, so a ``Logger``'s threshold is a simple
/// `level >= logLevel` check — the message autoclosure is never evaluated
/// below threshold, keeping disabled logging effectively free.
public enum LogLevel: Int, Sendable, Hashable, Comparable, CaseIterable {
    case trace, debug, info, notice, warning, error, critical

    public static func < (lhs: LogLevel, rhs: LogLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

extension LogLevel: CustomStringConvertible {
    public var description: String {
        switch self {
        case .trace:    "trace"
        case .debug:    "debug"
        case .info:     "info"
        case .notice:   "notice"
        case .warning:  "warning"
        case .error:    "error"
        case .critical: "critical"
        }
    }
}
