import Foundation

/// The contract every app-defined entitlement key must satisfy.
///
/// An entitlement is a lightweight, value-typed identifier for a
/// capability the user may unlock — a subscription tier, a one-shot
/// unlock, a role, a feature flag treated as a paid gate. It carries
/// just enough information to look up its status.
///
/// Keeping entitlements as plain values ensures they are `Hashable`
/// (usable as dictionary keys in ``EntitlementsProvider`` implementations),
/// `Sendable` (safe across actor boundaries), and `Codable` (state
/// restoration, backend round-trips, snapshot testing).
///
/// ```swift
/// enum AppEntitlement: String, EntitlementRepresentable {
///     case proMonthly
///     case proYearly
///     case removeAds
///     case earlyAccess
/// }
/// ```
public protocol EntitlementRepresentable: Hashable, Sendable, Codable {}
