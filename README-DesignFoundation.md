# DesignFoundation

A **client-agnostic** design-token engine for SwiftUI. Ship a single JSON
theme file per client; the library parses it into strongly-typed,
SwiftUI-friendly tokens and injects them into the environment.

- **Tier**: Foundation
- **Depends on**: Nothing
- **Companion**: [`DesignFoundationDebug`](README-DesignFoundationDebug.md) — inspection UI

`DesignFoundation` intentionally ships **no** UI components (no buttons,
no cards, no inputs). Each client project builds its own atoms and
molecules on top of these tokens.

---

## Token catalogue

The theme JSON drives ten token domains, all typed and validated at load time:

| Domain | Type | Examples |
|---|---|---|
| Color | `ColorTokens` | primary, semantic, neutral scales |
| Typography | `TypographyTokens` | families, sizes, weights, line heights |
| Spacing | `SpacingTokens` | 4/8/12/16/24/32/48/64 scale |
| Radius | `RadiusTokens` | none, sm, md, lg, xl, full |
| Border | `BorderTokens` | style, width, colour, per-variant |
| Elevation | `ElevationTokens` | shadow layers + dark-mode surface tint |
| Motion | `MotionTokens` | durations, easings |
| Icon | `IconTokens` | sized presets |
| Layout | `LayoutTokens` | breakpoints, container widths |
| Z-index | `ZIndexTokens` | modal / overlay stack levels |

### Partial themes & per-section defaults

Every domain conforms to `DesignTokenSection`: it ships a baked-in `.default`
and decodes **in isolation**. Two consequences matter when onboarding a client
design system:

- **Designers don't have to provide everything.** Any section — or any key
  within a section — that the JSON omits resolves to that section's default
  instead of failing the parse. A file carrying only `{ colors: { brand: {
  solid: "#FF0000" } } }` yields a complete theme with a red brand accent and
  baseline everything-else.
- **A section can be built from its own fragment.** `try SpacingTokens(json:
  data)` decodes a standalone spacing scale with the same fallback rules.

`ColorTokens` also ships preview palettes (`.default`, `.indigo`, `.forest`,
`.midnight`) so `#Preview` blocks render against real colours without a JSON
file. `DesignTheme.fallback` / `.preview` / `.previewDark` compose them.

### Accessibility audit

`ColorToken.contrastRatio(against:)` computes the WCAG 2.1 ratio (1…21) between
two tokens. `AccessibilityAudit` uses it to check the pairings the roles
*promise* — `strong` on `subtle`, `onSolid` on `solid` (brand + every feedback
state), and `text.*` on `surface.primary`:

```swift
let issues = AccessibilityAudit().audit(collection)   // AA (4.5:1); .init(level: .aaa) for 7:1
for issue in issues { print(issue.summary) }
// e.g. "light: colors.feedback.error.onSolid on solid — 3.8:1 (needs 4.5:1) [#FFFFFF on #EF4444]"
```

It is **non-throwing** — a partial theme must still load, so this is a report
(wire it into CI or the debug showcase), not a parse failure. The shipped
default theme is verified AA-clean.

---

## Quick start

```swift
import DesignFoundation
import SwiftUI

// Load the client's theme (JSON in your bundle) once at boot
let theme = try ThemeParser.parseDefault()   // or parse(url:) / parse(data:)

@main
struct AuraApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .designTheme(theme)          // injects tokens into environment
        }
    }
}

// In any view
struct MyView: View {
    @Environment(\.designTheme) private var theme

    var body: some View {
        Text("Hello")
            .font(.system(size: theme.typography.body.size, weight: theme.typography.body.weight))
            .foregroundStyle(theme.colors.text.primary.color)
            .padding(theme.spacing.md.point)
            .background(theme.colors.surface.default.color)
            .clipShape(.rect(cornerRadius: theme.radius.md.point))
    }
}
```

---

## JSON schema (excerpt)

```json
{
  "name": "aura-light",
  "description": "Default light theme",
  "colors": {
    "primary": {
      "default": { "background": "#3B82F6", "foreground": "#FFFFFF" },
      "hover":   { "background": "#2563EB", "foreground": "#FFFFFF" }
    },
    "text": {
      "primary":   "#111827",
      "secondary": "#6B7280"
    }
  },
  "typography": {
    "body": { "family": "SF Pro", "size": 16, "weight": "regular", "lineHeight": 24 }
  },
  "spacing": { "xs": 4, "sm": 8, "md": 16, "lg": 24 }
}
```

See `Sources/Foundations/DesignFoundation/Resources/default-theme.json`
for the complete reference file shipped in-package.

---

## Loading & validation

```swift
// From the bundled default
let theme = try ThemeParser.parseDefault()

// From a specific JSON URL in your app bundle
let theme = try ThemeParser.parse(url: Bundle.main.url(forResource: "aura-ocean", withExtension: "json")!)

// From raw Data
let theme = try ThemeParser.parse(data: jsonData)

// Multi-theme collection with a current selector
let collection = try DesignThemeCollection(
    themes: ["light": lightTheme, "dark": darkTheme],
    current: "light"
)
```

Errors bubble up as `DesignFoundationError`:

- `.invalidJSON(reason:)` — malformed input
- `.missingToken(path:)` — required key not found
- `.invalidValue(path:reason:)` — bad shape (e.g. `weight: "chunky"`)
- `.invalidColor(value:path:)` — non-hex colour value
- `.resourceNotFound(name:)` — bundled resource missing

---

## Alias resolution

Values can point to other tokens with `$` prefix, resolved recursively
before construction:

```json
{
  "colors": {
    "primary":  { "default": { "background": "#3B82F6" } },
    "button": {
      "default": { "background": "$colors.primary.default.background" }
    }
  }
}
```

Cycles are detected and surface as `.invalidValue(...)`.

---

## SwiftUI integration

- `@Environment(\.designTheme) var theme: DesignTheme`
- `.designTheme(_:)` view modifier
- Colour helpers: every `ColorValue` exposes `.color: Color` for direct use
- Font helpers: build a `Font` from a `TypographyValue`

---

## Custom fonts

`TypographyToken.font` maps any non-`system*` family to
`Font.custom(family, …)`, which only renders once the font is registered
with the process. Use `FontRegistrar` to register `.ttf` / `.otf` at runtime
— no `UIAppFonts` `Info.plist` entry needed, so it works from a package:

```swift
import DesignFoundation

// Fonts shipped in a bundle (Resources), registered once at launch:
FontRegistrar.registerFonts(inBundle: .main)

// A single file — the result tells you the name the theme must reference:
let result = FontRegistrar.register(fontAt: url)
print(result.postScriptName)   // ← use THIS as `family` in the theme JSON

// A downloaded font from raw bytes:
FontRegistrar.register(fontData: downloadedData)
```

Registration is process-scoped and **idempotent** (`.alreadyRegistered` is a
success, not an error). Key gotcha: `Font.custom` matches a font's
**PostScript name**, not its file name — feed `result.postScriptName` back
into your theme's `family`, or the text silently falls back to the system
font.

---

## Testing

`DesignFoundationTests` covers parsing, alias resolution, validation, and
each token domain end-to-end. Snapshot suites can be added by parsing a
fixture JSON and asserting the produced `DesignTheme` structure.

See also [`DesignFoundationDebug`](README-DesignFoundationDebug.md) for
a SwiftUI showcase that renders every token for visual regression.
