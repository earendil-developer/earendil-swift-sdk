# RouterFoundationDebug

A live inspector for a [`RouterFoundation`](README-RouterFoundation.md)
`Router`. Navigation bugs are opaque from the outside — this makes the
router's entire state visible and pokeable.

- **Tier**: Debug (ship-optional)
- **Depends on**: `RouterFoundation`

---

## What it renders

`RouterInspector<Route>` observes a `Router` (which is `@Observable`, so
it updates live) and shows:

- **Stack** — every route with its index; each row can pop back to itself
- **Modals** — the sheet / full-screen-cover / popover slots, each with a
  Dismiss button when occupied
- **Overlays** — the pending alert / confirmation dialog, if any
- **Push** — one button per caller-supplied `sampleRoute` (push needs
  concrete values, which can't be synthesised generically)
- **Actions** — Pop, Pop to root, Dismiss all

All buttons drive the router through `Router.send(_:)` (fire-and-forget),
so they stay synchronous and non-throwing.

---

## Usage

```swift
import RouterFoundation
import RouterFoundationDebug

struct DebugMenu: View {
    let router: Router<AppRoute>
    @State private var showsRouter = false

    var body: some View {
        Button("Router state") { showsRouter = true }
            .routerInspectorSheet(
                isPresented: $showsRouter,
                router: router,
                sampleRoutes: [.home, .settings, .profile(userID: "42")]
            )
    }
}
```

Or present `RouterInspector(router:sampleRoutes:)` directly — the whole
view is public.

---

## Ship-optional pattern

Because this target lives outside `RouterFoundation`, apps opt in
explicitly — import it only in Debug / TestFlight configurations, or gate
entry behind a hidden gesture. Follows the `<Target>Debug` convention.
