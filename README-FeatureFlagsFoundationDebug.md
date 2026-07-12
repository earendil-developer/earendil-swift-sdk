# FeatureFlagsFoundationDebug

A live override panel for
[`FeatureFlagsFoundation`](README-FeatureFlagsFoundation.md). Drop it into
a debug menu and flip flags in the running app — no rebuild, no remote
dashboard round-trip.

- **Tier**: Debug (ship-optional)
- **Depends on**: `FeatureFlagsFoundation`

---

## What it does

`FeatureFlagOverridePanel` renders a `Form` of the flags you declare and
writes edits straight through to an `InMemoryFeatureFlagsProvider`:

- **Bool** → a `Toggle`
- **String** → a text field
- **Int / Double** → a numeric field (write-through only when the text
  parses, so a half-typed `1.` never clobbers the stored value)
- **Reset** → clears every override back to defaults

It reuses the existing mutable provider rather than inventing a second
override store.

---

## Why you pass the flags in

A provider only answers *per-key* reads — it can't enumerate what flags
exist. So the panel takes the typed `FeatureFlag` keys you want exposed,
usually the very same static keys you already read at call sites:

```swift
extension FeatureFlag where Value == Bool {
    static let newCheckout = FeatureFlag<Bool>("new_checkout", default: false)
    static let betaBanner  = FeatureFlag<Bool>("beta_banner",  default: false)
}
```

---

## Usage

```swift
import FeatureFlagsFoundation
import FeatureFlagsFoundationDebug

// The same in-memory provider your app reads flags from (or a debug
// overlay in a CompositeFeatureFlagsProvider waterfall).
let flags = InMemoryFeatureFlagsProvider()

struct DebugMenu: View {
    @State private var showsFlags = false
    var body: some View {
        Button("Feature flags") { showsFlags = true }
            .featureFlagOverrideSheet(
                isPresented: $showsFlags,
                provider: flags,
                bools:   [.newCheckout, .betaBanner],
                strings: [.paywallVariant]
            )
    }
}
```

Or present `FeatureFlagOverridePanel(provider:bools:…)` however you like —
the whole view is public.

---

## Ship-optional pattern

Because this target lives outside `FeatureFlagsFoundation`, apps opt in
explicitly — import it only in Debug / TestFlight configurations, or gate
entry behind a hidden gesture. Follows the `<Target>Debug` convention.
