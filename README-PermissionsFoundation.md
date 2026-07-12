# PermissionsFoundation

A backend-agnostic contract for answering "may I use this capability?".
Generic over the app's own vocabulary — iOS system permissions, feature
capabilities, business-level entitlements, or anything else you want to
gate on.

- **Tier**: Foundation
- **Depends on**: Nothing

---

## What lives here

- `PermissionStatus` — a normalized four-case status (`notDetermined`,
  `granted`, `denied`, `restricted`) that erases the differences between
  iOS's various authorization enums.
- `PermissionProvider<Kind>` — the protocol every backend implements.
- `InMemoryPermissionProvider<Kind>` — mutable actor-backed provider for
  tests, previews, and debug menus.
- `NoOpPermissionProvider<Kind>` — static provider returning a fixed
  status. Handy as a preview placeholder.

**Not here** — any actual iOS system framework. `AVFoundation`,
`CoreLocation`, `UserNotifications`, `Photos` live in the opt-in
[`SystemPermissionsFoundation`](README-SystemPermissionsFoundation.md)
target so a middleware module that only consults a provider doesn't
have to link the full capability graph.

---

## The status type

```swift
public enum PermissionStatus: Sendable, Hashable {
    case notDetermined  // never asked — request will prompt
    case granted        // access allowed
    case denied         // user refused; only Settings can recover
    case restricted     // parental controls / MDM / hardware — terminal deny

    var isGranted: Bool     { self == .granted }
    var isPromptable: Bool  { self == .notDetermined }
}
```

The four cases match every iOS system authorization API — nothing to
map to on the way out.

---

## The provider protocol

```swift
public protocol PermissionProvider<Kind>: Sendable {
    associatedtype Kind: Hashable & Sendable

    func status(of kind: Kind) async -> PermissionStatus
    func request(_ kind: Kind) async -> PermissionStatus
}
```

- `status(of:)` — read-only, never prompts.
- `request(_:)` — triggers the system prompt (or the equivalent) if
  `notDetermined`; returns the current status unchanged otherwise.
  Idempotent — safe to call even when the status is already known.

---

## Ship-in-the-box providers

| Provider | Use case |
|---|---|
| `NoOpPermissionProvider<Kind>` | Fixed status — permissive preview or locked-down preview. |
| `InMemoryPermissionProvider<Kind>` (actor) | Seeded, mutable — tests, previews, debug menus. `set(_:for:)` mutates directly; `promptResult` configures what `request(_:)` returns for `notDetermined`. |
| `SystemPermissionProvider` (from `SystemPermissionsFoundation`) | Real iOS backends — camera, mic, location, push, photos. |

---

## Modeling your capability vocabulary

The provider is generic — bring your own enum:

```swift
enum FeatureCapability: Hashable, Sendable {
    case exportPDF
    case bulkImport
    case earlyAccess
}

let provider = InMemoryPermissionProvider<FeatureCapability>(
    statuses: [.exportPDF: .granted]
)

let status = await provider.status(of: .exportPDF)   // .granted
let denied = await provider.status(of: .bulkImport)  // .notDetermined
```

For iOS system permissions, use the ready-made `SystemPermission` enum
shipped with `SystemPermissionsFoundation` — same shape, no rewiring.

---

## Router gating

The typical use is composing `PermissionsFoundation` with
[`RouterPermissions`](README-RouterPermissions.md) to gate navigation
by capability:

```swift
Router<AppRoute>(middlewares: [
    PermissionGuardMiddleware(
        provider: SystemPermissionProvider(),
        requirement: { route in
            switch route {
            case .scanner:      .camera
            case .storeLocator: .locationWhenInUse
            default:            nil
            }
        }
    )
])
```

Stack multiple middlewares to compose different capability sources —
system, feature, or entitlement — with the same shape.

---

## Testing

`InMemoryPermissionProvider` seeds any status directly — no mocks, no
plists, no privacy prompts fired in unit tests:

```swift
@Test("scanner route is blocked when camera is denied")
func denied() async throws {
    let permissions = InMemoryPermissionProvider<SystemPermission>(
        statuses: [.camera: .denied]
    )
    // hand permissions to your SUT and assert
}
```

Combine with `promptResult` to simulate the answer of a system prompt
without a real device:

```swift
let provider = InMemoryPermissionProvider<SystemPermission>(
    promptResult: .denied  // simulate user tapping "Don't Allow"
)
#expect(await provider.request(.camera) == .denied)
```

---

## What's *not* here (by design)

- iOS system frameworks — see
  [`SystemPermissionsFoundation`](README-SystemPermissionsFoundation.md).
- Any UI — "open Settings" sheets, denial banners, and paywalls belong
  to the app.
- Persistence — permissions are always live, sourced from the OS or
  the backend of your choice.
