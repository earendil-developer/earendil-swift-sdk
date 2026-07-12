# AnalyticsFoundation

A provider-agnostic analytics contract. Define **what** an analytics
tracker can do — the app plugs in Mixpanel, Amplitude, Segment,
Firebase, PostHog, a custom HTTP backend, or a fan-out over several.

- **Tier**: Foundation
- **Depends on**: Nothing

---

## The five verbs

```swift
public protocol AnalyticsTracker: Sendable {
    func track(_ event: AnalyticsEvent) async
    func screen(_ name: String, properties: AnalyticsProperties) async
    func identify(userID: String, traits: AnalyticsProperties) async
    func reset() async                             // logout
    func setConsent(_ consent: AnalyticsConsent) async
}
```

Convenience extensions expose `tracker.track("name", properties: […])`
and `tracker.screen("Home")` for the common case.

---

## Type-safe payload

```swift
let properties: AnalyticsProperties = [
    "source":  "email",
    "count":   3,
    "revenue": 12.5,
    "premium": true
]
```

`AnalyticsProperties` wraps `[String: AnalyticsValue]`. `AnalyticsValue`
is an enum (`.string`, `.int`, `.double`, `.bool`, `.date`, `.null`)
with `ExpressibleBy*Literal` conformances — no `Any` boxing, everything
JSON-safe.

`AnalyticsEvent` is a value type: `name`, `properties`, `timestamp`.

`AnalyticsProperties.merging(_:)` layers context (session →
screen → event) without stringly-typed helpers.

---

## Ship-in-the-box trackers

| Tracker | Use case |
|---|---|
| `NoOpAnalyticsTracker` | Previews, opted-out runtimes, default env value |
| `CompositeAnalyticsTracker([...])` | Fan-out concurrent (TaskGroup) — Mixpanel + Firebase + custom in parallel |
| `RecordingAnalyticsTracker` (actor) | Unit tests — captures every call for assertion |

---

## Provider adapters (you write these)

Adapters are 20–30 lines each. Example skeleton for Mixpanel:

```swift
import Mixpanel

struct MixpanelTracker: AnalyticsTracker {
    let instance: MixpanelInstance

    func track(_ event: AnalyticsEvent) async {
        instance.track(event: event.name, properties: convert(event.properties))
    }
    func screen(_ name: String, properties: AnalyticsProperties) async {
        instance.track(event: "Screen: \(name)", properties: convert(properties))
    }
    func identify(userID: String, traits: AnalyticsProperties) async {
        instance.identify(distinctId: userID)
        instance.people.set(properties: convert(traits))
    }
    func reset() async { instance.reset() }
    func setConsent(_ consent: AnalyticsConsent) async {
        consent == .granted ? instance.optInTracking() : instance.optOutTracking()
    }

    private func convert(_ props: AnalyticsProperties) -> [String: MixpanelType] {
        // Map AnalyticsValue → MixpanelType
    }
}
```

Same pattern for `FirebaseAnalyticsTracker`, `AmplitudeTracker`,
`SegmentTracker`, `PostHogTracker`, or an HTTP-backed `AcmeTracker`.

---

## SwiftUI integration

Environment injection + auto screen tracking:

```swift
@main
struct AuraApp: App {
    let tracker = CompositeAnalyticsTracker([mixpanel, firebase])

    var body: some Scene {
        WindowGroup { AppRoot() }
            .analyticsTracker(tracker)          // injected into env
    }
}

struct HomeScreen: View {
    @Environment(\.analyticsTracker) var tracker

    var body: some View {
        Button("Sign up") {
            Task { await tracker.track("signup_tapped", properties: ["cta": "hero"]) }
        }
        .trackScreen("Home", properties: ["variant": "A"])   // fires on .onAppear
    }
}
```

---

## Consent (RGPD-friendly)

```swift
await tracker.setConsent(.granted)   // adapters activate their SDK
await tracker.setConsent(.denied)    // adapters flush + stop, or drop
```

Three cases: `.granted`, `.denied`, `.unknown` — the last one exists
so apps can distinguish "not asked yet" from "opted out".

`CompositeAnalyticsTracker` propagates consent to every child.

---

## Layered context — a senior pattern

```swift
extension AnalyticsTracker {
    func track(_ name: String, in context: AnalyticsProperties, extra: AnalyticsProperties = [:]) async {
        await track(AnalyticsEvent(name: name, properties: context.merging(extra)))
    }
}

let sessionContext: AnalyticsProperties = [
    "ab_test": "checkout_v3",
    "device_tier": "high"
]
await tracker.track("cta_tapped", in: sessionContext, extra: ["cta_id": "hero"])
// → { ab_test: "checkout_v3", device_tier: "high", cta_id: "hero" }
```

Apps commonly wrap with a `AnalyticsService` layer that maintains
session/screen context and exposes typed events.

---

## What lives *outside* this target

- Provider SDKs and their adapters — user-owned
- Batching, retry, sampling, enrichment — trivial to build as decorators
  wrapping any `AnalyticsTracker`
- Event catalog / naming conventions — an app-level concern

---

## Testing

```swift
@Test("payment flow tracks signup + completed")
func paymentTracks() async throws {
    let tracker = RecordingAnalyticsTracker()
    await service.performCheckout(using: tracker)

    let events = await tracker.events
    #expect(events.map(\.name) == ["signup_started", "signup_completed"])
    #expect(events[1].properties["revenue"] == .double(12.5))
}
```

---

## Companion targets

- [`RouterAnalytics`](README-RouterAnalytics.md) — auto-track every
  screen from `Router` navigation events, no per-view boilerplate
