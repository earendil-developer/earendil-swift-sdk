# FeatureFlagsFoundation

A provider-agnostic contract for reading feature flag values. Type-safe
keys, waterfall composition, and adapters for any backend (LaunchDarkly,
PostHog, Firebase Remote Config, bundled JSON, HTTP endpoint).

- **Tier**: Foundation
- **Depends on**: Nothing

---

## Typed keys

Bundle the flag name **with** its default value at the declaration site
— no stringly-typed fallback logic sprinkled through the codebase:

```swift
extension FeatureFlag where Value == Bool {
    static let newCheckout   = FeatureFlag<Bool>("new_checkout", default: false)
    static let showTutorial  = FeatureFlag<Bool>("show_tutorial", default: true)
    static let enableHaptics = FeatureFlag<Bool>("enable_haptics", default: true)
}

extension FeatureFlag where Value == Int {
    static let apiTimeoutMs = FeatureFlag<Int>("api_timeout_ms", default: 15_000)
    static let maxCartItems = FeatureFlag<Int>("max_cart_items", default: 100)
}

extension FeatureFlag where Value == String {
    static let paymentProvider = FeatureFlag<String>("payment_provider", default: "stripe")
}
```

Reading returns the concrete `Value`, never `Value?`:

```swift
let enabled = await provider.value(for: .newCheckout)   // Bool
let timeout = await provider.value(for: .apiTimeoutMs)  // Int
```

---

## The provider protocol

```swift
public protocol FeatureFlagsProvider: Sendable {
    func bool(_ key: String) async -> Bool?
    func string(_ key: String) async -> String?
    func int(_ key: String) async -> Int?
    func double(_ key: String) async -> Double?
    func json<T: Decodable & Sendable>(_ key: String, as type: T.Type) async -> T?

    func refresh() async throws         // default: no-op
}
```

Raw accessors return `Optional` (nil = provider has no value). Use the
`value(for:)` typed accessors for the default-aware version.

---

## Ship-in-the-box providers

| Provider | Use case |
|---|---|
| `NoOpFeatureFlagsProvider` | No values — every call returns `nil` so defaults flow through. Default env value. |
| `InMemoryFeatureFlagsProvider` (actor) | Mutable store — tests, previews, debug menus. Supports typed writes + JSON round-trip. |
| `CompositeFeatureFlagsProvider` | Waterfall — asks providers in order until one has a value. Concurrent `refresh()`. |

---

## Waterfall in practice

The killer pattern for real apps — override chain from highest to
lowest priority:

```swift
let provider = CompositeFeatureFlagsProvider([
    debugOverrides,     // dev menu toggles          — highest
    launchDarklyRemote, // production remote source
    bundledDefaults     // JSON in the app bundle    — safety net
])

try await provider.refresh()   // fans out to every child concurrently

let enabled = await provider.value(for: .newCheckout)
// The first provider with a non-nil answer wins.
```

Never falls through to `nil` at the top — the flag's `default` is
returned when every provider is empty.

---

## Provider adapters (you write these)

Skeleton for LaunchDarkly:

```swift
import LaunchDarkly

struct LaunchDarklyProvider: FeatureFlagsProvider {
    let client: LDClient

    func bool(_ key: String) async -> Bool?     { client.variation(forKey: key, defaultValue: nil) }
    func string(_ key: String) async -> String? { client.variation(forKey: key, defaultValue: nil) }
    func int(_ key: String) async -> Int?       { client.variation(forKey: key, defaultValue: nil) }
    func double(_ key: String) async -> Double? { client.variation(forKey: key, defaultValue: nil) }

    func json<T: Decodable & Sendable>(_ key: String, as type: T.Type) async -> T? {
        guard let data = client.jsonVariation(forKey: key, defaultValue: nil)?.data else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    func refresh() async throws {
        await withCheckedContinuation { cont in
            client.identify(context: currentContext) { cont.resume() }
        }
    }
}
```

Same pattern for `FirebaseRemoteConfigProvider`, `PostHogProvider`,
a custom `HTTPBackendProvider`, or a bundled `JSONFileProvider`.

---

## Debug menu integration

`InMemoryFeatureFlagsProvider` is the perfect override layer for a
debug menu — a toggle mutates the actor, and every subsequent read
sees the new value:

```swift
struct DebugFlagsView: View {
    let overrides: InMemoryFeatureFlagsProvider
    @State private var newCheckout = false

    var body: some View {
        Toggle("New Checkout", isOn: $newCheckout)
            .onChange(of: newCheckout) { _, new in
                Task { await overrides.set(new, for: "new_checkout") }
            }
    }
}
```

Layer `overrides` at position 0 in a `CompositeFeatureFlagsProvider`
and QA can toggle any flag live without a rebuild.

---

## Multivariate flags (JSON payloads)

```swift
struct CTAConfig: Codable, Sendable {
    let color: String
    let text: String
    let priority: Int
}

let overrides = InMemoryFeatureFlagsProvider()
try await overrides.setJSON(
    CTAConfig(color: "green", text: "Buy now", priority: 1),
    for: "cta_config"
)

let config = await provider.json("cta_config", as: CTAConfig.self)
```

---

## Testing

`InMemoryFeatureFlagsProvider` seeds flags directly — no mocking framework
needed:

```swift
@Test("checkout flow reads the new_checkout flag")
func readsFlag() async throws {
    let flags = InMemoryFeatureFlagsProvider(bools: ["new_checkout": true])
    let service = CheckoutService(flags: flags)

    #expect(await service.usesNewCheckout() == true)
}
```

---

## What's *not* here (by design)

- Vendor SDKs — user-owned adapters
- Rollout / percentage / targeting logic — backend concern
- Streaming updates / real-time push — provider-specific, expose via
  observable state in the adapter if you need it
