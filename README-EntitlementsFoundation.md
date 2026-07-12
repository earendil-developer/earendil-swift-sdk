# EntitlementsFoundation

A backend-agnostic contract for answering "does the user have access
to X?". Read-only by design — the *acquisition* flow (purchase,
subscription, promo redemption) lives elsewhere and *writes* into the
provider that consumers of this target read from.

- **Tier**: Foundation
- **Depends on**: Nothing

---

## Why it's separate from payments

Payment providers (StoreKit 2, Stripe, RevenueCat, custom backend) have
wildly divergent models — JWS transactions vs `PaymentIntent` vs REST
grants. A common "PaymentProvider" abstraction ends up either too thin
to use (`purchase(id) -> Result`) or leaky (forcing `as?` casts to
recover provider-specific behavior).

**EntitlementsFoundation solves the read side only** — the 90 % of
your codebase that just needs "is the user Pro?". The acquisition
flow (paywall + StoreKit / Apple Pay / …) stays provider-specific and
writes its result into any `EntitlementsProvider`.

---

## The status type

```swift
public enum EntitlementStatus: Sendable, Hashable, Codable {
    case notEntitled
    case entitled(expiresAt: Date?)       // nil = lifetime
    case inGracePeriod(until: Date)       // renewal failed, still granted
    case inBillingRetry(until: Date)      // store is retrying, still granted

    var isActive: Bool               // union of the three granting cases
    var expiresAt: Date?             // when the entitlement lapses
    var needsBillingAttention: Bool  // grace + retry
}
```

The four cases are the smallest set that lets consumer code make
correct product decisions without knowing which backend supplied the
data. `Codable` on the enum means the status can be persisted, snapshot-
tested, or shipped over the wire.

---

## The provider protocol

```swift
public protocol EntitlementsProvider<Entitlement>: Sendable {
    associatedtype Entitlement: EntitlementRepresentable  // Hashable + Sendable + Codable

    func status(of entitlement: Entitlement) async -> EntitlementStatus
    func statuses(of entitlements: Set<Entitlement>) async -> [Entitlement: EntitlementStatus]

    func updates() -> AsyncStream<EntitlementChange<Entitlement>>
    func refresh() async throws
}
```

- `status(of:)` — single read.
- `statuses(of:)` — batch read (default: N sequential calls; override
  in providers that can batch server-side).
- `updates()` — a live stream emitted on transitions. Consumer UIs
  observe this to stay in sync after a purchase, refund, or expiry.
- `refresh()` — force a re-fetch. Default no-op for in-memory
  providers.

Plus a convenience extension:

```swift
extension EntitlementsProvider {
    func isActive(_ entitlement: Entitlement) async -> Bool  // shortcut
}
```

---

## Ship-in-the-box providers

| Provider | Use case |
|---|---|
| `NoOpEntitlementsProvider<E>` | Fixed status — permissive preview ("everything Pro") or locked-down preview ("everything paywalled"). |
| `InMemoryEntitlementsProvider<E>` (actor) | Mutable, actor-backed with live `updates()` stream. `set(_:for:)`, batch `set(_:)`, `clear(_:)`, `reset()`. Tests, previews, debug menus. |

Real providers (StoreKit, RevenueCat, backend REST) are app-owned —
same pattern as `FeatureFlagsFoundation`.

---

## Modeling your entitlement vocabulary

```swift
enum AppEntitlement: String, EntitlementRepresentable {
    case proMonthly
    case proYearly
    case removeAds
    case earlyAccess
}

let provider = InMemoryEntitlementsProvider<AppEntitlement>(statuses: [
    .proMonthly: .entitled(expiresAt: .now.addingTimeInterval(30 * 86_400))
])

if await provider.isActive(.proMonthly) {
    // show Pro UI
}
```

---

## Wiring it to acquisition flows

The kit doesn't ship a payment layer — the app plugs its own. Once a
purchase completes, write the result into the provider:

```swift
// After a successful StoreKit purchase
let expiry = transaction.expirationDate
await entitlements.set(.entitled(expiresAt: expiry), for: .proMonthly)
```

Observers on `updates()` (paywall dismissal, UI refresh, analytics
event) fire automatically.

For a StoreKit 2 provider, forward `Transaction.updates` into your
entitlements store:

```swift
Task {
    for await verification in Transaction.updates {
        guard case .verified(let t) = verification else { continue }
        await entitlements.set(
            t.revocationDate == nil
                ? .entitled(expiresAt: t.expirationDate)
                : .notEntitled,
            for: mapProductToEntitlement(t.productID)
        )
        await t.finish()
    }
}
```

---

## Router gating

Bridging entitlements to the existing
[`PermissionGuardMiddleware`](README-RouterPermissions.md) is what
[`EntitlementsPermissions`](README-EntitlementsPermissions.md) does in
about ten lines — active → `granted`, otherwise → `denied`. The gate
callback becomes the paywall trigger:

```swift
PermissionGuardMiddleware(
    provider: EntitlementsPermissionProvider(entitlements),
    requirement: { route in
        switch route {
        case .exportPDF:  .proMonthly
        case .adFreeView: .removeAds
        default:          nil
        }
    },
    autoRequest: false,
    onDenied: { route, entitlement, _ in
        await router.present(.paywall(unlocking: entitlement), as: .sheet())
    }
)
```

---

## Live updates in SwiftUI

Observe transitions to keep the UI honest without polling:

```swift
struct RootView: View {
    @Environment(\.entitlements) private var entitlements
    @State private var isPro = false

    var body: some View {
        Content(isPro: isPro)
            .task {
                for await change in entitlements.updates() where change.entitlement == .proMonthly {
                    isPro = change.status.isActive
                }
            }
    }
}
```

---

## Testing

`InMemoryEntitlementsProvider` covers seeding, mutation, and stream
observation without any StoreKit setup:

```swift
@Test("paywall gate flips when the entitlement is granted")
func flipsOnGrant() async throws {
    let entitlements = InMemoryEntitlementsProvider<AppEntitlement>()
    // exercise the SUT, expect denial
    // …
    await entitlements.set(.entitled(expiresAt: nil), for: .proMonthly)
    // exercise again, expect grant
}
```

Observe `updates()` in tests by grabbing the stream *before* the
mutation — the actor registers the continuation on the next hop, so
give it a tick if you race the first yield.

---

## What's *not* here (by design)

- Any payment / purchase flow — see the app-owned StoreKit / Apple
  Pay / Stripe layer.
- Any UI — paywalls, "renewal failed" banners, and settings pages
  belong to the app.
- Server-side receipt validation — the flow layer writes the result
  post-validation into the provider.
