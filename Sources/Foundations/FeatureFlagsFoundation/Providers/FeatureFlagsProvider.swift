import Foundation

/// The contract every feature-flags backend must satisfy.
///
/// The four scalar accessors (`bool`, `string`, `int`, `double`) return
/// `nil` when the provider has no value for the given key — the caller is
/// expected to fall back to a default (typically via the ``FeatureFlag``
/// helpers). ``json(_:as:)`` decodes a JSON payload for structured
/// variants (multivariate flags, remote config objects).
///
/// ``refresh()`` gives callers a hook to force a re-fetch — providers
/// backed by remote systems SHOULD implement it, while static providers
/// (bundled JSON, in-memory) can leave it as the default no-op.
public protocol FeatureFlagsProvider: Sendable {

    func bool(_ key: String) async -> Bool?
    func string(_ key: String) async -> String?
    func int(_ key: String) async -> Int?
    func double(_ key: String) async -> Double?

    /// Decode a JSON payload for `key` into `T`. Returns `nil` when the
    /// key is absent, or when decoding fails — providers SHOULD log
    /// decoding failures rather than throw, so a bad remote payload can't
    /// crash the caller.
    func json<T: Decodable & Sendable>(_ key: String, as type: T.Type) async -> T?

    /// Refresh whatever the provider caches. Default: no-op.
    func refresh() async throws
}

// MARK: - Defaults

public extension FeatureFlagsProvider {

    /// Default no-op implementation for providers that don't need
    /// asynchronous refresh (bundled JSON, in-memory store, tests).
    func refresh() async throws {}
}

// MARK: - Typed accessors

public extension FeatureFlagsProvider {

    /// Return the flag's value, falling back to its default if the
    /// provider has no entry for it.
    func value(for flag: FeatureFlag<Bool>) async -> Bool {
        await bool(flag.name) ?? flag.defaultValue
    }

    func value(for flag: FeatureFlag<String>) async -> String {
        await string(flag.name) ?? flag.defaultValue
    }

    func value(for flag: FeatureFlag<Int>) async -> Int {
        await int(flag.name) ?? flag.defaultValue
    }

    func value(for flag: FeatureFlag<Double>) async -> Double {
        await double(flag.name) ?? flag.defaultValue
    }
}
