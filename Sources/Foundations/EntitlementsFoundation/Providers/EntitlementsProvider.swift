import Foundation

/// The contract every entitlements backend must satisfy.
///
/// Providers are consumed by paywalls, feature-gating code, and UI
/// branching — anywhere the app needs to answer "does the user have X?".
/// The protocol is intentionally **read-only**: acquisition flows
/// (purchase, restore, promo redemption) live in separate targets that
/// *write* into a concrete provider the app owns.
///
/// The generic ``Entitlement`` associated type lets each app model its
/// own vocabulary. A B2C app might expose `.proMonthly` and `.removeAds`;
/// a B2B app might expose `.seat(id:)`, `.role(.admin)`, etc.
///
/// ```swift
/// enum AppEntitlement: String, EntitlementRepresentable {
///     case proMonthly, removeAds
/// }
///
/// let provider = InMemoryEntitlementsProvider<AppEntitlement>(
///     statuses: [.proMonthly: .entitled(expiresAt: .now.addingTimeInterval(30 * 86_400))]
/// )
/// let status = await provider.status(of: .proMonthly)
/// if status.isActive { /* show Pro UI */ }
/// ```
public protocol EntitlementsProvider<Entitlement>: Sendable {

    /// The vocabulary of capabilities this provider knows about.
    associatedtype Entitlement: EntitlementRepresentable

    /// Return the current status for a single entitlement.
    func status(of entitlement: Entitlement) async -> EntitlementStatus

    /// Return statuses for many entitlements in one round-trip. Backends
    /// that talk to a remote server SHOULD override the default
    /// implementation to avoid N sequential fetches.
    func statuses(of entitlements: Set<Entitlement>) async -> [Entitlement: EntitlementStatus]

    /// A stream of status changes. Providers emit whenever any tracked
    /// entitlement transitions — this is how the UI stays live after a
    /// purchase completes, a refund arrives, or a subscription lapses.
    ///
    /// Callers get an independent iteration — dropping the returned
    /// stream unsubscribes automatically.
    func updates() -> AsyncStream<EntitlementChange<Entitlement>>

    /// Force a re-fetch from the backing store. Useful:
    ///
    /// - after a purchase completes (the flow layer writes to the
    ///   provider, then calls `refresh()` to reconcile with the source
    ///   of truth server-side),
    /// - on app foreground (subscription may have expired while backgrounded),
    /// - on manual "Restore purchases" tap.
    ///
    /// Providers with no notion of remote state (in-memory, mocks) can
    /// leave this as the default no-op.
    func refresh() async throws
}

// MARK: - Defaults

public extension EntitlementsProvider {

    /// Default implementation — issues N sequential `status(of:)` calls.
    /// Override in providers that can batch server-side.
    func statuses(of entitlements: Set<Entitlement>) async -> [Entitlement: EntitlementStatus] {
        var result: [Entitlement: EntitlementStatus] = [:]
        result.reserveCapacity(entitlements.count)
        for entitlement in entitlements {
            result[entitlement] = await status(of: entitlement)
        }
        return result
    }

    /// Default no-op — providers with no remote state don't need to
    /// implement this.
    func refresh() async throws {}
}

// MARK: - Convenience reads

public extension EntitlementsProvider {

    /// Shortcut for the most common check — "is this entitlement currently
    /// active?". Reads ``EntitlementStatus/isActive`` on the underlying
    /// status.
    func isActive(_ entitlement: Entitlement) async -> Bool {
        await status(of: entitlement).isActive
    }
}
