/// # SystemPermissionsFoundation
///
/// Concrete implementations of ``PermissionProvider`` backed by the Apple
/// system authorization APIs (`AVFoundation`, `CoreLocation`,
/// `UserNotifications`, `Photos`).
///
/// This target is intentionally separate from `PermissionsFoundation` so a
/// module that only needs to *consult* a provider — a middleware, a
/// pure-Swift service — does not have to pull `AVFoundation` &
/// `CoreLocation` into its link graph.
///
/// The library ships:
///
/// - ``SystemPermission`` — an enum covering the most common iOS
///   capabilities (camera, microphone, location when in use, push
///   notifications, photo library).
/// - ``SystemPermissionProvider`` — a ``PermissionProvider`` whose
///   `Kind == SystemPermission`, wrapping the underlying system APIs.
///
/// ## Info.plist requirements
///
/// This target does **not** register any usage descriptions — that is the
/// host app's responsibility. Requesting a capability whose
/// `NS<Capability>UsageDescription` is missing will crash on first
/// invocation, as always on Apple platforms.
public enum SystemPermissionsFoundation {
    /// The current SystemPermissionsFoundation package version.
    public static let version = "1.0.0"
}
