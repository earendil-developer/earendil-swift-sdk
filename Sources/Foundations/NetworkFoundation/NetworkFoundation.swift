/// # NetworkFoundation
///
/// A client-agnostic Swift package for building production-grade networking
/// layers. Ship it once, reuse across every project.
///
/// The package is layered:
///
/// 1. **Pure networking** — ``NetworkClient`` / ``URLSessionNetworkClient``
///    take a `URLRequest` and return a ``NetworkResponse``. Interceptors plug
///    in for auth headers, token refresh, tracing.
/// 2. **REST layer** — ``RESTClient`` sits on top of the pure client and
///    exposes generic `Codable` methods (`get`, `post`, `put`, `patch`,
///    `delete`).
/// 3. **Errors** — everything funnels through
///    ``NetworkFoundationError`` and its ``APIError`` payload.
/// 4. **Logging** — every emission goes through ``NetworkLogger``; the
///    default ``OSNetworkLogger`` wraps `os.Logger`.
///
/// ## Quickstart
///
/// ```swift
/// import NetworkFoundation
///
/// struct User: Decodable, Sendable {
///     let id: Int
///     let name: String
/// }
///
/// let client = RESTClient(
///     configuration: NetworkConfiguration(
///         baseURL: URL(string: "https://api.acme.io")!,
///         defaultHeaders: ["Accept": "application/json"]
///     )
/// )
///
/// let me: User = try await client.get("/users/me")
/// ```
public enum NetworkFoundation {
    /// The current NetworkFoundation package version.
    public static let version = "1.0.0"
}
