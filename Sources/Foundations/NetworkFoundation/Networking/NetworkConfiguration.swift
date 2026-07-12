import Foundation

/// Runtime configuration applied to every request that flows through a
/// ``NetworkClient`` or ``RESTClient``.
///
/// Configurations are value types — build one per environment (staging,
/// production, tests…) and hand it to the client at construction time.
public struct NetworkConfiguration: Sendable {

    /// The absolute base URL prefixed to every request path.
    public var baseURL: URL

    /// Headers merged into every outgoing request. Per-request headers win
    /// in case of a collision.
    public var defaultHeaders: [String: String]

    /// The timeout applied when a request does not override it.
    public var timeout: TimeInterval

    /// The cache policy applied when a request does not override it.
    public var cachePolicy: URLRequest.CachePolicy

    /// Maximum number of automatic retries the client performs on transient
    /// failures (network errors on idempotent verbs, `5xx` responses).
    /// Interceptor-driven retries are counted independently.
    public var maxTransientRetries: Int

    public init(
        baseURL: URL,
        defaultHeaders: [String: String] = [:],
        timeout: TimeInterval = 30,
        cachePolicy: URLRequest.CachePolicy = .useProtocolCachePolicy,
        maxTransientRetries: Int = 0
    ) {
        self.baseURL = baseURL
        self.defaultHeaders = defaultHeaders
        self.timeout = timeout
        self.cachePolicy = cachePolicy
        self.maxTransientRetries = maxTransientRetries
    }
}
