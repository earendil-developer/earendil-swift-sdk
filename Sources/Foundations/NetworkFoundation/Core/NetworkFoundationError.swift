import Foundation

/// Top-level error type surfaced by `NetworkFoundation`.
///
/// All failures — transport, encoding, decoding, and HTTP-level errors — are
/// funneled through this enum so callers only have to `catch` one type.
///
/// ```swift
/// do {
///     let user: User = try await client.get("/me")
/// } catch NetworkFoundationError.api(let apiError) {
///     print("Server said:", apiError.statusCode)
/// } catch NetworkFoundationError.transport(let underlying) {
///     print("Offline?", underlying)
/// } catch {
///     print("Unexpected:", error)
/// }
/// ```
public enum NetworkFoundationError: Error, LocalizedError, @unchecked Sendable {

    /// The `URLRequest` could not be constructed (bad URL, missing base,
    /// unencodable body, etc.).
    case invalidRequest(reason: String)

    /// The transport layer failed before an HTTP response could be observed
    /// (offline, DNS failure, TLS, timeout, connection reset…).
    case transport(underlying: Error)

    /// The response body was received but could not be decoded into the
    /// requested type.
    case decoding(reason: String, path: String?)

    /// The response could not be interpreted as an HTTP response, or a
    /// required piece of metadata is missing.
    case invalidResponse(reason: String)

    /// The server returned an HTTP status outside the `2xx` success range.
    case api(APIError)

    /// The underlying task was cancelled.
    case cancelled

    public var errorDescription: String? {
        switch self {
        case .invalidRequest(let reason):
            return "Invalid request: \(reason)"
        case .transport(let underlying):
            return "Transport failure: \(underlying.localizedDescription)"
        case .decoding(let reason, let path):
            if let path {
                return "Failed to decode response at '\(path)': \(reason)"
            }
            return "Failed to decode response: \(reason)"
        case .invalidResponse(let reason):
            return "Invalid response: \(reason)"
        case .api(let apiError):
            return apiError.errorDescription
        case .cancelled:
            return "The request was cancelled."
        }
    }

    /// Convenience accessor: the underlying ``APIError`` when this value
    /// is `.api(_)`, otherwise `nil`.
    public var apiError: APIError? {
        if case .api(let apiError) = self { return apiError }
        return nil
    }

    /// Convenience accessor: the HTTP status code when the error carries one.
    public var statusCode: Int? {
        apiError?.statusCode
    }
}
