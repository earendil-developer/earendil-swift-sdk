import Foundation

/// # RouterAuth
///
/// Cross-target glue between ``RouterFoundation`` and ``AuthFoundation``.
///
/// The library ships ``AuthGuardMiddleware`` — a drop-in router middleware
/// that inspects the current credential (via any ``TokenStore``) and
/// blocks navigation to routes flagged as auth-required, giving the app
/// a hook to trigger a login flow instead.
public enum RouterAuth {
    public static let version = "1.0.0"
}
