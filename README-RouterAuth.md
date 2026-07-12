# RouterAuth

Cross-target bridge that blocks navigation to protected routes when no
credential is held by the `TokenStore`.

- **Tier**: Integration
- **Bridges**: [`RouterFoundation`](README-RouterFoundation.md) ×
  [`AuthFoundation`](README-AuthFoundation.md)

---

## The problem

Every real app ends up writing the same guard:

> If the user tries to open a protected screen and isn't authenticated,
> block the navigation, remember where they wanted to go, and show the
> login flow.

`RouterAuth` ships this once as a middleware — batch-aware, testable,
integrated with `AuthFoundation.TokenStore`.

---

## The middleware

```swift
public struct AuthGuardMiddleware<Route: RouteRepresentable>: RouterMiddleware {
    public init(
        tokenStore: any TokenStore,
        requiresAuth: @Sendable @escaping (Route) -> Bool,
        onUnauthorized: @MainActor @Sendable @escaping (Route) async -> Void = { _ in }
    )
}
```

Three parameters, all app-owned:
- `tokenStore` — read `currentCredential()` to decide
- `requiresAuth` — predicate deciding which routes are protected
- `onUnauthorized` — callback when a protected route is blocked (typically:
  present the login sheet, remember the intended destination)

---

## The flow

1. Middleware inspects the incoming action — if none of its routes are
   protected, forwards immediately.
2. Reads `tokenStore.currentCredential()`.
3. If a credential exists → forwards.
4. If not → calls `onUnauthorized(blockedRoute)`, then throws
   `RouterError.blocked(reason: "authentication required")`.

The action **never lands** on the navigation stack. The router pipeline
short-circuits — downstream middlewares (analytics, persistence) don't
see it either.

**Batch-aware**: `.batch([push(.home), push(.settings)])` is blocked in
full if a single route inside is protected — no partial application.

---

## Setup

```swift
import RouterFoundation
import AuthFoundation
import RouterAuth

enum AppRoute: RouteRepresentable {
    case home, feed, profile(userID: String), settings, checkout
    case login(returnTo: AppRoute?)

    var requiresAuth: Bool {
        switch self {
        case .home, .feed, .login:            false
        case .profile, .settings, .checkout:  true
        }
    }
}

var router: Router<AppRoute>!
router = Router<AppRoute>(
    middlewares: [
        AuthGuardMiddleware(
            tokenStore: keychainTokenStore,
            requiresAuth: \.requiresAuth,
            onUnauthorized: { [weak router] blockedRoute in
                // Present login, remember destination for post-login redirect
                try? await router?.present(
                    .login(returnTo: blockedRoute),
                    as: .sheet(interactiveDismissDisabled: true)
                )
            }
        )
    ]
)
```

Reference the router inside the callback via `[weak router]` — the
middleware is created before the router but captures it weakly.

---

## Return-to-destination pattern

After a successful login, redirect to what the user originally wanted:

```swift
// Inside LoginScreen
func loginSucceeded(_ credential: Credential) async {
    await tokenStore.setCredential(credential)
    try? await router.dismiss(.sheet)

    if case .login(let returnTo) = router.stack.last, let dest = returnTo {
        try? await router.push(dest)   // this time the guard lets it through
    }
}
```

Because the guard reads `currentCredential()` fresh on every dispatch,
no cache invalidation is needed.

---

## Ordering in the middleware stack

Place `AuthGuardMiddleware` **first** in the stack — if it blocks, no
downstream middleware wastes work:

```swift
Router<AppRoute>(middlewares: [
    AuthGuardMiddleware(...),              // 1. May throw .blocked
    StatePersistingMiddleware(...),        // 2. Only save what succeeded
    AnalyticsRouterMiddleware(...),        // 3. Only track what shipped
    LoggingMiddleware()                    // 4. Observability tail
])
```

---

## Testing

Use `InMemoryTokenStore` (or a stub `TokenStore`) to control the
authenticated/unauthenticated state:

```swift
@Test("push of a protected route is blocked when unauthenticated")
@MainActor
func blocksWhenUnauthenticated() async throws {
    let tokens = InMemoryTokenStore(initial: nil)
    let recorder = Recorder<TestRoute>()

    let router = Router<TestRoute>(middlewares: [
        AuthGuardMiddleware(
            tokenStore: tokens,
            requiresAuth: \.requiresAuth,
            onUnauthorized: { await recorder.append($0) }
        )
    ])

    await #expect(throws: RouterError.self) {
        try await router.push(.profile)
    }

    #expect(router.stack.isEmpty)
    #expect(await recorder.snapshot() == [.profile])
}
```

See `Tests/Integrations/RouterAuthTests/` for the full reference suite —
including batch-blocking behaviour.

---

## What lives *outside* this target

- The actual login UI — app-level
- The refresh callback — bound to your `TokenStore` at construction
- Role-based / permission-based guards — layer a second middleware
  reading a `Permissions` service; the pattern is the same
