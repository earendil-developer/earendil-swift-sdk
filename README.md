# EarendilKit

The foundation layer shared across Earendil apps.

A cohesive, protocol-first Swift package that ships the building blocks
every modern iOS/macOS/tvOS/watchOS/visionOS app ends up rebuilding:
design tokens, networking, persistence, auth, navigation, analytics,
error reporting, feature flags, permissions, entitlements, and the
concurrency primitives that glue them together.

- Language: Swift 6 (strict concurrency, `Sendable` everywhere)
- Platforms: iOS 26+, macOS 26+, tvOS 26+, watchOS 26+, visionOS 26+
- Zero third-party dependencies
- 24 libraries, 300+ tests, 100% opt-in per target

---

## Philosophy

Every target in this package answers the same three questions:

1. **What primitive does it define?** — protocols, value types, coordinators.
   Never business logic.
2. **What ready-to-use pieces ship in the box?** — `NoOp` for previews,
   `Composite` for fan-out, `Recording` for tests, plus a default
   production implementation when one exists.
3. **What does the app own?** — the concrete vendor bindings (Mixpanel,
   Sentry, LaunchDarkly…), the design tokens JSON, the route enum, the
   auth refresh callback. EarendilKit never ships opinions about *your*
   backend, product, or brand.

The result: **the same building blocks drop into every Earendil app**, and
each client's specifics live entirely in the client's own code.

---

## Architecture — four tiers

```
┌────────────────────────────────────────────────────────────────┐
│  KERNEL                                                        │
│  ConcurrencyKernel · LoggingKernel                             │
│  Pure-Swift utilities. No opinion. Safe as a universal dep.    │
└──────────────────────┬─────────────────────────────────────────┘
                       │  used by
┌──────────────────────▼─────────────────────────────────────────┐
│  FOUNDATIONS                                                   │
│  Building blocks. May depend on Kernels.                       │
│  Design · Network · Persistence · Auth · Router · Analytics    │
│  · ErrorReporting · FeatureFlags · Permissions                 │
│  · SystemPermissions · Entitlements · Validation               │
│  · Connectivity                                                │
└──────────────────────┬─────────────────────────────────────────┘
                       │  cross-glue via
┌──────────────────────▼─────────────────────────────────────────┐
│  INTEGRATIONS                                                  │
│  Built on top of one or more Foundations.                      │
│  RouterAnalytics · RouterAuth · RouterPersistence              │
│  · RouterPermissions · EntitlementsPermissions                 │
│  · DesignComponents                                            │
└────────────────────────────────────────────────────────────────┘

  DEBUG helpers live alongside their target — currently:
  DesignFoundationDebug · FeatureFlagsFoundationDebug · RouterFoundationDebug
```

**Dependency rule** — enforced by convention, checked in code review:

- A **Kernel** target has zero dependencies.
- A **Foundation** target may depend on Kernels. It MUST NOT depend on
  other Foundations, with two documented exceptions: `AuthFoundation`
  depends on `NetworkFoundation` and `PersistenceFoundation` because
  credentials are inseparable from those concerns; `SystemPermissionsFoundation`
  depends on `PermissionsFoundation` because it ships the iOS-backed
  implementation of that contract.
- An **Integration** target is built on top of one or more Foundations.
  Two shapes coexist: cross-Foundation bridges (`Router × Auth`), and
  concrete consumers of a single Foundation (`DesignComponents`).
  Apps opt in by importing them directly.
- **Debug** helpers depend only on the target they instrument.

---

## Target catalog

Each target has its own README with API details, usage patterns, and
testing recipes.

### Kernel

| Target | 1-line summary |
|---|---|
| [ConcurrencyKernel](README-ConcurrencyKernel.md) | Retry, timeout, and task coalescing utilities |
| [LoggingKernel](README-LoggingKernel.md) | swift-log-style logging façade with an OSLog default |

### Foundations

| Target | 1-line summary |
|---|---|
| [DesignFoundation](README-DesignFoundation.md) | JSON-driven design tokens for a SwiftUI design system |
| [NetworkFoundation](README-NetworkFoundation.md) | HTTP + REST clients with interceptors and opt-in resilience |
| [PersistenceFoundation](README-PersistenceFoundation.md) | Keychain + Key-Value storage with typed keys |
| [AuthFoundation](README-AuthFoundation.md) | Credentials, token stores, and authenticated network interceptor |
| [RouterFoundation](README-RouterFoundation.md) | Business-logic-agnostic SwiftUI router with middleware & deeplinks |
| [AnalyticsFoundation](README-AnalyticsFoundation.md) | Provider-agnostic analytics tracker contract |
| [ErrorReportingFoundation](README-ErrorReportingFoundation.md) | Provider-agnostic crash / error reporting contract |
| [FeatureFlagsFoundation](README-FeatureFlagsFoundation.md) | Typed feature flags with waterfall providers |
| [PermissionsFoundation](README-PermissionsFoundation.md) | Backend-agnostic "may I use this capability?" contract |
| [SystemPermissionsFoundation](README-SystemPermissionsFoundation.md) | iOS system authorization APIs (camera, mic, location, push, photos) |
| [EntitlementsFoundation](README-EntitlementsFoundation.md) | Provider-agnostic "does the user have access to X?" contract |
| [ValidationFoundation](README-ValidationFoundation.md) | Composable, accumulating value validation with localized failures |
| [ConnectivityFoundation](README-ConnectivityFoundation.md) | iPhone ↔ Watch messaging over an async event stream |

### Integrations

| Target | Built on | 1-line summary |
|---|---|---|
| [RouterAnalytics](README-RouterAnalytics.md) | Router × Analytics | Auto-track every screen from navigation events |
| [RouterAuth](README-RouterAuth.md) | Router × Auth | Guard protected routes when unauthenticated |
| [RouterPersistence](README-RouterPersistence.md) | Router × Persistence | Save & crash-safely restore the navigation stack |
| [RouterPermissions](README-RouterPermissions.md) | Router × Permissions | Guard routes by capability, with optional inline prompt |
| [EntitlementsPermissions](README-EntitlementsPermissions.md) | Entitlements × Permissions | Expose entitlements as a `PermissionProvider` for paywall gating |
| [DesignComponents](README-DesignComponents.md) | Design | Reusable, theme-driven SwiftUI views (SideMenu, …) |

### Debug

| Target | 1-line summary |
|---|---|
| [DesignFoundationDebug](README-DesignFoundationDebug.md) | SwiftUI showcase for inspecting design tokens |
| [FeatureFlagsFoundationDebug](README-FeatureFlagsFoundationDebug.md) | Live override panel to flip feature flags in-app |
| [RouterFoundationDebug](README-RouterFoundationDebug.md) | Live inspector for a router's stack, modals, and overlays |

---

## Installation

Add EarendilKit as a local package dependency to your app:

```swift
// In your app's Package.swift
dependencies: [
    .package(path: "../EarendilKit")
]
```

Then depend on the specific targets you need — each library is opt-in:

```swift
.target(
    name: "MyApp",
    dependencies: [
        .product(name: "DesignFoundation",  package: "EarendilKit"),
        .product(name: "NetworkFoundation", package: "EarendilKit"),
        .product(name: "RouterFoundation",  package: "EarendilKit"),
        .product(name: "RouterAnalytics",   package: "EarendilKit"),
    ]
)
```

Or from Xcode: *File → Add Package Dependencies… → Add Local…*.

---

## Quick tour — a realistic app boot

```swift
import RouterFoundation
import AnalyticsFoundation
import AuthFoundation
import PersistenceFoundation
import RouterAnalytics
import RouterAuth
import RouterPersistence

@main
struct AuraApp: App {

    // Concrete vendor bindings live in your app.
    let analytics = CompositeAnalyticsTracker([
        MixpanelTracker(token: Secrets.mixpanel),
        FirebaseAnalyticsTracker()
    ])
    let persistence = PersistenceStore(storage: UserDefaultsStorage())
    let tokenStore = KeychainTokenStore(
        storage: KeychainStorage(service: "com.acme.tokens"),
        refresher: { current in try await refreshEndpoint(current) }
    )

    @State private var router: Router<AppRoute>!

    var body: some Scene {
        WindowGroup {
            RouterHost(router: router) { HomeScreen() } destination: { destination(for: $0) }
                .onDeeplink(router)
                .analyticsTracker(analytics)
        }
    }
}
```

Compose the router with a stack of middlewares — **order matters**:
`Auth guard` (may block) → `Persistence` (save on success) →
`Analytics` (track what actually landed) → `Logging`. Every foundation
plays its part without coupling.

---

## Testing

Every foundation ships a `Recording*` (actor-backed) or `Stub*` helper
usable in unit tests:

- `RecordingAnalyticsTracker` — asserts on events dispatched
- `RecordingErrorReporter` — asserts on reports + breadcrumbs
- `InMemoryFeatureFlagsProvider` — seeds flags in tests
- `InMemoryPermissionProvider` — seeds authorization statuses in tests
- `InMemoryEntitlementsProvider` — seeds entitlements + live update stream
- `StubNetworkClient` — deterministic HTTP responses
- `InMemoryTokenStore`, `InMemoryStorage` — no side effects

Combined with `swift-testing` (`@Test`, `#expect`, `@Suite`), most
services can be tested without a single mock library.

---

## Project layout

```
EarendilKit/
├── Package.swift                       — 24 targets, tier-annotated
├── README.md                           — this file
├── README-<TargetName>.md              — per-target docs
├── Sources/
│   ├── Kernel/         ConcurrencyKernel · LoggingKernel
│   ├── Foundations/    Design · Network · Persistence · Auth · Router · Analytics · ErrorReporting · FeatureFlags · Permissions · SystemPermissions · Entitlements · Validation · Connectivity
│   ├── Integrations/   RouterAnalytics · RouterAuth · RouterPersistence · RouterPermissions · EntitlementsPermissions · DesignComponents
│   └── Debug/          DesignFoundationDebug · FeatureFlagsFoundationDebug · RouterFoundationDebug
└── Tests/
    ├── Kernel/
    ├── Foundations/
    └── Integrations/
```

Add a new target? Drop it in the matching tier folder, register it in
`Package.swift` with an explicit `path:`, and — if it's not a Kernel —
respect the dependency rule.

---

## Compatibility

- Swift toolchain: 6.3+ (uses `Duration.components`, `@Observable`, `@Entry`)
- Minimum deployment: iOS 26 / macOS 26 / tvOS 26 / watchOS 26 / visionOS 26
- Concurrency: strict Swift 6 mode across every target
