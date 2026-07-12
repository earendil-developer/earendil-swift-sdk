import Foundation
import ConcurrencyKernel

/// A ``TokenStore`` that keeps the current credential in memory and
/// coalesces concurrent refresh attempts.
///
/// Handy for prototyping and for the vast majority of freelance projects.
/// For persistence across launches, wrap it in a Keychain-backed store that
/// hydrates it at app start.
///
/// ```swift
/// let store = InMemoryTokenStore(
///     initial: .bearer(existingJWT),
///     refresher: { current in
///         // Call your refresh endpoint here. `refreshRESTClient` is a
///         // *separate* RESTClient that does NOT install this interceptor,
///         // otherwise you'd recurse forever.
///         let refreshed: TokenPair = try await refreshRESTClient.post(
///             "/oauth/token",
///             body: RefreshRequest(refreshToken: currentRefreshToken)
///         )
///         return .bearer(refreshed.accessToken)
///     }
/// )
/// ```
public actor InMemoryTokenStore: TokenStore {

    /// Signature of the refresh callback. Receives the currently stored
    /// credential (which may embed a refresh token in a case-specific way)
    /// and returns the fresh one, or `nil` to force a re-login.
    public typealias Refresher = @Sendable (Credential?) async throws -> Credential?

    private var credential: Credential?
    private let refresher: Refresher?
    private let refreshCoalescer = TaskCoalescer<String, Credential?>()

    public init(initial: Credential? = nil, refresher: Refresher? = nil) {
        self.credential = initial
        self.refresher = refresher
    }

    /// Overwrite the current credential — call this after a successful
    /// sign-in, or `nil` on sign-out.
    ///
    /// Any in-flight refresh continues to completion — its result may
    /// overwrite the value you just set. Matches the original store's
    /// semantics before the ``TaskCoalescer`` refactor.
    public func setCredential(_ credential: Credential?) {
        self.credential = credential
    }

    // MARK: - TokenStore

    public func currentCredential() -> Credential? { credential }

    public func refreshCredential() async throws -> Credential? {
        guard let refresher else { return nil }

        // TaskCoalescer guarantees a single in-flight refresh at any time,
        // even under a burst of concurrent 401s.
        let current = credential
        let new = try await refreshCoalescer.value(for: "refresh") {
            try await refresher(current)
        }
        credential = new
        return new
    }
}
