import Foundation

/// A hook that inspects and mutates traffic on its way in and out of the
/// networking layer.
///
/// The two most common use-cases are:
///
/// - **Adapting outgoing requests** (add `Authorization` headers, correlate
///   requests with tracing identifiers, …)
/// - **Reacting to responses** (refresh an expired token on `401`, translate
///   a maintenance page into a domain error, …)
///
/// Provide only the methods you care about — both have safe defaults.
///
/// ```swift
/// struct BearerTokenInterceptor: NetworkInterceptor {
///     let tokenProvider: @Sendable () async -> String?
///
///     func intercept(request: URLRequest) async throws -> URLRequest {
///         var request = request
///         if let token = await tokenProvider() {
///             request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
///         }
///         return request
///     }
/// }
/// ```
public protocol NetworkInterceptor: Sendable {

    /// Adapt the outgoing `URLRequest` before it is sent.
    func intercept(request: URLRequest) async throws -> URLRequest

    /// Inspect the response for a given request and decide whether to retry.
    ///
    /// Return ``InterceptorAction/retry`` to have the client re-run the
    /// request through the entire interceptor chain (including
    /// ``intercept(request:)``). This is how token-refresh flows plug in.
    func intercept(response: NetworkResponse, for request: URLRequest) async throws -> InterceptorAction
}

public extension NetworkInterceptor {

    func intercept(request: URLRequest) async throws -> URLRequest { request }

    func intercept(response: NetworkResponse, for request: URLRequest) async throws -> InterceptorAction { .proceed }
}

/// Directive returned by ``NetworkInterceptor/intercept(response:for:)``.
public enum InterceptorAction: Sendable, Equatable {

    /// Accept the response as-is.
    case proceed

    /// Re-send the request. The client applies the interceptor chain again,
    /// so a refresh-token interceptor can update the auth header before the
    /// retry runs.
    case retry
}
