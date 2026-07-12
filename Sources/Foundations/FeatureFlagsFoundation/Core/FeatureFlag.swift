import Foundation

/// A phantom-typed identifier for a feature flag.
///
/// Bundling the key name **with** its default value at the definition
/// site removes the "what should I pass here?" problem at every read
/// site — call ``FeatureFlagsProvider/value(for:)`` and you get either
/// the remote value or the default, never `nil`.
///
/// ```swift
/// extension FeatureFlag where Value == Bool {
///     static let newCheckout = FeatureFlag<Bool>("new_checkout", default: false)
/// }
///
/// let enabled = await provider.value(for: .newCheckout)
/// ```
public struct FeatureFlag<Value: Sendable>: Sendable {

    public let name: String
    public let defaultValue: Value

    public init(_ name: String, default defaultValue: Value) {
        self.name = name
        self.defaultValue = defaultValue
    }
}

// MARK: - Hashable

extension FeatureFlag: Hashable where Value: Hashable {}

// MARK: - Equatable

extension FeatureFlag: Equatable where Value: Equatable {}
