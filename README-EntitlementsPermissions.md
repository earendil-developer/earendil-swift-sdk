# EntitlementsPermissions

Cross-target adapter that exposes any
[`EntitlementsProvider`](README-EntitlementsFoundation.md) as a
[`PermissionProvider`](README-PermissionsFoundation.md) — so the same
`PermissionGuardMiddleware` that gates routes on iOS system permissions
also gates them on paid entitlements. No bespoke paywall middleware.

- **Tier**: Integration
- **Bridges**: [`EntitlementsFoundation`](README-EntitlementsFoundation.md)
  × [`PermissionsFoundation`](README-PermissionsFoundation.md)

---

## The problem

An app that gates screens on both:

- iOS system capabilities (camera, location),
- and paid entitlements (Pro, remove ads),

shouldn't need two different middlewares — the shape is the same
("check if I can, present the recovery UI otherwise"). Writing two
middlewares means duplicating batch handling, action inspection, and
denial callbacks. This target collapses the two by adapting
entitlements into the permissions vocabulary.

---

## The mapping

Deliberately shallow — active statuses are all "granted", everything
else is "denied":

| `EntitlementStatus` | `PermissionStatus` |
|---|---|
| `.entitled(...)` | `.granted` |
| `.inGracePeriod(until:)` | `.granted` |
| `.inBillingRetry(until:)` | `.granted` |
| `.notEntitled` | `.denied` |

**Grace and retry still count as granted** — the user retains access
while the store retries the payment. The UI can nudge them via a
banner independently (using `EntitlementStatus.needsBillingAttention`).

---

## The adapter

```swift
public struct EntitlementsPermissionProvider<
    Provider: EntitlementsProvider
>: PermissionProvider {

    public typealias Kind = Provider.Entitlement

    public init(_ underlying: Provider)
}
```

`request(_:)` is a **no-op re-read** — entitlements have no system
prompt to fire. Acquisition happens in the paywall the middleware
opens via `onDenied`. That's why the recommended `autoRequest` value
in the middleware is `false`.

---

## Setup

```swift
import EntitlementsFoundation
import PermissionsFoundation
import RouterFoundation
import RouterPermissions
import EntitlementsPermissions

enum AppEntitlement: String, EntitlementRepresentable {
    case pro, removeAds
}

let entitlements = InMemoryEntitlementsProvider<AppEntitlement>(statuses: [
    .pro: .entitled(expiresAt: nil)
])

var router: Router<AppRoute>!
router = Router<AppRoute>(middlewares: [
    PermissionGuardMiddleware(
        provider: EntitlementsPermissionProvider(entitlements),
        requirement: { route in
            switch route {
            case .exportPDF:  .pro
            case .adFreeView: .removeAds
            default:          nil
            }
        },
        autoRequest: false,     // entitlements aren't prompted — paywall handles it
        onDenied: { [weak router] route, entitlement, _ in
            await router?.present(
                .paywall(unlocking: entitlement, from: route),
                as: .sheet(interactiveDismissDisabled: false)
            )
        }
    )
])
```

Everything else works out of the box — batch blocking, action
inspection, downstream middleware short-circuit — because
`EntitlementsPermissionProvider` looks like any other
`PermissionProvider` to the middleware.

---

## Stacking with system permissions

The two providers coexist without conflict — same middleware, two
instances:

```swift
Router<AppRoute>(middlewares: [
    PermissionGuardMiddleware(                    // paywall gate (cheap)
        provider: EntitlementsPermissionProvider(entitlements),
        requirement: entitlementRequirement,
        autoRequest: false,
        onDenied: presentPaywall
    ),
    PermissionGuardMiddleware(                    // system permission gate
        provider: SystemPermissionProvider(),
        requirement: systemRequirement,
        onDenied: presentPermissionDenied
    ),
    // …
])
```

Order matters — the first to throw short-circuits the pipeline. Put
the paywall check first if a Pro user with an unpaid camera permission
should still see the paywall recovery UI (unusual but possible), or
system permissions first if the reverse is desirable. The default
ordering above ("paywall wins") is what most apps want.

---

## Return-from-paywall pattern

After a successful purchase, retry the originally intended route:

```swift
// Inside PaywallScreen
func purchaseSucceeded(unlocking entitlement: AppEntitlement, from origin: AppRoute?) async {
    await entitlements.set(.entitled(expiresAt: nil), for: entitlement)
    try? await router.dismiss(.sheet)

    if let origin {
        try? await router.push(origin)   // this time the gate lets it through
    }
}
```

Because the gate reads `underlying.status(_:)` fresh on every dispatch,
no cache invalidation is needed. The `updates()` stream on the
entitlements provider fires downstream observers automatically.

---

## Testing

`InMemoryEntitlementsProvider` gives full control over the mapping in
tests — no StoreKit, no receipts:

```swift
@Test("active entitlement maps to granted")
func activeIsGranted() async {
    let entitlements = InMemoryEntitlementsProvider<AppEntitlement>(
        statuses: [.pro: .entitled(expiresAt: nil)]
    )
    let adapter = EntitlementsPermissionProvider(entitlements)

    #expect(await adapter.status(of: .pro) == .granted)
}

@Test("grace period is still granted — user retains access")
func gracePeriodIsGranted() async {
    let entitlements = InMemoryEntitlementsProvider<AppEntitlement>(
        statuses: [.pro: .inGracePeriod(until: .now.addingTimeInterval(3_600))]
    )
    let adapter = EntitlementsPermissionProvider(entitlements)

    #expect(await adapter.status(of: .pro) == .granted)
}
```

See `Tests/Integrations/EntitlementsPermissionsTests/` for the full
reference suite — granted / denied / restricted-vs-denied mapping /
live update propagation through the adapter.

---

## What lives *outside* this target

- Concrete entitlement providers (StoreKit, RevenueCat, backend REST) —
  app-owned; see [`EntitlementsFoundation`](README-EntitlementsFoundation.md).
- The paywall UI and its purchase flow — app-owned. Trigger it from
  the middleware's `onDenied` callback.
- Grace / retry recovery banners — surface them off
  `EntitlementStatus.needsBillingAttention` at the view layer, not
  the gate.
