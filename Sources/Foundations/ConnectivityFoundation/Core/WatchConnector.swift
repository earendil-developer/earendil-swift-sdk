import Foundation

/// The contract for iPhone ↔ Apple Watch communication.
///
/// Every operation is async so the underlying `WCSession` (whose callbacks
/// arrive on a background thread) can be bridged without leaking delegates or
/// Combine into callers. Incoming traffic is exposed as one
/// ``ConnectivityEvent`` stream rather than a delegate.
///
/// The four send paths mirror `WCSession`'s delivery guarantees — pick by
/// urgency vs. reliability:
///
/// | Method | Delivery | Use for |
/// |---|---|---|
/// | ``send(_:)`` | immediate, needs reachable, replies | remote-controlling the counterpart live |
/// | ``enqueue(_:)`` | guaranteed, background, FIFO | data that must arrive, eventually |
/// | ``updateContext(_:)`` | latest-only, background, overwrites | "current state" snapshots |
/// | ``transferFile(_:metadata:)`` | guaranteed, background | workouts, exports, images |
///
/// ```swift
/// let connector: any WatchConnector = SystemWatchConnector()
/// await connector.activate()
///
/// // React to whatever the counterpart sends.
/// Task {
///     for await event in connector.events {
///         if case let .didReceiveMessage(data) = event { handle(data) }
///     }
/// }
///
/// // Drive the counterpart live, falling back to guaranteed delivery.
/// do {
///     let reply = try await connector.send(command)
/// } catch ConnectivityError.notReachable {
///     try await connector.enqueue(command)
/// }
/// ```
///
/// - Note: ``events`` is a single-consumer stream. Iterate it from exactly one
///   task (usually a long-lived one owned by your connectivity coordinator).
public protocol WatchConnector: Sendable {

    /// The stream of everything the counterpart pushes to this device.
    /// Single-consumer — iterate from one task only.
    var events: AsyncStream<ConnectivityEvent> { get }

    /// Activate the session. Idempotent and safe to call on launch; the
    /// resulting state arrives via ``ConnectivityEvent/activationDidChange(_:)``.
    func activate() async

    /// The current activation state, without triggering activation.
    func activationState() async -> ConnectivityActivationState

    /// Whether the counterpart is reachable right now — i.e. whether
    /// ``send(_:)`` can currently succeed.
    func isReachable() async -> Bool

    /// Send an interactive message and await the counterpart's reply.
    ///
    /// - Throws: ``ConnectivityError/notReachable`` if the counterpart is not
    ///   reachable, ``ConnectivityError/notActivated`` if the session is not
    ///   active, or ``ConnectivityError/transferFailed(_:)`` on a wire error.
    func send(_ message: Data) async throws -> Data

    /// Queue a payload for guaranteed background delivery (FIFO). Returns as
    /// soon as the transfer is enqueued — not when it lands.
    func enqueue(_ userInfo: Data) async throws

    /// Replace the counterpart's application context with `context`. Only the
    /// most recent value is ever delivered; older un-delivered contexts are
    /// discarded.
    func updateContext(_ context: Data) async throws

    /// Queue a file for guaranteed background transfer, with optional metadata.
    func transferFile(_ fileURL: URL, metadata: Data?) async throws
}
