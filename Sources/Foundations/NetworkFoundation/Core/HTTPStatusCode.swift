import Foundation

/// Convenience helpers over an HTTP status code.
///
/// Prefer these helpers to hand-rolled range checks — `NetworkFoundation`
/// itself uses them to decide when to surface a response as an ``APIError``.
public enum HTTPStatusCode {

    /// `1xx` — informational responses.
    public static func isInformational(_ code: Int) -> Bool { (100..<200).contains(code) }

    /// `2xx` — successful responses.
    public static func isSuccess(_ code: Int) -> Bool { (200..<300).contains(code) }

    /// `3xx` — redirection responses.
    public static func isRedirection(_ code: Int) -> Bool { (300..<400).contains(code) }

    /// `4xx` — client error responses.
    public static func isClientError(_ code: Int) -> Bool { (400..<500).contains(code) }

    /// `5xx` — server error responses.
    public static func isServerError(_ code: Int) -> Bool { (500..<600).contains(code) }

    /// Returns `true` for any error-class status (`4xx` or `5xx`).
    public static func isError(_ code: Int) -> Bool { isClientError(code) || isServerError(code) }
}
