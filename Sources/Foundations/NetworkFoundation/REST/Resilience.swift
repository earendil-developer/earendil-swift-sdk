import Foundation
import ConcurrencyKernel

/// Opt-in resilience layer wrapping every request sent by a ``RESTClient``.
///
/// Attach a `Resilience` to a client and every call — `get`, `post`,
/// `send`, `sendRaw`, download, upload — is transparently wrapped in
/// retry / timeout logic. No per-call boilerplate, no risk of forgetting
/// to wrap a single endpoint.
///
/// ```swift
/// let client = RESTClient(
///     configuration: config,
///     interceptors: [AuthenticatingInterceptor(tokenStore: store)],
///     resilience: Resilience(
///         retryPolicy: .networkDefault(),
///         timeout: .seconds(20)
///     )
/// )
/// ```
///
/// Passing ``Resilience/none`` (the default) preserves the original
/// zero-overhead behaviour — no extra Task groups, no retry loops.
public struct Resilience: Sendable {

    /// The retry policy, or `nil` to attempt each request exactly once.
    public let retryPolicy: RetryPolicy?

    /// A hard deadline applied to *each* attempt (not to the total time
    /// spent retrying). `nil` means "trust `URLRequest.timeoutInterval`".
    public let timeout: Duration?

    public init(retryPolicy: RetryPolicy? = nil, timeout: Duration? = nil) {
        self.retryPolicy = retryPolicy
        self.timeout = timeout
    }

    /// No retry, no timeout — the default. Behaves identically to the
    /// pre-Resilience `RESTClient`.
    public static let none = Resilience()
}

public extension RetryPolicy {

    /// A ``RetryPolicy`` tailored to HTTP calls handled by ``RESTClient``.
    ///
    /// Retries only errors that could reasonably succeed on a second try:
    /// transport failures, and HTTP `5xx` responses. `4xx` responses,
    /// decoding failures, `invalidRequest`, and `cancelled` are surfaced
    /// immediately without retrying.
    ///
    /// - Parameters:
    ///   - maxAttempts: Total attempts, including the first. Defaults to `3`.
    ///   - initialDelay: Delay before the second attempt. Defaults to `300 ms`.
    ///   - maxDelay: Ceiling on the delay between attempts. Defaults to `10 s`.
    static func networkDefault(
        maxAttempts: Int = 3,
        initialDelay: Duration = .milliseconds(300),
        maxDelay: Duration = .seconds(10)
    ) -> RetryPolicy {
        RetryPolicy(
            maxAttempts: maxAttempts,
            initialDelay: initialDelay,
            backoffMultiplier: 2.0,
            maxDelay: maxDelay,
            jitter: 0.25,
            shouldRetry: { error in
                guard let networkError = error as? NetworkFoundationError else {
                    // Non-NetworkFoundation errors bubble up unretried.
                    return false
                }
                switch networkError {
                case .transport:
                    return true
                case .api(let apiError):
                    return (500...599).contains(apiError.statusCode)
                case .invalidRequest, .decoding, .invalidResponse, .cancelled:
                    return false
                }
            }
        )
    }
}
