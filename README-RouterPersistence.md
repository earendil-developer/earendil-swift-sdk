# RouterPersistence

Cross-target bridge that persists the navigation stack after each
mutation and offers **crash-safe restoration** at cold start — the user
comes back exactly where they were, without the risk of getting locked
in a crash loop.

- **Tier**: Integration
- **Bridges**: [`RouterFoundation`](README-RouterFoundation.md) ×
  [`PersistenceFoundation`](README-PersistenceFoundation.md)

---

## What ships

| Type | Purpose |
|---|---|
| `StatePersistingMiddleware<Route>` | Router middleware — saves the stack after each mutating action |
| `Router<Route>.restore(...)` | Load a persisted stack (⚠️ unsafe — no crash protection) |
| `Router<Route>.restoreSafely(...)` | Load with launch-marker + crash-counter + TTL defences |
| `Router<Route>.markLaunchStable(...)` | Signal the boot succeeded — clears crash markers |
| `PersistedStack<Route>` | On-disk envelope: `stack` + `savedAt` timestamp |
| `CrashSafeRestoreOptions` | Configuration for the safe path |

---

## ⚠️ The crash-loop trap

A naive save/restore of the navigation stack can lock users out
permanently. Scenario:

1. User navigates to a screen that crashes on presentation.
2. App terminates.
3. Relaunch → restore → same stack → same crash → repeat forever.

`RouterPersistence` ships **`restoreSafely(...)`** as the answer.
`restore(...)` is retained for tests / debug flows and carries a
loud doc-warning.

**Rule of thumb**: production apps use `restoreSafely`, never `restore`.

---

## The crash-safety recipe

Three defences in depth:

### 1. Launch marker
- At the start of `restoreSafely`, write `launchMarker = true`.
- Once the app has proven itself alive (~3s after boot, or on first user
  interaction), call `markLaunchStable(...)` to clear it.
- On the next boot, if the marker is still `true`, the previous launch
  never reached stability → treat with suspicion.

### 2. Consecutive-crash counter
- Increment each time the launch marker was still set at boot.
- Once it crosses `maxConsecutiveCrashes` (default `2`), flush the
  persisted stack and start fresh. The user loses their nav restore
  but reclaims a working app.

### 3. TTL
- Optional. Reject any stack older than `stackTTL`.
- Sensible default: 24 hours. Users rarely expect to resume where they
  were three days ago; and stale stacks are more likely to reference
  now-invalid IDs / removed features.

Bonus (already in the middleware): **modals aren't persisted**. `present`
and `dismiss` don't mutate the persisted stack — modal-triggered crashes
don't reboot.

---

## Setup

```swift
import RouterFoundation
import PersistenceFoundation
import RouterPersistence

extension StorageKey where Value == PersistedStack<AppRoute> {
    static let navStack = StorageKey<PersistedStack<AppRoute>>("router.nav.stack")
}

@main
struct AuraApp: App {
    let store = PersistenceStore(storage: UserDefaultsStorage())
    let options = CrashSafeRestoreOptions(
        stackTTL: .seconds(24 * 3600),
        maxConsecutiveCrashes: 2
    )
    @State private var router: Router<AppRoute>?

    var body: some Scene {
        WindowGroup {
            Group {
                if let router {
                    RouterHost(router: router) { HomeScreen() } destination: { destinationFor($0) }
                } else {
                    ProgressView().task { await bootRouter() }
                }
            }
        }
    }

    func bootRouter() async {
        let initial = (try? await Router<AppRoute>.restoreSafely(
            from: store,
            key: .navStack,
            options: options
        )) ?? []

        router = Router<AppRoute>(
            initialStack: initial,
            middlewares: [
                StatePersistingMiddleware(store: store, key: .navStack)
            ]
        )

        // Mark stable once the app has proven itself alive.
        Task {
            try? await Task.sleep(for: .seconds(3))
            await Router<AppRoute>.markLaunchStable(store: store, options: options)
        }
    }
}
```

Prefer marking stable on the first user interaction (tap, navigation) —
trades a bit of latency for stronger safety.

---

## What gets persisted vs skipped

| Action | Persisted? |
|---|---|
| `push`, `pop`, `popToRoot`, `popTo` | ✅ |
| `setStack`, `replaceTop` | ✅ |
| `present`, `dismiss`, `dismissAll` | ❌ (modals are ephemeral) |
| `showAlert`, `showConfirmationDialog` | ❌ |
| `batch(...)` | ✅ if any nested action mutates the stack |

Persistence errors are **swallowed** by default — a full disk must
never interrupt navigation. Provide `onError:` to observe failures.

---

## Sensitive data

`UserDefaultsStorage` is fine for a normal nav stack. If your routes
carry sensitive identifiers (conversation IDs, banking sessions), use
`KeychainStorage` instead — the library doesn't care, only the
`PersistenceStore` you pass in does.

---

## Testing

```swift
@Test("push persists the resulting stack")
@MainActor
func pushPersists() async throws {
    let store = PersistenceStore(storage: InMemoryStorage())
    let router = Router<TestRoute>(middlewares: [
        StatePersistingMiddleware(store: store, key: .stackKey)
    ])

    try await router.push(.profile(id: "42"))

    let saved = try await store.load(.stackKey)
    #expect(saved?.stack == [.profile(id: "42")])
}

@Test("exhausted crash budget flushes the persisted stack")
@MainActor
func exhaustedBudgetFlushes() async throws {
    let store = PersistenceStore(storage: InMemoryStorage())
    let options = CrashSafeRestoreOptions(maxConsecutiveCrashes: 2)
    try await store.save(PersistedStack(stack: [TestRoute.home]), for: .stackKey)
    // Simulate 2 previous suspicious boots
    try await store.save(true, for: options.launchMarkerKey)
    try await store.save(1, for: options.crashCounterKey)

    let restored = try await Router<TestRoute>.restoreSafely(
        from: store, key: .stackKey, options: options
    )

    #expect(restored.isEmpty)   // budget exhausted → flushed
}
```

See `Tests/Integrations/RouterPersistenceTests/` — covers save path,
naive restore, and the four crash-safe scenarios (fresh install /
suspicious boot / budget exhaustion / TTL).
