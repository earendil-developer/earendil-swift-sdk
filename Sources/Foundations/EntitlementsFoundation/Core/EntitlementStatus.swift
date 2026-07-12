import Foundation

/// The lifecycle of an entitlement, normalized across backends.
///
/// This enum was designed against three real-world backends (StoreKit 2,
/// RevenueCat, and a custom REST API) — the four cases below are the
/// smallest set that lets consumer code make correct product decisions
/// without knowing where the data comes from.
public enum EntitlementStatus: Sendable, Hashable, Codable {

    /// The user has never held this entitlement, or it has fully expired
    /// past every grace window.
    case notEntitled

    /// The user currently holds this entitlement.
    ///
    /// `expiresAt == nil` means a lifetime / non-consuming purchase.
    /// A future date means an active subscription — callers that display
    /// "renews on …" can read the date directly.
    case entitled(expiresAt: Date?)

    /// The user's most recent renewal payment failed, but the store has
    /// granted a grace window during which access is preserved. This is
    /// the StoreKit "billing grace period" and its Stripe/RevenueCat
    /// equivalents — treat as **still active** in the UI but consider
    /// nudging the user to update their payment method.
    case inGracePeriod(until: Date)

    /// The store is retrying a failed charge and has NOT extended a grace
    /// window — access may still be granted temporarily depending on the
    /// backend's policy. Treat as active but higher-priority nudge than
    /// grace.
    case inBillingRetry(until: Date)

    // MARK: - Convenience

    /// `true` when the entitlement should be treated as currently held —
    /// the union of the three "granting" cases. This is the accessor
    /// consumer code uses 95% of the time.
    public var isActive: Bool {
        switch self {
        case .entitled, .inGracePeriod, .inBillingRetry: true
        case .notEntitled:                               false
        }
    }

    /// The moment after which the entitlement stops being active, or
    /// `nil` for lifetime grants and non-entitled statuses. Handy for
    /// showing renewal / expiry banners.
    public var expiresAt: Date? {
        switch self {
        case .entitled(let date):            date
        case .inGracePeriod(let date),
             .inBillingRetry(let date):      date
        case .notEntitled:                   nil
        }
    }

    /// `true` when the current status indicates a payment issue the user
    /// can act on. UIs typically surface a "fix billing" CTA in this case.
    public var needsBillingAttention: Bool {
        switch self {
        case .inGracePeriod, .inBillingRetry: true
        case .entitled, .notEntitled:         false
        }
    }
}
