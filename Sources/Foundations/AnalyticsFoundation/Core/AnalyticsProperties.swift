import Foundation

/// A type-safe wrapper around the key-value payload attached to analytics
/// events, screens, or user traits.
///
/// The wrapper enforces that only ``AnalyticsValue`` variants can be
/// stored, preventing accidental `Any` boxing and guaranteeing every value
/// is `Sendable` and JSON-safe.
public struct AnalyticsProperties: Sendable, Hashable, ExpressibleByDictionaryLiteral {

    public typealias Key = String
    public typealias Value = AnalyticsValue

    private var storage: [String: AnalyticsValue]

    // MARK: - Init

    public init(_ storage: [String: AnalyticsValue] = [:]) {
        self.storage = storage
    }

    public init(dictionaryLiteral elements: (String, AnalyticsValue)...) {
        self.storage = Dictionary(uniqueKeysWithValues: elements)
    }

    // MARK: - Access

    public subscript(key: String) -> AnalyticsValue? {
        get { storage[key] }
        set { storage[key] = newValue }
    }

    public var keys: Dictionary<String, AnalyticsValue>.Keys { storage.keys }
    public var count: Int { storage.count }
    public var isEmpty: Bool { storage.isEmpty }

    /// The underlying dictionary. Exposed for provider adapters that need
    /// to hand the payload off to a third-party SDK.
    public var raw: [String: AnalyticsValue] { storage }

    // MARK: - Merging

    /// Returns a new set of properties with the given ones merged on top.
    /// Values in `other` take precedence over existing values for
    /// duplicate keys — useful for layering context (session → screen →
    /// event) at dispatch time.
    public func merging(_ other: AnalyticsProperties) -> AnalyticsProperties {
        AnalyticsProperties(storage.merging(other.storage) { _, new in new })
    }
}
