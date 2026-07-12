import Foundation
import NetworkFoundation
import LoggingKernel

/// A ``NetworkInterceptor`` that attaches the current ``Credential`` from a
/// ``TokenStore`` to every outgoing request and, on `401 Unauthorized`, asks
/// the store to refresh and replays the request once.
///
/// ```swift
/// let store = InMemoryTokenStore(
///     initial: .bearer(existingJWT),
///     refresher: { _ in .bearer(try await refreshFlow()) }
/// )
/// let client = RESTClient(
///     configuration: config,
///     interceptors: [AuthenticatingInterceptor(tokenStore: store)]
/// )
/// ```
///
/// The interceptor is idempotent per request — the underlying
/// ``URLSessionNetworkClient`` guards against retry loops even if the store
/// mis-signals a refresh on every response.
public struct AuthenticatingInterceptor: NetworkInterceptor {

    private let tokenStore: any TokenStore
    private let attemptRefreshOnUnauthorized: Bool
    private let logger: Logger

    public init(
        tokenStore: any TokenStore,
        attemptRefreshOnUnauthorized: Bool = true,
        logger: Logger = Logger(label: "AuthFoundation")
    ) {
        self.tokenStore = tokenStore
        self.attemptRefreshOnUnauthorized = attemptRefreshOnUnauthorized
        self.logger = logger
    }

    public func intercept(request: URLRequest) async throws -> URLRequest {
        guard let credential = await tokenStore.currentCredential() else { return request }
        return credential.apply(to: request)
    }

    public func intercept(response: NetworkResponse, for request: URLRequest) async throws -> InterceptorAction {
        guard attemptRefreshOnUnauthorized, response.statusCode == 401 else { return .proceed }

        // If refresh throws, surface `.proceed` so the caller receives the
        // original 401 (rather than swallowing it as a silent failure).
        let refreshed: Credential?
        do {
            refreshed = try await tokenStore.refreshCredential()
        } catch {
            logger.warning(
                "token refresh failed after 401; passing the original 401 through",
                metadata: ["error": String(describing: error)]
            )
            return .proceed
        }

        if refreshed != nil {
            logger.debug("token refreshed after 401; retrying request once")
            return .retry
        }
        logger.notice("token refresh yielded no credential after 401; passing 401 through")
        return .proceed
    }
}
