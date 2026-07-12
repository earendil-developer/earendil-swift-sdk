/// # ConnectivityFoundation
///
/// A backend-agnostic abstraction over iPhone ↔ Apple Watch communication.
///
/// Apple's `WatchConnectivity` (`WCSession`) is delegate-based and delivers
/// its callbacks on a background thread — awkward in an async/await codebase.
/// This foundation wraps it behind a small `Sendable` contract, exactly the
/// way `SystemPermissionsFoundation` wraps `CLLocationManager`'s delegate.
///
/// The foundation ships:
///
/// - ``WatchConnector`` — the contract: async send/transfer operations plus a
///   single ``ConnectivityEvent`` stream for everything the counterpart sends.
/// - ``InMemoryWatchConnector`` — an actor-backed double for tests, previews,
///   and debug menus (capture what you sent, inject reachability, replay
///   incoming events).
/// - `SystemWatchConnector` — the real `WCSession`-backed connector
///   (available only where `WatchConnectivity` exists: iOS and watchOS).
///
/// The protocol and in-memory double are pure Swift and compile on every
/// platform; the system connector is compiled in only under
/// `#if canImport(WatchConnectivity)`, so a module that only needs to model
/// or fake connectivity never links the framework.
public enum ConnectivityFoundation {
    /// The current ConnectivityFoundation package version.
    public static let version = "1.0.0"
}
