# ConcurrencyKernel

Small, dependency-free utilities that fill the gaps in Swift's stdlib
concurrency toolkit — the ones every app ends up hand-rolling and
getting subtly wrong.

- **Tier**: Kernel (zero deps, safe as a universal dependency)
- **Depends on**: Nothing
- **Consumed by**: `NetworkFoundation`, `AuthFoundation`,
  `ConnectivityFoundation`, and any app code

---

## What's inside

Three focused families, each solving one specific pain point:

| Family | Type | Purpose |
|---|---|---|
| **Retry** | `retry(policy:operation:)` + `RetryPolicy` | Automatic re-attempts with configurable backoff/jitter/predicate |
| **Timeout** | `withTimeout(_:operation:)` + `TimeoutError` | Bounded deadlines with cancellation propagation |
| **Coalescing** | `TaskCoalescer<Key, Value>` | De-duplicate concurrent async work by key |

---

## Retry

```swift
let user = try await retry(policy: .exponential(maxAttempts: 5)) {
    try await client.fetch(endpoint)
}
```

`RetryPolicy` knobs: `maxAttempts`, `initialDelay`, `backoffMultiplier`,
`maxDelay`, `jitter` (0…1, symmetric), and a `shouldRetry: (Error) -> Bool`
predicate.

Presets:
- `.default` — 3 attempts, 200ms initial, ×2 backoff, 20% jitter
- `.immediate(maxAttempts:)` — no delay
- `.exponential(maxAttempts:initialDelay:maxDelay:)` — classic exp

Cancellation is honoured: `Task.sleep` between attempts is interruptible,
and a `CancellationError` short-circuits the loop without another retry.

---

## Timeout

```swift
let data = try await withTimeout(.seconds(15)) {
    try await heavyUpload()
}
```

Races the operation against a `Task.sleep(for: duration)`. Whichever
completes first wins; the other is cancelled through structured
concurrency — so no runaway work continues in the background.

Throws `TimeoutError(duration:)` when the deadline expires. Any error
thrown by the operation propagates verbatim.

---

## TaskCoalescer

Deduplicates concurrent async work keyed by an identifier. The
canonical use case: **N callers hitting a `refreshToken()` path at the
same moment produce ONE actual refresh request**, not N.

```swift
actor Auth {
    private let coalescer = TaskCoalescer<String, Credential>()

    func refreshedCredential() async throws -> Credential {
        try await coalescer.value(for: "current") {
            try await refresher.refresh()   // runs exactly once
        }
    }
}
```

Semantics:
- If a task with the key is in flight, subsequent callers await it.
- Once it resolves, the entry is cleared. Next call re-executes.
- It's a **coalescer**, not a cache. Add a cache layer if you also
  want result memoisation.

APIs: `value(for:operation:)`, `cancel(_:)`, `cancelAll()`,
`inFlightCount`.

---

## Common combos

```swift
// Retry + timeout + coalescer, together
try await coalescer.value(for: "sync") {
    try await retry(policy: .exponential(maxAttempts: 3)) {
        try await withTimeout(.seconds(20)) {
            try await syncService.pullChanges()
        }
    }
}
```

In four lines: only one sync in flight, retry 3× with backoff, each
attempt capped at 20 seconds.

---

## Testing

The primitives themselves have no state, so testing is straightforward:

```swift
@Test("exhausts attempts and rethrows the last error")
func exhausts() async throws {
    let counter = Counter()
    await #expect(throws: TransientError.self) {
        try await retry(policy: .immediate(maxAttempts: 3)) {
            await counter.bump()
            throw TransientError()
        }
    }
    #expect(await counter.count == 3)
}
```

See `Tests/Kernel/ConcurrencyKernelTests/` for the reference suite.

---

## Why a Kernel?

`ConcurrencyKernel` was carved out as a Kernel because it has:

- **Zero opinion** — no error domain, no config, no environment
- **Universal utility** — retry/timeout/coalescing show up in networking,
  auth, persistence, sync, IPC
- **Zero deps** — pure Swift, safe as a shared foundation

If you find yourself writing "my own retry" or "my own coalescer" —
reach for these first.
