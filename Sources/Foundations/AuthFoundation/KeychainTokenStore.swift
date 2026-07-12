import Foundation
import ConcurrencyKernel
import PersistenceFoundation
import LoggingKernel

/// A ``TokenStore`` that persists the current ``Credential`` in the Keychain
/// via a ``KeychainStorage`` from `PersistenceFoundation`.
///
/// The credential is hydrated lazily on first read and concurrent refresh
/// attempts are coalesced via ``TaskCoalescer`` from `ConcurrencyKernel` —
/// matching the behaviour of ``InMemoryTokenStore``.
///
/// ```swift
/// let store = KeychainTokenStore(
///     storage: KeychainStorage(service: "io.acme.app"),
///     refresher: { current in
///         let refreshed: TokenPair = try await refreshClient.post(
///             "/oauth/token",
///             body: RefreshRequest(refreshToken: currentRefreshToken)
///         )
///         return .bearer(refreshed.accessToken)
///     }
/// )
///
/// let client = RESTClient(
///     configuration: config,
///     interceptors: [AuthenticatingInterceptor(tokenStore: store)]
/// )
/// ```
public actor KeychainTokenStore: TokenStore {

    /// Signature of the refresh callback. Matches
    /// ``InMemoryTokenStore/Refresher``.
    public typealias Refresher = @Sendable (Credential?) async throws -> Credential?

    private let storage: KeychainStorage
    private let keyName: String
    private let refresher: Refresher?
    private let logger: Logger

    private var cached: Credential?
    private var hydrated = false
    private let refreshCoalescer = TaskCoalescer<String, Credential?>()

    public init(
        storage: KeychainStorage,
        keyName: String = "auth.credential",
        refresher: Refresher? = nil,
        logger: Logger = Logger(label: "AuthFoundation")
    ) {
        self.storage = storage
        self.keyName = keyName
        self.refresher = refresher
        self.logger = logger
    }

    /// Overwrite the stored credential — call after a successful sign-in, or
    /// pass `nil` on sign-out.
    ///
    /// Any in-flight refresh continues to completion — its result may
    /// overwrite the value you just set. Matches the original store's
    /// semantics before the ``TaskCoalescer`` refactor.
    public func setCredential(_ credential: Credential?) async throws {
        cached = credential
        hydrated = true
        try await write(credential)
    }

    // MARK: - TokenStore

    public func currentCredential() async -> Credential? {
        if !hydrated {
            await hydrate()
        }
        return cached
    }

    public func refreshCredential() async throws -> Credential? {
        guard let refresher else { return nil }
        if !hydrated {
            await hydrate()
        }

        let current = cached
        // TaskCoalescer guarantees a single in-flight refresh at any time.
        let new = try await refreshCoalescer.value(for: "refresh") {
            try await refresher(current)
        }
        cached = new
        do {
            try await write(new)
        } catch {
            logger.warning(
                "failed to persist refreshed credential to keychain",
                metadata: ["error": String(describing: error)]
            )
        }
        return new
    }

    // MARK: - Persistence

    private func hydrate() async {
        defer { hydrated = true }
        guard let data = try? await storage.data(forKey: keyName) else {
            return
        }
        do {
            cached = try JSONDecoder().decode(StoredCredential.self, from: data).toCredential()
        } catch {
            logger.warning(
                "failed to decode stored credential from keychain",
                metadata: ["error": String(describing: error)]
            )
            cached = nil
        }
    }

    private func write(_ credential: Credential?) async throws {
        let data = credential.flatMap { credential -> Data? in
            do {
                return try JSONEncoder().encode(StoredCredential(credential))
            } catch {
                logger.warning(
                    "failed to encode credential for keychain storage",
                    metadata: ["error": String(describing: error)]
                )
                return nil
            }
        }
        try await storage.setData(data, forKey: keyName)
    }

    // `Credential` deliberately does not conform to `Codable` — this small
    // discriminated struct keeps the persistence format under this module's
    // control, so future changes to `Credential` don't silently rewrite
    // what's already sitting in every user's Keychain.
    private struct StoredCredential: Codable {
        let kind: Kind
        let a: String
        let b: String?

        enum Kind: String, Codable {
            case bearer, token, basic, custom, apiKeyHeader, apiKeyQuery
        }

        init(_ credential: Credential) {
            switch credential {
            case .bearer(let token):
                kind = .bearer;         a = token;    b = nil
            case .token(let token):
                kind = .token;          a = token;    b = nil
            case .basic(let username, let password):
                kind = .basic;          a = username; b = password
            case .custom(let scheme, let token):
                kind = .custom;         a = scheme;   b = token
            case .apiKeyHeader(let field, let value):
                kind = .apiKeyHeader;   a = field;    b = value
            case .apiKeyQuery(let name, let value):
                kind = .apiKeyQuery;    a = name;     b = value
            }
        }

        func toCredential() -> Credential? {
            switch kind {
            case .bearer:
                return .bearer(a)
            case .token:
                return .token(a)
            case .basic:
                guard let b else { return nil }
                return .basic(username: a, password: b)
            case .custom:
                guard let b else { return nil }
                return .custom(scheme: a, token: b)
            case .apiKeyHeader:
                guard let b else { return nil }
                return .apiKeyHeader(field: a, value: b)
            case .apiKeyQuery:
                guard let b else { return nil }
                return .apiKeyQuery(name: a, value: b)
            }
        }
    }
}
