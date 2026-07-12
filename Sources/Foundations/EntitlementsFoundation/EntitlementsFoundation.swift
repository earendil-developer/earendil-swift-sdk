/// # EntitlementsFoundation
///
/// A backend-agnostic abstraction over "does the user have access to X?".
///
/// The foundation ships:
///
/// - ``EntitlementRepresentable`` — the contract every app-defined
///   entitlement key must satisfy (`Hashable`, `Sendable`, `Codable`).
/// - ``EntitlementStatus`` — a four-case status covering the real
///   lifecycles that matter to product code (`notEntitled`, `entitled`,
///   `inGracePeriod`, `inBillingRetry`).
/// - ``EntitlementsProvider`` — the contract every backend must satisfy,
///   generic over the app's ``EntitlementRepresentable`` vocabulary.
/// - ``InMemoryEntitlementsProvider`` — a mutable actor-backed provider
///   with an ``AsyncStream`` updates channel — ideal for tests, previews,
///   and debug menus.
/// - ``NoOpEntitlementsProvider`` — a static provider that returns a
///   fixed status.
///
/// The foundation intentionally has **no dependency on StoreKit, Stripe,
/// RevenueCat, or any payment provider**. Concrete integrations live in
/// separate opt-in targets so a module that only needs to *consult*
/// entitlements (a paywall gate, a UI branch) does not have to link the
/// full payment graph.
///
/// ## Design principle — read model only
///
/// This foundation is **strictly read-only**. The act of *acquiring* an
/// entitlement (purchase, subscription, promo, backend grant) lives
/// elsewhere: the flow provider **writes** the resulting status into an
/// ``EntitlementsProvider`` that the app then reads from. That split is
/// what makes the abstraction robust: 90% of consumer code only needs
/// "is the user Pro?" — not "how did they become Pro?".
public enum EntitlementsFoundation {
    /// The current EntitlementsFoundation package version.
    public static let version = "1.0.0"
}
