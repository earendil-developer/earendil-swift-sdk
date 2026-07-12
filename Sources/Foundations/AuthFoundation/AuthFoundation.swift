/// # AuthFoundation
///
/// A client-agnostic foundation library that bridges `NetworkFoundation`
/// and `PersistenceFoundation` to offer a reusable authentication story:
///
/// - ``Credential`` — the six conventional authentication schemes
///   (Bearer, Token, Basic, custom, header API keys, query API keys).
/// - ``TokenStore`` — the "where do I get the current credential from,
///   and how do I refresh it?" abstraction consumed by
///   ``AuthenticatingInterceptor``.
/// - ``InMemoryTokenStore`` — the default in-memory implementation, useful
///   for prototypes and tests.
/// - ``KeychainTokenStore`` — a Keychain-backed persistent implementation,
///   ready to plug into production apps.
/// - ``AuthenticatingInterceptor`` — a `NetworkInterceptor` that attaches
///   the current credential to every outgoing request and coordinates
///   refresh on `401 Unauthorized`.
///
/// ## Quickstart
///
/// ```swift
/// import NetworkFoundation
/// import AuthFoundation
/// import PersistenceFoundation
///
/// let store = KeychainTokenStore(
///     storage: KeychainStorage(service: "io.acme.app")
/// )
///
/// let client = RESTClient(
///     configuration: config,
///     interceptors: [AuthenticatingInterceptor(tokenStore: store)]
/// )
///
/// // After sign-in:
/// try await store.setCredential(.bearer(accessToken))
/// ```
public enum AuthFoundation {
    /// The current AuthFoundation package version.
    public static let version = "1.0.0"
}
