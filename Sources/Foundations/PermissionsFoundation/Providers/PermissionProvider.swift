import Foundation

/// The contract every permission backend must satisfy.
///
/// A provider exposes two operations, both async to accommodate providers
/// that need to hop to the main actor (system APIs) or coalesce concurrent
/// prompts. Providers MUST be safe to call from arbitrary concurrency
/// contexts — typically by being an `actor` or by wrapping thread-safe
/// system APIs.
///
/// The generic ``Kind`` associated type lets an app model any capability
/// vocabulary it wants — iOS system permissions, per-feature toggles,
/// business-level entitlements — while sharing the same middleware and
/// UX plumbing.
///
/// ```swift
/// enum FeatureCapability: Hashable, Sendable {
///     case exportPDF
///     case bulkImport
/// }
///
/// let provider = InMemoryPermissionProvider<FeatureCapability>(
///     statuses: [.exportPDF: .granted]
/// )
/// let status = await provider.status(of: .exportPDF)
/// ```
public protocol PermissionProvider<Kind>: Sendable {

    /// The capability vocabulary this provider answers questions about.
    associatedtype Kind: Hashable & Sendable

    /// Return the current authorization status for `kind` **without**
    /// triggering a system prompt.
    func status(of kind: Kind) async -> PermissionStatus

    /// Request access to `kind`. When the current status is
    /// ``PermissionStatus/notDetermined`` this SHOULD trigger the system
    /// prompt; for any terminal status (`granted`, `denied`, `restricted`)
    /// it MUST return the current status unchanged.
    ///
    /// Callers can treat this as an idempotent "ensure access" — safe to
    /// call even when the status is already known.
    func request(_ kind: Kind) async -> PermissionStatus
}
