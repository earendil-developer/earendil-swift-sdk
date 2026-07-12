import Foundation

/// Everything a counterpart app can push to this device, delivered through a
/// single ``WatchConnector/events`` stream.
///
/// Payloads are opaque `Data` — the caller owns serialization (typically
/// `Codable` via `JSONEncoder`). Keeping the wire format as `Data` sidesteps
/// `WCSession`'s `[String: Any]` dictionaries, which are not `Sendable`.
public enum ConnectivityEvent: Sendable, Equatable {

    /// An interactive message arrived (`sendMessageData`). Only delivered
    /// while both apps are running and reachable.
    case didReceiveMessage(Data)

    /// A guaranteed background payload arrived (`transferUserInfo`). Delivered
    /// in FIFO order, even if this app was launched after it was sent.
    case didReceiveUserInfo(Data)

    /// The counterpart's latest application context arrived
    /// (`updateApplicationContext`) — only the most recent value survives.
    case didReceiveContext(Data)

    /// A file finished transferring. The URL points at a copy this process
    /// owns (moved out of the system's temporary location on receipt).
    case didReceiveFile(URL)

    /// The counterpart's reachability flipped — the associated value is the
    /// new `isReachable`. Interactive ``WatchConnector/send(_:)`` only
    /// succeeds while `true`.
    case reachabilityDidChange(Bool)

    /// The session's activation state changed.
    case activationDidChange(ConnectivityActivationState)
}
