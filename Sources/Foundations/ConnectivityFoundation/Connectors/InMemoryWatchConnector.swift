import Foundation

/// An actor-backed ``WatchConnector`` that records outbound traffic and lets
/// tests replay inbound events — never touches `WCSession`.
///
/// Ideal for tests (assert on what you sent, inject a reply, flip
/// reachability), previews, and debug menus.
///
/// ```swift
/// let connector = InMemoryWatchConnector(isReachable: true, reply: { _ in ackData })
/// let reply = try await connector.send(command)     // returns ackData
/// #expect(await connector.sentMessages == [command])
///
/// await connector.simulateIncomingMessage(pushData) // shows up on `events`
/// ```
public actor InMemoryWatchConnector: WatchConnector {

    public nonisolated let events: AsyncStream<ConnectivityEvent>
    private let continuation: AsyncStream<ConnectivityEvent>.Continuation

    /// Interactive messages passed to ``send(_:)``, in order.
    public private(set) var sentMessages: [Data] = []
    /// Payloads passed to ``enqueue(_:)``, in order.
    public private(set) var enqueuedUserInfo: [Data] = []
    /// Contexts passed to ``updateContext(_:)``, in order (latest is `.last`).
    public private(set) var contextUpdates: [Data] = []
    /// File URLs passed to ``transferFile(_:metadata:)``, in order.
    public private(set) var transferredFiles: [URL] = []

    private var currentActivationState: ConnectivityActivationState
    private var reachable: Bool
    private var replyProvider: @Sendable (Data) -> Data

    public init(
        activationState: ConnectivityActivationState = .notActivated,
        isReachable: Bool = false,
        reply: @escaping @Sendable (Data) -> Data = { _ in Data() }
    ) {
        let (stream, continuation) = AsyncStream<ConnectivityEvent>.makeStream()
        self.events = stream
        self.continuation = continuation
        self.currentActivationState = activationState
        self.reachable = isReachable
        self.replyProvider = reply
    }

    // MARK: - WatchConnector

    public func activate() {
        currentActivationState = .activated
        continuation.yield(.activationDidChange(.activated))
    }

    public func activationState() -> ConnectivityActivationState { currentActivationState }

    public func isReachable() -> Bool { reachable }

    public func send(_ message: Data) throws -> Data {
        sentMessages.append(message)
        guard reachable else { throw ConnectivityError.notReachable }
        return replyProvider(message)
    }

    public func enqueue(_ userInfo: Data) throws {
        enqueuedUserInfo.append(userInfo)
    }

    public func updateContext(_ context: Data) throws {
        contextUpdates.append(context)
    }

    public func transferFile(_ fileURL: URL, metadata: Data?) throws {
        transferredFiles.append(fileURL)
    }

    // MARK: - Test / preview affordances

    /// Flip reachability and emit a ``ConnectivityEvent/reachabilityDidChange(_:)``.
    public func setReachable(_ value: Bool) {
        reachable = value
        continuation.yield(.reachabilityDidChange(value))
    }

    /// Force an activation state and emit the matching event.
    public func setActivationState(_ state: ConnectivityActivationState) {
        currentActivationState = state
        continuation.yield(.activationDidChange(state))
    }

    /// Reconfigure what ``send(_:)`` returns while reachable.
    public func setReplyProvider(_ provider: @escaping @Sendable (Data) -> Data) {
        replyProvider = provider
    }

    /// Replay an inbound interactive message on ``events``.
    public func simulateIncomingMessage(_ data: Data) {
        continuation.yield(.didReceiveMessage(data))
    }

    /// Replay an inbound guaranteed payload on ``events``.
    public func simulateIncomingUserInfo(_ data: Data) {
        continuation.yield(.didReceiveUserInfo(data))
    }

    /// Replay an inbound application context on ``events``.
    public func simulateIncomingContext(_ data: Data) {
        continuation.yield(.didReceiveContext(data))
    }

    /// Replay an inbound file transfer on ``events``.
    public func simulateIncomingFile(_ url: URL) {
        continuation.yield(.didReceiveFile(url))
    }
}
