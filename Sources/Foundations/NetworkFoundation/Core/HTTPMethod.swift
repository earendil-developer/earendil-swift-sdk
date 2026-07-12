import Foundation

/// A type-safe representation of the standard HTTP verbs supported by
/// `NetworkFoundation`.
public struct HTTPMethod: RawRepresentable, Sendable, Hashable, ExpressibleByStringLiteral {

    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue.uppercased()
    }

    public init(stringLiteral value: String) {
        self.init(rawValue: value)
    }

    public static let get: HTTPMethod = "GET"
    public static let post: HTTPMethod = "POST"
    public static let put: HTTPMethod = "PUT"
    public static let patch: HTTPMethod = "PATCH"
    public static let delete: HTTPMethod = "DELETE"
    public static let head: HTTPMethod = "HEAD"
    public static let options: HTTPMethod = "OPTIONS"
    public static let trace: HTTPMethod = "TRACE"

    /// Returns `true` if the verb is idempotent per RFC 7231.
    public var isIdempotent: Bool {
        switch self {
        case .get, .put, .delete, .head, .options, .trace: return true
        default: return false
        }
    }

    /// Returns `true` if the verb is safe to retry without server-side effects.
    public var isSafe: Bool {
        switch self {
        case .get, .head, .options, .trace: return true
        default: return false
        }
    }
}
