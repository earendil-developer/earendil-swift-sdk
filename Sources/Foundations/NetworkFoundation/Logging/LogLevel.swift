import Foundation

/// Severity level attached to a ``NetworkLogger`` emission.
public enum LogLevel: Int, Sendable, Comparable, CaseIterable {

    case debug = 0
    case info = 1
    case warning = 2
    case error = 3

    public static func < (lhs: LogLevel, rhs: LogLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// The token used when composing log lines textually.
    public var symbol: String {
        switch self {
        case .debug: return "·"
        case .info: return "→"
        case .warning: return "!"
        case .error: return "✗"
        }
    }
}
