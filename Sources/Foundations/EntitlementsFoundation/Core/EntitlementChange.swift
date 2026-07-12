import Foundation

/// A single change event emitted on an
/// ``EntitlementsProvider/updates()`` stream.
///
/// Providers SHOULD emit a change whenever any tracked entitlement
/// transitions to a new status — including when a status is set to the
/// same value it already had if the caller cares about "refresh happened"
/// signals. Consumer code typically observes this stream to invalidate
/// UI caches or propagate the new state to downstream services.
public struct EntitlementChange<Entitlement: EntitlementRepresentable>: Sendable, Hashable {

    public let entitlement: Entitlement
    public let status: EntitlementStatus

    public init(entitlement: Entitlement, status: EntitlementStatus) {
        self.entitlement = entitlement
        self.status = status
    }
}
