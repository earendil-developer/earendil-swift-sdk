# AuthFoundation

The credential model, token stores, and network interceptor that make
`NetworkFoundation` requests authenticated.

- **Tier**: Foundation
- **Depends on**: `NetworkFoundation`, `PersistenceFoundation`, `ConcurrencyKernel`

The only Foundation-to-Foundation dependency in the package, and by
design: credentials are inseparable from the transport that carries
them and the vault that stores them.

---

## What ships

| Type | Purpose |
|---|---|
| `Credential` | Enum modelling six auth schemes (Bearer, Basic, custom header/query…) |
| `TokenStore` (protocol) | "Where do I get and refresh the current credential?" |
| `InMemoryTokenStore` | Volatile store — prototypes, tests |
| `KeychainTokenStore` | Persisted store via `PersistenceFoundation.KeychainStorage` |
| `AuthenticatingInterceptor` | Injects credentials into every `NetworkFoundation` request, handles `401` refresh |

---

## The `Credential` enum

Six conventional auth schemes. Never construct raw — use the factories:

| Case | Applied as |
|---|---|
| `.bearer(String)` | `Authorization: Bearer <token>` |
| `.token(String)` | `Authorization: Token <token>` |
| `.basic(username:password:)` | `Authorization: Basic <base64>` |
| `.custom(scheme:token:)` | `Authorization: <scheme> <token>` (SSWS, OAuth1, Hawk…) |
| `.apiKeyHeader(field:value:)` | `<field>: <value>` header |
| `.apiKeyQuery(name:value:)` | `?<name>=<value>` query param |

`Credential.apply(to request:)` returns a mutated `URLRequest` with the
scheme applied — used internally by `AuthenticatingInterceptor` but
exposed for tests and one-off use.

---

## Token stores

Both stores share the same `TokenStore` protocol and coalesce concurrent
refresh attempts via `TaskCoalescer` from `ConcurrencyKernel` — a
burst of 10 parallel 401s produces **one** actual refresh call, not 10.

### InMemoryTokenStore

```swift
let store = InMemoryTokenStore(
    initial: .bearer(existingJWT),
    refresher: { current in
        let refreshed: TokenPair = try await refreshClient.post(
            "/oauth/token",
            body: RefreshRequest(refreshToken: extractRefresh(from: current))
        )
        return .bearer(refreshed.accessToken)
    }
)
```

### KeychainTokenStore

Same API, credential is JSON-encoded via a versioned envelope
(`StoredCredential`) so future changes to `Credential` don't silently
break stored data.

```swift
let store = KeychainTokenStore(
    storage: KeychainStorage(service: "com.acme.tokens"),
    refresher: { current in try await refresh(current) }
)
```

---

## Authenticating requests

Register the interceptor when building your `RESTClient`:

```swift
let client = RESTClient(
    configuration: config,
    interceptors: [
        AuthenticatingInterceptor(tokenStore: store)
    ]
)
```

The interceptor:
1. Attaches the current credential (via `TokenStore.currentCredential()`)
   to every outgoing request.
2. On a `401` response, calls `TokenStore.refreshCredential()` and
   retries the original request **once** with the fresh credential.
3. If the refresh returns `nil`, the `401` propagates to the caller
   (typical logout signal).

Concurrent 401s from separate requests all await the same in-flight
refresh — no herd of refresh calls, no lost tokens.

---

## Refresh callback contract

The `refresher` closure receives the current credential (may be `nil`)
and must return the fresh one, or `nil` to signal "give up — force
re-login".

**Critical**: use a *separate* `RESTClient` that does NOT install this
same interceptor for the refresh call itself. Otherwise a failing
refresh triggers a refresh → recursion.

```swift
let refreshClient = RESTClient(configuration: config)   // no interceptor

let store = KeychainTokenStore(
    storage: KeychainStorage(service: "com.acme.tokens"),
    refresher: { current in
        // hit /oauth/token via refreshClient, decode, return new credential
    }
)
```

---

## Testing

`InMemoryTokenStore` covers the vast majority of unit-test scenarios.
`KeychainTokenStore` has live-fire tests that write to a scoped Keychain
service and clean up after themselves.

```swift
@Test("interceptor triggers refresh on 401, then retries")
func retryOn401() async throws {
    let store = InMemoryTokenStore(
        initial: .bearer("stale"),
        refresher: { _ in .bearer("fresh") }
    )
    let stub = StubNetworkClient(stubs: [.response(unauthorized), .response(success)])
    let interceptor = AuthenticatingInterceptor(tokenStore: store)
    // …
}
```

---

## Companion targets

- [`RouterAuth`](README-RouterAuth.md) — guards protected routes when
  no credential is present
- [`PersistenceFoundation`](README-PersistenceFoundation.md) — provides
  the Keychain backend
- [`NetworkFoundation`](README-NetworkFoundation.md) — provides the
  interceptor protocol and REST client this hooks into
