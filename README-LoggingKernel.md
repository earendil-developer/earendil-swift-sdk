# LoggingKernel

A minimal, dependency-free logging *façade* — the substrate every
Foundation emits diagnostics through without pulling a backend, a vendor,
or an opinion about *where* logs go. Modelled on swift-log.

- **Tier**: Kernel (zero deps, safe as a universal dependency)
- **Depends on**: Nothing
- **Consumed by**: `NetworkFoundation`, `PersistenceFoundation`,
  `AuthFoundation`, `DesignFoundation`, `RouterFoundation`,
  `FeatureFlagsFoundation`, `SystemPermissionsFoundation`,
  `ConnectivityFoundation`, `ErrorReportingFoundation`, `RouterPersistence`

---

## What's inside

| Piece | Purpose |
|---|---|
| `Logger` | A `Sendable` value type callers hold; emits `LogEntry`s through a handler |
| `LogLevel` | `trace < debug < info < notice < warning < error < critical` |
| `LogEntry` | A fully-resolved record (level, label, message, metadata, source loc) |
| `LogHandler` | The synchronous transport protocol backends implement |
| `LoggingSystem` | One-shot `bootstrap` that sets the ambient handler + level |

Ships four handlers: `OSLogHandler` (the default, bridges to Apple's
unified logging), `NoOpLogHandler`, `CompositeLogHandler` (fan-out), and
`RecordingLogHandler` (test assertions).

---

## Two consumption models

**Ambient** — resolves through the bootstrapped handler. Logging is the
*one* cross-cutting concern where a global is defensible: a log is a
fire-and-forget side-channel with a safe no-op default.

```swift
// At launch:
LoggingSystem.bootstrap(logLevel: .info) { label in
    Logger(label: label, handler: OSLogHandler())
}

// Anywhere:
let log = Logger(label: "NetworkFoundation")
log.warning("request retried", metadata: ["attempt": "2"])
```

**Injected** — bypasses the global entirely, for tests and DI:

```swift
let recorder = RecordingLogHandler()
let log = Logger(label: "test", handler: recorder, logLevel: .trace)
log.error("boom")
#expect(recorder.entries.map(\.level) == [.error])
```

---

## Levels are cheap when disabled

The message is an `@autoclosure`, gated by the logger's threshold — so
`log.debug(expensiveString())` costs nothing when the level is above
`.debug`. Emit freely.

---

## Observing a kernel that can't depend on you

A Kernel is a leaf: it never depends on another target, **including
`LoggingKernel`**. So `ConcurrencyKernel` (retry/timeout) can't log
directly. When such a primitive has a swallowed-failure site, it exposes
an injected `@Sendable` hook and the calling Foundation — which *does*
import `LoggingKernel` — wires the logging. Observability via dependency
inversion, never a dependency.

---

## Feeding the error-report trail

`ErrorReportingFoundation` ships a `BreadcrumbLogHandler` that turns
`warning`+ entries into breadcrumbs. Install it as one leaf of a
`CompositeLogHandler` next to your real sink — see
[`ErrorReportingFoundation`](README-ErrorReportingFoundation.md).

---

## Why a Kernel?

- **Zero opinion** — no vendor, no destination, no config beyond level
- **Universal utility** — every module needs a place for swallowed failures
- **Zero deps** — pure Swift + `os.log`, safe as a shared foundation
