import Foundation

/// A normalized session activation state, agnostic of `WCSessionActivationState`.
///
/// A ``WatchConnector`` can only initiate transfers while ``activated``.
/// `inactive` / `notActivated` occur transiently on iOS when the user
/// switches between paired Apple Watches (Auto Switch).
public enum ConnectivityActivationState: Sendable, Hashable {

    /// The session has never been activated, or was fully deactivated after
    /// an Apple Watch switch. Call ``WatchConnector/activate()`` to (re)connect.
    case notActivated

    /// iOS-only intermediate state while the system finishes delivering data
    /// already received before moving to ``notActivated``. No new transfers
    /// may be initiated.
    case inactive

    /// The session is live — transfers may be initiated.
    case activated
}
