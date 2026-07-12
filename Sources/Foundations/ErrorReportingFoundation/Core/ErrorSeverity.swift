import Foundation

/// The severity level attached to a reported error.
///
/// The order matches the *de facto* convention used by every major
/// provider — reporters can filter or route based on ``rawValue`` and
/// call sites can compare levels with the natural `<`, `>=`, etc.
public enum ErrorSeverity: String, Sendable, Hashable, Comparable, CaseIterable {

    case debug
    case info
    case warning
    case error
    case fatal

    /// Numeric weight used for `Comparable` conformance. Kept private so
    /// call sites use `<` / `>=` rather than the raw number.
    private var weight: Int {
        switch self {
        case .debug:   0
        case .info:    1
        case .warning: 2
        case .error:   3
        case .fatal:   4
        }
    }

    public static func < (lhs: ErrorSeverity, rhs: ErrorSeverity) -> Bool {
        lhs.weight < rhs.weight
    }
}
