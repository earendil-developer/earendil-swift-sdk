import Foundation

/// A normalized authorization status, agnostic of the underlying system API.
///
/// Different Apple frameworks expose slightly different authorization enums
/// (`AVAuthorizationStatus`, `CLAuthorizationStatus`,
/// `UNAuthorizationStatus`, `PHAuthorizationStatus`, …). ``PermissionStatus``
/// collapses them into four cases that a caller can act on without knowing
/// which capability was probed.
public enum PermissionStatus: Sendable, Hashable {

    /// The user has not been asked yet — a subsequent
    /// ``PermissionProvider/request(_:)`` call SHOULD trigger the system
    /// prompt.
    case notDetermined

    /// The capability may be used.
    case granted

    /// The user explicitly refused. Recovery requires sending the user to
    /// the Settings app — a re-request will not re-prompt.
    case denied

    /// The capability is unavailable for reasons outside the user's control
    /// (parental controls, MDM policy, hardware restriction). Treat as a
    /// terminal deny that no in-app UX can recover from.
    case restricted

    /// `true` when the capability may be used right now.
    public var isGranted: Bool { self == .granted }

    /// `true` when a further ``PermissionProvider/request(_:)`` can plausibly
    /// change the outcome — i.e. the OS has not committed to an answer yet.
    public var isPromptable: Bool { self == .notDetermined }
}
