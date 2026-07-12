import Foundation

/// A static provider that returns the same ``EntitlementStatus`` for every
/// entitlement.
///
/// Handy as:
/// - a placeholder in composition roots that haven't wired the real
///   backend yet,
/// - a "everything unlocked" provider for previews of paid features,
/// - a "nothing unlocked" provider for previews of paywall gates.
///
/// - Pass ``EntitlementStatus/entitled(expiresAt:)`` (with `nil` for
///   lifetime) to make every gate permissive.
/// - Pass ``EntitlementStatus/notEntitled`` (the default) to keep every
///   feature paywalled.
public struct NoOpEntitlementsProvider<Entitlement: EntitlementRepresentable>: EntitlementsProvider {

    private let fixedStatus: EntitlementStatus

    public init(status: EntitlementStatus = .notEntitled) {
        self.fixedStatus = status
    }

    public func status(of entitlement: Entitlement) async -> EntitlementStatus { fixedStatus }

    public func statuses(of entitlements: Set<Entitlement>) async -> [Entitlement: EntitlementStatus] {
        var result: [Entitlement: EntitlementStatus] = [:]
        result.reserveCapacity(entitlements.count)
        for entitlement in entitlements { result[entitlement] = fixedStatus }
        return result
    }

    public func updates() -> AsyncStream<EntitlementChange<Entitlement>> {
        AsyncStream { continuation in continuation.finish() }
    }

    public func refresh() async throws {}
}
