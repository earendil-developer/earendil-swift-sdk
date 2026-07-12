import Foundation

/// A provider that has no values. Every accessor returns `nil`, letting
/// the caller's default value flow through unchanged.
///
/// Use as the default environment injection when no real provider is
/// configured — a preview, an unauthenticated boot, or a client that
/// chose not to integrate a remote flags backend.
public struct NoOpFeatureFlagsProvider: FeatureFlagsProvider {

    public init() {}

    public func bool(_ key: String) async -> Bool? { nil }
    public func string(_ key: String) async -> String? { nil }
    public func int(_ key: String) async -> Int? { nil }
    public func double(_ key: String) async -> Double? { nil }
    public func json<T: Decodable & Sendable>(_ key: String, as type: T.Type) async -> T? { nil }
}
