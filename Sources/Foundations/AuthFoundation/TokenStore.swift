import Foundation

/// Abstraction over "where do I get the current credential from, and how do
/// I refresh it when it expires?".
///
/// Consumed by ``AuthenticatingInterceptor`` — swap the concrete
/// implementation to plug in Keychain, a `UserDefaults` cache, an
/// `@Observable` singleton, or a fully in-memory store (see
/// ``InMemoryTokenStore``).
///
/// Implementations MUST be safe to call from arbitrary concurrency
/// contexts — typically by being an `actor`.
public protocol TokenStore: Sendable {

    /// The credential to attach to outgoing requests, or `nil` when the user
    /// is not signed in.
    func currentCredential() async -> Credential?

    /// Called by ``AuthenticatingInterceptor`` when a `401` comes back. The
    /// store should exchange the current credential (typically holding a
    /// refresh token alongside) for a fresh one and return it.
    ///
    /// Returning `nil` signals "give up — force the user to sign in again".
    /// Throwing propagates the error to the caller of the original request.
    ///
    /// Implementations are expected to coalesce concurrent refresh attempts
    /// — otherwise a burst of `401`s produces N parallel refresh calls.
    func refreshCredential() async throws -> Credential?
}
