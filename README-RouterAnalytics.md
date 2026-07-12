# RouterAnalytics

Cross-target bridge that auto-tracks every screen the router visits — no
per-view `.trackScreen(...)` boilerplate.

- **Tier**: Integration
- **Bridges**: [`RouterFoundation`](README-RouterFoundation.md) ×
  [`AnalyticsFoundation`](README-AnalyticsFoundation.md)

---

## What ships

| Type | Purpose |
|---|---|
| `AnalyticsRouterMiddleware<Route, Namer>` | The middleware — fires `tracker.screen(...)` after each `push` / `present` |
| `RouteNamer` (protocol) | Maps `Route → ScreenMetadata?` |
| `ClosureRouteNamer<Route>` | Closure-based namer — the common case |
| `ScreenMetadata` | `(name: String, properties: AnalyticsProperties)` |

---

## What it tracks (and what it doesn't)

| Action | Tracked? | `navigation_kind` property |
|---|---|---|
| `push` | ✅ | `"push"` |
| `present(_:style:)` (sheet / fullScreenCover / popover) | ✅ | `"present"` |
| `pop`, `popToRoot`, `popTo` | ❌ | — (screen already existed) |
| `dismiss`, `dismissAll` | ❌ | — |
| Blocked by an earlier middleware | ❌ | — (fires only after `next()` succeeds) |
| Route with `nil` metadata | ❌ | — (opt-out) |

The "after next" ordering is the key correctness property: an auth guard
blocking a route means the analytics tracker never sees it. No polluted
Mixpanel.

---

## Setup

```swift
import RouterFoundation
import AnalyticsFoundation
import RouterAnalytics

let namer = ClosureRouteNamer<AppRoute> { route in
    switch route {
    case .home:
        ScreenMetadata(name: "Home")
    case .profile(let userID):
        ScreenMetadata(name: "Profile", properties: ["user_id": .string(userID)])
    case .settings:
        ScreenMetadata(name: "Settings")
    case .debugMenu:
        nil   // opt-out — never tracked
    }
}

let router = Router<AppRoute>(
    middlewares: [
        AnalyticsRouterMiddleware(tracker: tracker, namer: namer)
    ]
)

try await router.push(.profile(userID: "42"))
// → tracker.screen("Profile", properties: { user_id: "42", navigation_kind: "push" })
```

---

## Enrichment via `extraProperties`

Additional context added to **every** screen event — useful for session
IDs, A/B cohort, feature-flag snapshot:

```swift
AnalyticsRouterMiddleware(
    tracker: tracker,
    namer: namer,
    extraProperties: { route in
        [
            "ab_test": "checkout_v3",
            "session_id": .string(currentSessionID)
        ]
    }
)
```

---

## Ordering in the middleware stack

Place `AnalyticsRouterMiddleware` **after** any middleware that may
block (`AuthGuardMiddleware`) so blocked actions never leak to analytics:

```swift
Router<AppRoute>(middlewares: [
    AuthGuardMiddleware(...),                                   // may throw
    StatePersistingMiddleware(...),
    AnalyticsRouterMiddleware(tracker: tracker, namer: namer),  // observes what shipped
    LoggingMiddleware()
])
```

---

## Testing

`AnalyticsRouterMiddleware` is a plain `RouterMiddleware` — test it by
dispatching actions into a `Router` and asserting on a
`RecordingAnalyticsTracker`:

```swift
@Test("push emits a screen call")
@MainActor
func push() async throws {
    let tracker = RecordingAnalyticsTracker()
    let router = Router<AppRoute>(middlewares: [
        AnalyticsRouterMiddleware(tracker: tracker, namer: namer)
    ])

    try await router.push(.profile(userID: "42"))

    let screens = await tracker.screens
    #expect(screens.first?.name == "Profile")
    #expect(screens.first?.properties["user_id"] == .string("42"))
    #expect(screens.first?.properties["navigation_kind"] == .string("push"))
}
```

See `Tests/Integrations/RouterAnalyticsTests/` for the reference suite
(including the "blocked action ≠ tracked" check).

---

## Why compile-time `Namer` type?

`AnalyticsRouterMiddleware<Route, Namer: RouteNamer>` where
`Namer.Route == Route` — the compiler enforces the namer matches the
router's route enum. Mixing them is impossible at construction time,
not a runtime crash three months into production.
