# DesignFoundationDebug

A SwiftUI showcase for inspecting every token exposed by
[`DesignFoundation`](README-DesignFoundation.md). Drop it into a debug
menu, an in-app inspector, or a preview and see the whole theme at a
glance.

- **Tier**: Debug (ship-optional)
- **Depends on**: `DesignFoundation`

---

## What it renders

`DesignThemeShowcase` walks the current theme and renders every domain:

- **Colors** — swatches for each semantic scale, per state variant
- **Typography** — a specimen for each style, live-rendered
- **Spacing** — visual scale (4 / 8 / 12 / 16 / 24 / 32…)
- **Radius** — corner-radius specimens
- **Border** — sample borders per variant
- **Elevation** — shadows + dark-mode surface tint stack
- **Motion** — animated demos of each easing/duration preset

The view is 100% SwiftUI, resizes for iPad/macOS, and respects any
`.designTheme(_:)` override placed above it — perfect for A/B
comparing two themes side by side.

---

## Usage

```swift
import DesignFoundation
import DesignFoundationDebug

struct DebugMenu: View {
    var body: some View {
        NavigationStack {
            List {
                NavigationLink("Design tokens showcase") {
                    DesignThemeShowcase()
                }
                // …other debug entries
            }
            .navigationTitle("Debug")
        }
    }
}
```

Compare two themes:

```swift
HStack {
    DesignThemeShowcase()
        .designTheme(lightTheme)
        .frame(maxWidth: .infinity)

    DesignThemeShowcase()
        .designTheme(darkTheme)
        .frame(maxWidth: .infinity)
        .preferredColorScheme(.dark)
}
```

---

## Ship-optional pattern

Because this target lives outside `DesignFoundation`, apps opt in
explicitly. Common patterns:

- Import only in **Debug / TestFlight** configurations (via a compile
  guard or scheme-scoped dep)
- Route to it via a hidden shake-gesture or triple-tap in production
- Expose in-QA-only via a feature flag from
  [`FeatureFlagsFoundation`](README-FeatureFlagsFoundation.md)

---

## Adding your own showcase panels

The API surface is intentionally minimal — the whole view is public.
If you want to plug in extra sections (icons, component recipes), wrap
`DesignThemeShowcase` with your own:

```swift
struct ExtendedShowcase: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                DesignThemeShowcase()

                Divider()

                MyIconRegistrySection()
                MyComponentRecipesSection()
            }
        }
    }
}
```

---

## Why a separate target?

- Keeps `DesignFoundation` **strictly production code** — no debug/preview
  weight in the release binary
- Debug helpers can freely `import SwiftUI` and `import DesignFoundation`
  without polluting production imports
- Follows the `<Target>Debug` convention documented in the umbrella README
