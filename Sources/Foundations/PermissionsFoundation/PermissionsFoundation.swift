/// # PermissionsFoundation
///
/// A backend-agnostic abstraction over "may I use this capability?".
///
/// The foundation ships:
///
/// - ``PermissionStatus`` — a normalized four-case status (`notDetermined`,
///   `granted`, `denied`, `restricted`) that erases the differences between
///   iOS's various authorization enums.
/// - ``PermissionProvider`` — the contract every backend must satisfy,
///   generic over an app-defined ``PermissionProvider/Kind``.
/// - ``InMemoryPermissionProvider`` — a mutable in-memory provider useful
///   for tests, previews, and debug menus.
/// - ``NoOpPermissionProvider`` — a static provider that returns the same
///   configured status for every request.
///
/// The foundation intentionally has **no dependency on Apple system
/// frameworks** (`AVFoundation`, `CoreLocation`, `UserNotifications`, …).
/// Concrete iOS implementations live in `SystemPermissionsFoundation` so a
/// module that only needs to *consult* a provider does not have to pull in
/// the whole capability graph.
public enum PermissionsFoundation {
    /// The current PermissionsFoundation package version.
    public static let version = "1.0.0"
}
