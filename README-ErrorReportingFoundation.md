# ErrorReportingFoundation

A provider-agnostic contract for shipping errors to a crash/error
reporting backend — Sentry, Bugsnag, Crashlytics, Datadog RUM, or a
custom HTTP endpoint.

- **Tier**: Foundation
- **Depends on**: Nothing

Complementary to [`AnalyticsFoundation`](README-AnalyticsFoundation.md) —
analytics is user-facing behaviour, error reporting is dev-facing signal.

---

## The five verbs

```swift
public protocol ErrorReporter: Sendable {
    func report(_ error: any Error, severity: ErrorSeverity, context: ErrorContext) async
    func addBreadcrumb(_ breadcrumb: Breadcrumb) async
    func setUser(_ userID: String?, traits: [String: String]) async
    func setTag(_ key: String, value: String?) async
    func clearContext() async
}
```

Ergonomic shortcuts via extension: `reporter.report(error)`,
`reporter.report(error, severity: .warning)`,
`reporter.breadcrumb("opened_settings")`.

---

## Core types

| Type | Purpose |
|---|---|
| `ErrorSeverity` | `.debug` < `.info` < `.warning` < `.error` < `.fatal` (Comparable) |
| `ErrorContext` | `tags: [String: String]` (searchable), `extras: [String: String]` (payload), `userID: String?` |
| `Breadcrumb` | Timeline event with `category`, `message`, `severity`, `data`, `timestamp` |

`ErrorContext.merging(_:)` layers context (global → feature → per-call).

---

## Ship-in-the-box reporters

| Reporter | Use case |
|---|---|
| `NoOpErrorReporter` | Previews, opted-out runtimes, default env value |
| `CompositeErrorReporter([...])` | Fan-out concurrent to several sinks |
| `RecordingErrorReporter` (actor) | Unit tests — captures reports + breadcrumbs + user changes |

`CompositeErrorReporter` snapshots the `Error` into a `Sendable`
projection (`typeName` + `localizedDescription`) before crossing task
boundaries — `Error` is not `Sendable` but our projection is.

---

## Provider adapters (you write these)

```swift
import Sentry

struct SentryErrorReporter: ErrorReporter {
    func report(_ error: any Error, severity: ErrorSeverity, context: ErrorContext) async {
        SentrySDK.capture(error: error) { scope in
            scope.setLevel(mapSeverity(severity))
            for (k, v) in context.tags   { scope.setTag(value: v, key: k) }
            for (k, v) in context.extras { scope.setExtra(value: v, key: k) }
            if let userID = context.userID { scope.setUser(SentryUser(userId: userID)) }
        }
    }

    func addBreadcrumb(_ breadcrumb: Breadcrumb) async {
        let crumb = Breadcrumb()
        crumb.category = breadcrumb.category
        crumb.message = breadcrumb.message
        SentrySDK.addBreadcrumb(crumb)
    }
    // …
}
```

Same pattern for `CrashlyticsErrorReporter`, `BugsnagErrorReporter`,
`DatadogRUMReporter`.

---

## Rich context — a real payment failure

```swift
do {
    try await paymentService.charge(cart)
} catch {
    await reporter.report(
        error,
        severity: .error,
        context: ErrorContext(
            tags: [
                "feature": "checkout",
                "payment_method": paymentMethod.rawValue,
                "cart_size_bucket": cart.items.count > 5 ? "large" : "small"
            ],
            extras: [
                "cart_id": cart.id.uuidString,
                "amount": String(cart.total),
                "currency": cart.currency
            ],
            userID: session.userID
        )
    )
    throw error
}
```

Sentry's UI groups by `tags` and shows `extras` inline — invaluable for
support triage.

---

## Breadcrumbs — "how did we get here?"

Sprinkle them at every observable boundary:

```swift
// In the Router middleware
await reporter.addBreadcrumb(Breadcrumb(
    category: "nav",
    message: "push \(route)",
    data: ["route": String(describing: route)]
))

// In the network interceptor
await reporter.addBreadcrumb(Breadcrumb(
    category: "http",
    message: "\(response.statusCode) \(request.method) \(request.url)",
    severity: response.statusCode >= 400 ? .warning : .info
))

// In a feature flag decorator
await reporter.addBreadcrumb(Breadcrumb(
    category: "ff",
    message: "read \(key) = \(value)",
    severity: .debug
))
```

When a crash lands, Sentry ships the last 20-50 breadcrumbs — you see
the user's path leading to the failure.

---

## Login / logout hooks

```swift
// On sign-in
await reporter.setUser(user.id, traits: [
    "plan": user.plan.rawValue,
    "signup_date": ISO8601DateFormatter().string(from: user.signupDate)
])

// On sign-out — critical for privacy
await reporter.clearContext()   // drops user, tags, breadcrumbs
```

---

## Testing

```swift
@Test("payment error is reported with the correct feature tag")
func paymentErrorReported() async throws {
    let reporter = RecordingErrorReporter()
    let service = PaymentService(reporter: reporter)

    _ = try? await service.charge(invalidCart)

    let reports = await reporter.reports
    #expect(reports.count == 1)
    #expect(reports.first?.context.tags["feature"] == "checkout")
    #expect(reports.first?.severity == .error)
}
```

`RecordingErrorReporter.Report` is a `Sendable` snapshot with
`errorType`, `message`, `severity`, `context` — safe to assert across
task boundaries.

---

## What's *not* here (by design)

- Vendor SDKs (Sentry, Bugsnag…) — user-owned adapters
- Actual crash handling / dSYM upload — vendor SDKs do this
- Symbolication — handled by the reporting backend
