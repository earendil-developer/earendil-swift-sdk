# RouterFoundation

A business-logic-agnostic navigation coordinator for SwiftUI. Owns the
`NavigationStack` state + modal presentations, dispatches actions
through a middleware pipeline, and resolves deep links to actions.

- **Tier**: Foundation
- **Depends on**: Nothing
- **Integrations**: [`RouterAnalytics`](README-RouterAnalytics.md),
  [`RouterAuth`](README-RouterAuth.md),
  [`RouterPersistence`](README-RouterPersistence.md)

---

## Concepts

| Concept | Purpose |
|---|---|
| `Route` (protocol) | The app's route type — must be `Hashable & Sendable & Codable` |
| `RouterAction<Route>` | Exhaustive enum of navigation intents (push/pop/present/…) |
| `Router<Route>` (`@Observable`, `@MainActor`) | Holds stack + modal slots, dispatches through middlewares |
| `RouterMiddleware` (protocol) | Interceptor — auth guard, analytics, logging, feature flags |
| `DeeplinkResolver` (protocol) | Turns URLs into batches of `RouterAction`s |
| `RouterHost<Route, …>` (View) | Wires the router to `NavigationStack` + modal modifiers |
| `TabRouter<Tab, Route>` | Coordinates N sub-routers with a shared route type |

---

## Route definition

```swift
enum AppRoute: RouteRepresentable {
    case home
    case profile(userID: String)
    case settings
    case login(returnTo: AppRoute?)
}
```

Routes are pure values — they carry identifiers, never views or
dependencies. `Hashable` powers `NavigationStack`, `Sendable` makes them
safe across actors, `Codable` enables deep-link round-trips and state
restoration.

---

## Router lifecycle

```swift
@State private var router = Router<AppRoute>(
    initialStack: [],
    middlewares: [
        LoggingMiddleware()
    ],
    deeplinkResolver: appResolver
)
```

`@Observable` — SwiftUI views bind to `router.stack`, `router.sheet`,
`router.fullScreenCover`, etc. automatically.

---

## Router actions

Every mutation flows through `router.dispatch(_:)` (or the convenience
methods below), giving middlewares a single interception point:

```swift
try await router.push(.profile(userID: "42"))
try await router.pop()
try await router.popToRoot()
try await router.popTo(.home)
try await router.setStack([.home, .settings])
try await router.replaceTop(with: .profile(userID: "99"))

try await router.present(.settings, as: .sheet(detents: [.medium, .large]))
try await router.present(.image(url), as: .fullScreenCover)
try await router.dismiss(.sheet)
try await router.dismissAll()

try await router.showAlert(RouterAlert(title: "Really delete?", actions: […]))
try await router.showConfirmationDialog(RouterConfirmationDialog(…))

try await router.dispatch(.batch([.push(.home), .present(.settings, style: .sheet())]))
```

The fire-and-forget variant `router.send(_:)` wraps in a `Task` and
swallows middleware errors — handy from SwiftUI callbacks.

---

## SwiftUI integration

```swift
RouterHost(router: router) {
    HomeScreen()
} destination: { route in
    switch route {
    case .home:                     HomeScreen()
    case .profile(let userID):      ProfileScreen(userID: userID)
    case .settings:                 SettingsScreen()
    case .login(let returnTo):      LoginScreen(returnTo: returnTo)
    }
}
.onDeeplink(router)                  // wires to .onOpenURL
```

`RouterHost` binds:
- `NavigationStack(path: $router.stack)` with `.navigationDestination(for:)`
- `.sheet(item: $router.sheet)` + presentation detents/drag indicator/dismiss disabled
- `.fullScreenCover(item: $router.fullScreenCover)` (iOS/tvOS/watchOS/visionOS)
- `.popover(item: $router.popover)` (iOS/macOS/visionOS)
- `.alert(…)` and `.confirmationDialog(…)`

Platform-unsupported presentations degrade to no-op via `#if os(…)` —
no runtime error.

---

## Middleware pipeline

Right-to-left composition — the first middleware in the array runs
outermost:

```swift
protocol RouterMiddleware<Route>: Sendable {
    func handle(
        action: RouterAction<Route>,
        context: MiddlewareContext<Route>,
        next: @Sendable (RouterAction<Route>) async throws -> Void
    ) async throws
}
```

`MiddlewareContext` exposes:
- `snapshot: RouterSnapshot<Route>` — state **before** the action
- `currentSnapshot: RouterSnapshot<Route>` — state after `next(action)`
- `dispatch(_:)` — re-emit an action through the full pipeline

Typical stack:
```swift
Router<AppRoute>(middlewares: [
    AuthGuardMiddleware(...),           // may throw .blocked — must run first
    StatePersistingMiddleware(...),     // save on success
    AnalyticsRouterMiddleware(...),     // track what landed
    LoggingMiddleware()                 // observability tail
])
```

---

## Deep linking

```swift
let resolver = ClosureDeeplinkResolver<AppRoute> { url in
    guard url.host == "profile" else { return nil }
    let userID = url.pathComponents.dropFirst().first ?? ""
    return [.push(.profile(userID: userID))]
}

let router = Router<AppRoute>(deeplinkResolver: resolver)
```

`URLPattern` helper for simple path patterns:

```swift
if let match = URLPattern("/profile/:id/photos/:photoID").match(url) {
    let userID = match.parameter("id")
    let photoID = match.parameter("photoID")
    let filter = match.query("filter")
}
```

`CompositeDeeplinkResolver` tries several resolvers in order — useful
for feature-scoped resolvers composed at boot.

---

## Tabs — `TabRouter`

Coordinates N per-tab routers plus the selected tab, all observable:

```swift
let tabRouter = TabRouter<Tab, AppRoute>(
    initialTab: .home,
    tabs: [
        (.home,    Router()),
        (.search,  Router()),
        (.profile, Router())
    ],
    tabForRoute: { route in
        switch route {
        case .profile: .profile
        case .search:  .search
        default:       .home
        }
    },
    deeplinkResolver: appResolver
)
```

- `selectTab(_:)` — programmatic switch; selecting the current tab
  pops that stack to root (native iOS UX shortcut)
- `dispatch(_:to:)` — atomic tab switch + action forward
- `handle(url:)` — deep-link resolves the tab from the first route in
  the result, switches to it, dispatches the batch

`TabRouterHost` provides the `TabView(selection:)` wrapper.

---

## Alerts and confirmations

Value-typed, dispatchable through the pipeline:

```swift
let alert = RouterAlert(
    title: "Delete post?",
    message: "This can't be undone.",
    actions: [
        .destructive(title: "Delete") { await viewModel.delete() },
        .cancel()
    ]
)
try await router.showAlert(alert)
```

`RouterAlert.Action` supports `.default`, `.cancel`, `.destructive`
convenience builders, each with a `@MainActor @Sendable` handler.

`RouterConfirmationDialog` is the sibling for `.confirmationDialog`.

---

## Testing

`Router` is fully testable in isolation — no view hierarchy required:

```swift
@Test("push appends to the stack")
@MainActor
func push() async throws {
    let router = Router<TestRoute>()
    try await router.push(.profile(id: "42"))
    #expect(router.stack == [.profile(id: "42")])
}
```

Middleware and deeplink resolvers have separate test suites — see
`Tests/Foundations/RouterFoundationTests/`.
