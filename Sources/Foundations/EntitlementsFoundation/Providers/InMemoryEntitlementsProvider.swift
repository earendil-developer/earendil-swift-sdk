import Foundation

/// An actor-backed provider with mutable per-entitlement state and a
/// live ``updates()`` stream.
///
/// Ideal for:
/// - **Tests** — seed a status, exercise the SUT, assert on updates.
/// - **Previews** — dial an entitlement on/off to preview every branch
///   of a paywall.
/// - **Debug menus** — flip an entitlement live in the running app to
///   simulate a purchase without touching StoreKit.
///
/// Unlisted entitlements read as ``EntitlementStatus/notEntitled`` —
/// matching the initial state of a freshly installed app.
///
/// ```swift
/// enum E: String, EntitlementRepresentable { case pro }
///
/// let provider = InMemoryEntitlementsProvider<E>(
///     statuses: [.pro: .entitled(expiresAt: nil)]
/// )
/// #expect(await provider.isActive(.pro))
///
/// // Later, simulate expiry:
/// await provider.set(.notEntitled, for: .pro)
/// ```
public actor InMemoryEntitlementsProvider<Entitlement: EntitlementRepresentable>: EntitlementsProvider {

    private var storage: [Entitlement: EntitlementStatus]
    private var continuations: [UUID: AsyncStream<EntitlementChange<Entitlement>>.Continuation] = [:]

    public init(statuses: [Entitlement: EntitlementStatus] = [:]) {
        self.storage = statuses
    }

    // MARK: - EntitlementsProvider

    public func status(of entitlement: Entitlement) -> EntitlementStatus {
        storage[entitlement] ?? .notEntitled
    }

    public func statuses(of entitlements: Set<Entitlement>) -> [Entitlement: EntitlementStatus] {
        var result: [Entitlement: EntitlementStatus] = [:]
        result.reserveCapacity(entitlements.count)
        for entitlement in entitlements {
            result[entitlement] = storage[entitlement] ?? .notEntitled
        }
        return result
    }

    public nonisolated func updates() -> AsyncStream<EntitlementChange<Entitlement>> {
        AsyncStream { continuation in
            let id = UUID()
            let register: @Sendable () async -> Void = { [weak self] in
                await self?.register(id, continuation: continuation)
            }
            Task { await register() }

            continuation.onTermination = { [weak self] _ in
                Task { await self?.unregister(id) }
            }
        }
    }

    public func refresh() async throws {
        // In-memory has no remote state to sync with.
    }

    // MARK: - Mutation (test / preview / debug affordances)

    /// Overwrite the status of `entitlement` and notify every active
    /// ``updates()`` subscriber.
    public func set(_ status: EntitlementStatus, for entitlement: Entitlement) {
        storage[entitlement] = status
        broadcast(EntitlementChange(entitlement: entitlement, status: status))
    }

    /// Batch mutation — atomic from the caller's perspective (all writes
    /// happen before any of the change events are emitted).
    public func set(_ updates: [Entitlement: EntitlementStatus]) {
        for (entitlement, status) in updates {
            storage[entitlement] = status
        }
        for (entitlement, status) in updates {
            broadcast(EntitlementChange(entitlement: entitlement, status: status))
        }
    }

    /// Remove any stored value for `entitlement` — the next read returns
    /// ``EntitlementStatus/notEntitled``. Emits a corresponding change.
    public func clear(_ entitlement: Entitlement) {
        storage.removeValue(forKey: entitlement)
        broadcast(EntitlementChange(entitlement: entitlement, status: .notEntitled))
    }

    /// Drop every stored status. Does NOT emit changes — use this in
    /// test teardown, not to simulate a mass revocation (call
    /// ``clear(_:)`` per entitlement for that).
    public func reset() {
        storage.removeAll()
    }

    // MARK: - Internals

    private func register(
        _ id: UUID,
        continuation: AsyncStream<EntitlementChange<Entitlement>>.Continuation
    ) {
        continuations[id] = continuation
    }

    private func unregister(_ id: UUID) {
        continuations.removeValue(forKey: id)?.finish()
    }

    private func broadcast(_ change: EntitlementChange<Entitlement>) {
        for continuation in continuations.values {
            continuation.yield(change)
        }
    }
}
