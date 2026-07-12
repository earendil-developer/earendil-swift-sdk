import Foundation

/// # RouterPermissions
///
/// Cross-target glue between ``RouterFoundation`` and
/// ``PermissionsFoundation``.
///
/// The library ships ``PermissionGuardMiddleware`` — a drop-in router
/// middleware that consults any ``PermissionProvider`` before letting an
/// action reach the reducer. Routes are mapped to a capability through a
/// caller-supplied predicate, so the middleware itself never knows about
/// the app's domain vocabulary.
public enum RouterPermissions {
    public static let version = "1.0.0"
}
