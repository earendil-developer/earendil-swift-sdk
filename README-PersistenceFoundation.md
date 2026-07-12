# PersistenceFoundation

Type-safe storage primitives — Keychain, `UserDefaults`, in-memory —
behind a single ergonomic façade.

- **Tier**: Foundation
- **Depends on**: Nothing

Two layered abstractions: a raw `KeyValueStorage` protocol at the bottom
(bytes in/out), a typed `PersistenceStore` on top (Codable in/out via
`StorageKey<T>`).

---

## Architecture

```
┌──────────────────────────────────────────────────────┐
│ Caller                                               │
│   store.save(session, for: .currentSession)          │
└────────────────────┬─────────────────────────────────┘
                     │ Codable in / Codable out
┌────────────────────▼─────────────────────────────────┐
│ PersistenceStore  (actor)                            │
│   JSON encode/decode + typed keys                    │
└────────────────────┬─────────────────────────────────┘
                     │ Data in / Data out
┌────────────────────▼─────────────────────────────────┐
│ KeyValueStorage  (protocol)                          │
│   KeychainStorage · UserDefaultsStorage · InMemory   │
└──────────────────────────────────────────────────────┘
```

---

## Typed keys — the ergonomic core

```swift
struct Session: Codable, Sendable {
    let userID: String
    let token: String
}

extension StorageKey where Value == Session {
    static let currentSession = StorageKey<Session>("session.current")
}

let store = PersistenceStore(storage: KeychainStorage(service: "com.acme.app"))

try await store.save(session, for: .currentSession)
let session = try await store.load(.currentSession)   // Session? — no casts
try await store.remove(.currentSession)
```

Attaching the value type to the key gives compile-time round-trip safety
without threading generics through every call site.

---

## Backends

### KeychainStorage
Wraps the iOS Keychain — the right place for tokens, secrets, biometric-
protected values. Configurable via `KeychainAccessibility`
(`whenUnlocked`, `afterFirstUnlock`, `whenPasscodeSetThisDeviceOnly`…).

```swift
let storage = KeychainStorage(
    service: "com.acme.app",
    accessibility: .whenUnlockedThisDeviceOnly
)
```

Sensitive-value default. **Not** suitable for large payloads (Keychain
has a soft cap).

### UserDefaultsStorage
For app preferences and non-sensitive cached data. Optionally suite-scoped:

```swift
let storage = UserDefaultsStorage(suiteName: "group.com.acme.app")
```

Larger payloads OK, but keep them reasonable (< 4MB).

### InMemoryStorage
Volatile — cleared on app termination. Ideal for tests and previews:

```swift
let store = PersistenceStore(storage: InMemoryStorage())
```

---

## Prefix-scoped storage

Namespacing via `KeyPrefixedStorage` (planned pattern) — coming when
needed. For now, use naming convention (`"auth.token"`, `"router.nav.stack"`).

---

## Error handling

Every operation flows through `PersistenceFoundationError`:

- `.encodingFailed(key:reason:)` — value didn't serialise
- `.decodingFailed(key:reason:)` — stored bytes couldn't be decoded
- `.backendUnavailable(reason:)` — Keychain/UserDefaults returned an error
- `.keyNotFound(key:)` — used sparingly; most reads return `nil` instead

---

## Testing

`PersistenceFoundationTests` uses `InMemoryStorage` end-to-end to keep the
suite fast and side-effect-free. `KeychainStorage` has its own live-fire
tests (writes to a service-scoped Keychain, cleans up after itself).

```swift
@Test("save + load round-trips a Codable value")
func roundTrip() async throws {
    let store = PersistenceStore(storage: InMemoryStorage())
    let session = Session(userID: "42", token: "abc")

    try await store.save(session, for: .currentSession)
    let loaded = try await store.load(.currentSession)

    #expect(loaded == session)
}
```

---

## Companion targets

- [`AuthFoundation`](README-AuthFoundation.md) — uses this for
  `KeychainTokenStore`
- [`RouterPersistence`](README-RouterPersistence.md) — persists the
  navigation stack via a `PersistenceStore`
