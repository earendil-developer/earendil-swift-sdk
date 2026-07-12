# RouterPermissions

Cross-target bridge that blocks navigation to routes whose associated
capability is not currently granted — with an optional inline prompt
for `notDetermined` statuses.

- **Tier**: Integration
- **Bridges**: [`RouterFoundation`](README-RouterFoundation.md) ×
  [`PermissionsFoundation`](README-PermissionsFoundation.md)

---

## The problem

Every real app rewrites the same gate:

> If the user tries to open a screen that needs a capability
> (camera, location, entitlement, feature flag…) and the capability
> isn't granted, block navigation, optionally trigger a prompt, and
> present the recovery UI.

`RouterPermissions` ships this once as a middleware — batch-aware,
generic over the provider, and stackable with other middlewares.

---

## The middleware

```swift
public struct PermissionGuardMiddleware<
    Route: RouteRepresentable,
    Provider: PermissionProvider
>: RouterMiddleware {

    public init(
        provider: Provider,
        requirement: @Sendable @escaping (Route) -> Provider.Kind?,
        autoRequest: Bool = true,
        onDenied: @MainActor @Sendable @escaping (Route, Provider.Kind, PermissionStatus) async -> Void = { _, _, _ in }
    )
}
```

Four knobs, all app-owned:

- `provider` — any `PermissionProvider`. System permissions, feature
  capabilities, entitlements — the middleware doesn't care.
- `requirement` — pure function mapping each route to the capability
  it needs, or `nil` for public routes.
- `autoRequest` — when `true` (default), the middleware calls
  `provider.request(_:)` on a `notDetermined` capability, typically
  triggering the system prompt inline. Set to `false` for deeplinks
  or other flows where prompting out of UX context is jarring.
- `onDenied` — invoked when the capability is not (or no longer)
  granted, right before the action is blocked. Receives the intended
  route, the capability that was refused, and the *final* status so
  the callback can distinguish `denied` (offer Settings) from
  `restricted` (dead end).

---

## The flow

1. Middleware inspects the action — if the target route needs no
   capability, forwards immediately.
2. Reads `provider.status(of: kind)`.
3. If `notDetermined` and `autoRequest == true`, calls
   `provider.request(kind)` — typically shows the system prompt.
4. If the resulting status is `granted`, forwards.
5. Otherwise, calls `onDenied(route, kind, status)`, then throws
   `RouterError.blocked(reason: "permission … not granted (…)")`.

The action **never lands** on the stack. Downstream middlewares
(analytics, persistence) don't see it either.

**Batch-aware**: `.batch([push(.home), push(.scanner)])` is blocked in
full if any route inside is gated.

---

## Setup

```swift
import RouterFoundation
import PermissionsFoundation
import SystemPermissionsFoundation
import RouterPermissions

enum AppRoute: RouteRepresentable {
    case home, feed, scanner, storeLocator
}

var router: Router<AppRoute>!
router = Router<AppRoute>(
    middlewares: [
        PermissionGuardMiddleware(
            provider: SystemPermissionProvider(),
            requirement: { route in
                switch route {
                case .home, .feed:  nil
                case .scanner:      .camera
                case .storeLocator: .locationWhenInUse
                }
            },
            onDenied: { [weak router] route, kind, status in
                await router?.present(
                    .permissionDenied(kind: kind, from: route, status: status),
                    as: .sheet()
                )
            }
        )
    ]
)
```

---

## Stacking with other gates

The middleware is generic over the provider, so the same type can be
composed multiple times with different capability sources — put the
cheapest check first:

```swift
Router<AppRoute>(middlewares: [
    AuthGuardMiddleware(...),                     // 1. Login required
    PermissionGuardMiddleware(                    // 2. Business entitlement
        provider: EntitlementsPermissionProvider(entitlements),
        requirement: entitlementRequirement,
        autoRequest: false,
        onDenied: presentPaywall
    ),
    PermissionGuardMiddleware(                    // 3. iOS capability
        provider: SystemPermissionProvider(),
        requirement: systemRequirement,
        onDenied: presentSystemDenied
    ),
    StatePersistingMiddleware(...),               // 4. Save what succeeded
    AnalyticsRouterMiddleware(...),               // 5. Track what shipped
    LoggingMiddleware()                           // 6. Observability tail
])
```

An entitlement gate is typically cheaper than a system permission gate
(no OS round-trip) — put entitlement checks earlier when both apply.

---

## `autoRequest` — when to disable

The default `autoRequest: true` matches the common case: the user
taps a "Scan barcode" button, the middleware prompts for camera
inline, and if granted the scanner opens seamlessly.

Set `autoRequest: false` when:

- The route is entered from a **deeplink** — prompting out of context
  is disorienting; block first, let a UI screen ask.
- The provider is an **entitlement** — a `notDetermined` in that world
  doesn't map to "show a prompt", it maps to "the user hasn't bought
  it yet". The paywall in `onDenied` is the acquisition path.

---

## Testing

`InMemoryPermissionProvider` seeds any status — no privacy prompts, no
real hardware:

```swift
@Test("scanner is blocked when camera is denied")
@MainActor
func blocked() async throws {
    let permissions = InMemoryPermissionProvider<SystemPermission>(
        statuses: [.camera: .denied]
    )
    let recorder = Recorder<Denial>()

    let router = Router<TestRoute>(middlewares: [
        PermissionGuardMiddleware<TestRoute, InMemoryPermissionProvider<SystemPermission>>(
            provider: permissions,
            requirement: { $0 == .scanner ? .camera : nil },
            onDenied: { route, kind, status in
                await recorder.append(Denial(route: route, kind: kind, status: status))
            }
        )
    ])

    await #expect(throws: RouterError.self) {
        try await router.push(.scanner)
    }

    #expect(router.stack.isEmpty)
}
```

Simulate a system prompt without a device by configuring
`promptResult`:

```swift
let permissions = InMemoryPermissionProvider<SystemPermission>(
    promptResult: .denied  // user tapped "Don't Allow"
)
```

See `Tests/Integrations/RouterPermissionsTests/` for the reference
suite — blocked / granted / restricted / autoRequest / batch.

---

## What lives *outside* this target

- Concrete providers — `SystemPermissionProvider`,
  `EntitlementsPermissionProvider`, or any app-defined
  `PermissionProvider`.
- Recovery UI — "Open Settings", paywall sheets, and "Retry" banners.
- The mapping from an app entitlement to a `PermissionProvider` — see
  [`EntitlementsPermissions`](README-EntitlementsPermissions.md).
