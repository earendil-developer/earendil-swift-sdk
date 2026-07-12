import Foundation

/// Consults a chain of providers in order, returning the first non-`nil`
/// value.
///
/// The "waterfall" semantics let you layer sources by precedence:
///
/// ```swift
/// let provider = CompositeFeatureFlagsProvider([
///     debugOverrides,     // dev menu toggles — highest priority
///     remoteConfig,       // LaunchDarkly / Firebase
///     bundledDefaults     // shipped JSON — safety net
/// ])
/// ```
///
/// ``refresh()`` fans out to every downstream provider concurrently and
/// re-throws the first error encountered — a partial refresh (some
/// backends failing) still updates the successful ones.
public struct CompositeFeatureFlagsProvider: FeatureFlagsProvider {

    private let providers: [any FeatureFlagsProvider]

    public init(_ providers: [any FeatureFlagsProvider]) {
        self.providers = providers
    }

    // MARK: - Reads (waterfall)

    public func bool(_ key: String) async -> Bool? {
        for provider in providers {
            if let value = await provider.bool(key) { return value }
        }
        return nil
    }

    public func string(_ key: String) async -> String? {
        for provider in providers {
            if let value = await provider.string(key) { return value }
        }
        return nil
    }

    public func int(_ key: String) async -> Int? {
        for provider in providers {
            if let value = await provider.int(key) { return value }
        }
        return nil
    }

    public func double(_ key: String) async -> Double? {
        for provider in providers {
            if let value = await provider.double(key) { return value }
        }
        return nil
    }

    public func json<T: Decodable & Sendable>(_ key: String, as type: T.Type) async -> T? {
        for provider in providers {
            if let value = await provider.json(key, as: type) { return value }
        }
        return nil
    }

    // MARK: - Refresh (fan-out)

    public func refresh() async throws {
        try await withThrowingTaskGroup(of: Void.self) { group in
            for provider in providers {
                group.addTask { try await provider.refresh() }
            }
            try await group.waitForAll()
        }
    }
}
