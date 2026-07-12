import Foundation

/// # EntitlementsPermissions
///
/// Cross-target glue between ``EntitlementsFoundation`` and
/// ``PermissionsFoundation``.
///
/// The library ships ``EntitlementsPermissionProvider`` — an adapter that
/// exposes any ``EntitlementsProvider`` as a ``PermissionProvider``. Once
/// wrapped, the same app-defined ``EntitlementRepresentable`` vocabulary
/// can gate router navigation via the existing
/// ``PermissionGuardMiddleware`` — no bespoke middleware for paywalls.
///
/// The mapping is deliberately shallow:
/// - ``EntitlementStatus/isActive`` → ``PermissionStatus/granted``
/// - anything else                    → ``PermissionStatus/denied``
///
/// "Requesting" an entitlement is a no-op at this layer: unlocking is a
/// paywall flow, not a system prompt. The middleware's `onDenied`
/// callback is where the app hooks in to present the paywall.
public enum EntitlementsPermissions {
    public static let version = "1.0.0"
}
