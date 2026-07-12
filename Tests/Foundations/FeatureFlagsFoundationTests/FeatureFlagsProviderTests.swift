import Foundation
import Testing
@testable import FeatureFlagsFoundation

@Suite("Feature flags providers")
struct FeatureFlagsProviderTests {

    private static let newCheckout = FeatureFlag<Bool>("new_checkout", default: false)
    private static let apiTimeout  = FeatureFlag<Int>("api_timeout_ms", default: 5000)
    private static let variant     = FeatureFlag<String>("cta_variant", default: "control")

    // MARK: - In-memory

    @Test("InMemory provider returns the value it was seeded with")
    func inMemoryReadsSeeded() async throws {
        let provider = InMemoryFeatureFlagsProvider(
            bools: ["new_checkout": true],
            ints: ["api_timeout_ms": 12_000]
        )
        #expect(await provider.value(for: Self.newCheckout) == true)
        #expect(await provider.value(for: Self.apiTimeout) == 12_000)
    }

    @Test("InMemory provider falls back to the flag's default when unset")
    func inMemoryFallsBackToDefault() async throws {
        let provider = InMemoryFeatureFlagsProvider()
        #expect(await provider.value(for: Self.newCheckout) == false)
        #expect(await provider.value(for: Self.variant) == "control")
    }

    @Test("InMemory provider observes runtime writes")
    func inMemoryLiveUpdate() async throws {
        let provider = InMemoryFeatureFlagsProvider()
        await provider.set(true, for: "new_checkout")
        #expect(await provider.value(for: Self.newCheckout) == true)
        await provider.reset()
        #expect(await provider.value(for: Self.newCheckout) == false)
    }

    @Test("InMemory provider round-trips JSON values")
    func inMemoryJSON() async throws {
        struct Variant: Codable, Sendable, Equatable {
            let color: String
            let priority: Int
        }

        let provider = InMemoryFeatureFlagsProvider()
        let variant = Variant(color: "green", priority: 3)
        try await provider.setJSON(variant, for: "cta_config")

        let decoded = await provider.json("cta_config", as: Variant.self)
        #expect(decoded == variant)
    }

    // MARK: - NoOp

    @Test("NoOp provider always returns the flag's default")
    func noOpReturnsDefault() async throws {
        let provider = NoOpFeatureFlagsProvider()
        #expect(await provider.value(for: Self.newCheckout) == false)
        #expect(await provider.value(for: Self.apiTimeout) == 5000)
    }

    // MARK: - Composite waterfall

    @Test("Composite returns the first non-nil value from its providers")
    func compositeWaterfall() async throws {
        let overrides = InMemoryFeatureFlagsProvider(bools: ["new_checkout": true])
        let remote    = InMemoryFeatureFlagsProvider(bools: ["new_checkout": false])
        let defaults  = InMemoryFeatureFlagsProvider(bools: ["new_checkout": false])

        let composite = CompositeFeatureFlagsProvider([overrides, remote, defaults])
        // Overrides win — they're first.
        #expect(await composite.value(for: Self.newCheckout) == true)
    }

    @Test("Composite falls through to the next provider when one is empty")
    func compositeFallsThrough() async throws {
        let empty  = InMemoryFeatureFlagsProvider()
        let filled = InMemoryFeatureFlagsProvider(strings: ["cta_variant": "purple"])

        let composite = CompositeFeatureFlagsProvider([empty, filled])
        #expect(await composite.value(for: Self.variant) == "purple")
    }

    @Test("Composite returns the flag default when no provider has a value")
    func compositeAllEmpty() async throws {
        let composite = CompositeFeatureFlagsProvider([
            InMemoryFeatureFlagsProvider(),
            NoOpFeatureFlagsProvider()
        ])
        #expect(await composite.value(for: Self.apiTimeout) == 5000)
    }
}
