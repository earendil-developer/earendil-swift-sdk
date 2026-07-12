# DesignComponents

Concrete, reusable SwiftUI views built on top of
[`DesignFoundation`](README-DesignFoundation.md).

- **Tier**: Integration
- **Depends on**: [`DesignFoundation`](README-DesignFoundation.md)
- **Platforms**: UIKit-based (`iOS`, `iPadOS`, `tvOS`, `visionOS`). Views
  are gated with `#if canImport(UIKit)` and unavailable on macOS/watchOS.

---

## What lives here

Reusable UI primitives that:

- Are **theme-driven** via the ``DesignTheme`` environment (no hard-coded
  colors, borders or elevation).
- Carry **no app-specific logic**. If a view needs to know about routes,
  auth, analytics… it belongs to a feature module instead.
- Ship with a **testable state machine** — the visual layer is a thin
  renderer over pure state math that can be unit-tested without SwiftUI.

Today: `SideMenu`. Tomorrow: sheets, drawers, toasts, empty states…

---

## `SideMenu`

A slide-in side menu container with pan-to-reveal, tap-to-dismiss, and
accessibility support.

```swift
import SwiftUI
import DesignComponents

struct RootView: View {
    @State private var isMenuOpen = false

    var body: some View {
        SideMenu(isOpen: $isMenuOpen) {
            MenuList()
        } content: {
            HomeView()
        }
    }
}
```

### Reading reveal progress from a child

Views inside the menu or content can react to the drag progress via
`EnvironmentValues.sideMenuProgress` (0 = closed, 1 = open):

```swift
struct MenuHeader: View {
    @Environment(\.sideMenuProgress) private var progress

    var body: some View {
        Text("Menu")
            .opacity(progress)
    }
}
```

### Configuration modifiers

Optional configuration goes through modifiers, SwiftUI-style:

```swift
SideMenu(isOpen: $isMenuOpen) {
    MenuList()
} content: {
    HomeView()
}
.sideMenuSwipeGesture(navigationPath.isEmpty)          // disable while pushed
.sideMenuGestureCoordination(.standalone)              // don't yield to scroll views
```

- `sideMenuSwipeGesture(_:)` — enable/disable the reveal pan gesture.
  The menu can still be opened by binding mutation.
- `sideMenuGestureCoordination(_:)` — pick a coordination strategy:
  - `.yieldToLeadingScrollView` (default) — yield to horizontal scroll
    views that can still scroll toward the leading edge. Best when
    content contains paging or horizontal `ScrollView`s.
  - `.standalone` — never yield; the reveal gesture wins by default.

### Accessibility

- `menuContent` gains the `.isModal` trait when open, so VoiceOver treats
  the drawer as a modal container.
- The dim-overlay is labeled `"Close menu"` with the `.isButton` trait —
  tap or double-tap in VoiceOver closes the menu.
- `.accessibilityAction(.escape)` closes the menu when open — the
  standard VoiceOver two-finger-Z gesture works out of the box.
- When the menu is closed, its content is hidden from the a11y tree.

---

## Architecture

Three files carry the design:

- **`MenuState.swift`** — pure state machine. `MenuState` (closed /
  dragging / open) and `MenuTransition` (drag & settle math). No
  SwiftUI, no UIKit — unit-testable in isolation and available on
  all platforms.
- **`SideMenu.swift`** — the SwiftUI view. Thin renderer that owns a
  single `@State var state: MenuState`, derives `progress` and `offset`
  from it, and delegates gesture math to `MenuTransition`.
- **`SideMenuGesture.swift`** — UIKit bridge
  (`UIGestureRecognizerRepresentable`) responsible for turning pan
  events into calls to the view's gesture handler.

The public API only exposes `Binding<Bool>` for open state — the tri-state
`MenuState` is an internal implementation detail.

---

## Testing

`MenuState` and `MenuTransition` are internal but reachable via
`@testable import DesignComponents`. Because they hold no SwiftUI or
UIKit surface, tests run on any platform, including CI on macOS.

```swift
@Test func settleVelocityFlipsClose() {
    let t = MenuTransition(width: 280)
    // 200 + (-1000 / 5) = 0, below the 140 threshold.
    #expect(t.settled(offset: 200, velocity: -1000) == .closed)
}
```

See `Tests/Integrations/DesignComponentsTests/` for the full suite.

---

## Adding a new component

1. Put source under `Sources/Integrations/DesignComponents/<Category>/`
   (e.g. `Layouts/`, `Feedback/`, `Overlay/`…).
2. Gate any UIKit-only code with `#if canImport(UIKit)`. Pure Swift or
   pure SwiftUI code can stay ungated.
3. Only depend on `DesignFoundation` — anything else (routing, network,
   auth) means the component belongs elsewhere.
4. Extract state math and behavior into pure types that can live outside
   `#if canImport(UIKit)` — that's where the test coverage should sit.
5. Add a `Component+Preview.swift` under `#if canImport(UIKit) && DEBUG`.
