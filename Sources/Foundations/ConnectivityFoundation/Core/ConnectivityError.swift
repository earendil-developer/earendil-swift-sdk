import Foundation

/// Failures a ``WatchConnector`` operation can surface.
public enum ConnectivityError: Error, Sendable, Hashable {

    /// `WCSession` is unavailable on this device (e.g. an iPad with no
    /// pairing support, or a platform without WatchConnectivity).
    case unsupported

    /// The session is not ``ConnectivityActivationState/activated`` yet —
    /// call ``WatchConnector/activate()`` and await the
    /// ``ConnectivityEvent/activationDidChange(_:)`` event first.
    case notActivated

    /// An interactive ``WatchConnector/send(_:)`` was attempted while the
    /// counterpart was not reachable. Fall back to
    /// ``WatchConnector/enqueue(_:)`` for guaranteed background delivery.
    case notReachable

    /// The underlying system transfer failed; the associated value carries
    /// the localized description of the originating error.
    case transferFailed(String)

    /// An interactive ``WatchConnector/send(_:)`` did not receive a reply
    /// within the connector's deadline. The underlying `WCSession` request
    /// may still be in flight, but the caller has stopped awaiting it.
    case timedOut
}
