import Foundation
import ConcurrencyKernel
import LoggingKernel

#if canImport(WatchConnectivity)
import WatchConnectivity

/// A ``WatchConnector`` backed by the shared `WCSession`.
///
/// Wraps `WCSession.default` and bridges its background-thread
/// `WCSessionDelegate` callbacks into the async ``events`` stream — the same
/// delegate-to-async pattern `SystemPermissionsFoundation` uses for
/// `CLLocationManager`.
///
/// `WCSession` is a process-wide singleton, so create **one** connector and
/// share it. Call ``activate()`` once, early (e.g. at launch).
///
/// - Important: Some paths (`transferFile`, complication updates) are **not**
///   delivered in the Simulator — always verify on paired devices.
public final class SystemWatchConnector: WatchConnector, @unchecked Sendable {

    /// Dictionary key the connector uses to box its `Data` payload inside the
    /// `[String: Any]` dictionaries `WCSession`'s user-info / context APIs
    /// require.
    fileprivate static let payloadKey = "com.earendil.connectivity.payload"

    /// Deadline applied to interactive ``send(_:)`` calls. `WCSession` has its
    /// own (long, uncontrolled) reply timeout; this bounds it to something an
    /// app can reason about. Enforced via `ConcurrencyKernel`'s
    /// ``withTimeout(_:operation:)``.
    private static let replyTimeout: Duration = .seconds(30)

    public nonisolated let events: AsyncStream<ConnectivityEvent>
    private let session: WCSession
    private let delegate: Delegate
    private let logger: Logger

    public init(logger: Logger = Logger(label: "ConnectivityFoundation")) {
        let (stream, continuation) = AsyncStream<ConnectivityEvent>.makeStream()
        self.events = stream
        self.session = WCSession.default
        self.logger = logger
        self.delegate = Delegate(continuation: continuation, logger: logger)
    }

    // MARK: - WatchConnector

    public func activate() async {
        guard WCSession.isSupported() else { return }
        session.delegate = delegate
        session.activate()
    }

    public func activationState() async -> ConnectivityActivationState {
        guard WCSession.isSupported() else { return .notActivated }
        return Self.map(session.activationState)
    }

    public func isReachable() async -> Bool {
        WCSession.isSupported() && session.isReachable
    }

    public func send(_ message: Data) async throws -> Data {
        try ensureActivated()
        guard session.isReachable else { throw ConnectivityError.notReachable }
        do {
            return try await withTimeout(Self.replyTimeout) { [self] in
                try await deliver(message)
            }
        } catch is TimeoutError {
            logger.warning(
                "send timed out awaiting watch reply",
                metadata: ["timeout": "\(Self.replyTimeout)", "bytes": "\(message.count)"]
            )
            throw ConnectivityError.timedOut
        }
    }

    /// The bare `WCSession` reply round-trip, made cancellation-cooperative so
    /// ``withTimeout(_:operation:)`` can actually bound it. `sendMessageData`
    /// exposes no cancel API, so on cancellation we resume the continuation
    /// ourselves via ``ReplyBox`` — otherwise the timeout's task group would
    /// stall awaiting a reply that hasn't arrived.
    private func deliver(_ message: Data) async throws -> Data {
        let box = ReplyBox()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                box.attach(continuation)
                session.sendMessageData(
                    message,
                    replyHandler: { reply in box.resume(with: .success(reply)) },
                    errorHandler: { error in
                        box.resume(with: .failure(
                            ConnectivityError.transferFailed(error.localizedDescription)
                        ))
                    }
                )
            }
        } onCancel: {
            box.resume(with: .failure(CancellationError()))
        }
    }

    public func enqueue(_ userInfo: Data) async throws {
        try ensureActivated()
        session.transferUserInfo([Self.payloadKey: userInfo])
    }

    public func updateContext(_ context: Data) async throws {
        try ensureActivated()
        do {
            try session.updateApplicationContext([Self.payloadKey: context])
        } catch {
            throw ConnectivityError.transferFailed(error.localizedDescription)
        }
    }

    public func transferFile(_ fileURL: URL, metadata: Data?) async throws {
        try ensureActivated()
        let boxed = metadata.map { [Self.payloadKey: $0] }
        session.transferFile(fileURL, metadata: boxed)
    }

    // MARK: - Helpers

    private func ensureActivated() throws {
        guard WCSession.isSupported() else { throw ConnectivityError.unsupported }
        guard session.activationState == .activated else { throw ConnectivityError.notActivated }
    }

    fileprivate static func map(_ state: WCSessionActivationState) -> ConnectivityActivationState {
        switch state {
        case .notActivated: .notActivated
        case .inactive:     .inactive
        case .activated:    .activated
        @unknown default:   .notActivated
        }
    }
}

// MARK: - Delegate bridge

/// Funnels `WCSessionDelegate`'s background-thread callbacks into the
/// connector's ``ConnectivityEvent`` stream. Payloads boxed under
/// ``SystemWatchConnector/payloadKey`` are unboxed back to `Data`; anything
/// else is ignored.
private final class Delegate: NSObject, WCSessionDelegate, @unchecked Sendable {

    private let continuation: AsyncStream<ConnectivityEvent>.Continuation
    private let logger: Logger

    init(continuation: AsyncStream<ConnectivityEvent>.Continuation, logger: Logger) {
        self.continuation = continuation
        self.logger = logger
        super.init()
    }

    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        if let error {
            logger.warning(
                "WCSession activation completed with error",
                metadata: ["error": error.localizedDescription]
            )
        }
        continuation.yield(.activationDidChange(SystemWatchConnector.map(activationState)))
    }

    #if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) {
        continuation.yield(.activationDidChange(.inactive))
    }

    func sessionDidDeactivate(_ session: WCSession) {
        continuation.yield(.activationDidChange(.notActivated))
        // Reactivate to finish switching to the newly-selected Apple Watch.
        session.activate()
    }
    #endif

    func sessionReachabilityDidChange(_ session: WCSession) {
        continuation.yield(.reachabilityDidChange(session.isReachable))
    }

    func session(_ session: WCSession, didReceiveMessageData messageData: Data) {
        continuation.yield(.didReceiveMessage(messageData))
    }

    func session(
        _ session: WCSession,
        didReceiveMessageData messageData: Data,
        replyHandler: @escaping (Data) -> Void
    ) {
        continuation.yield(.didReceiveMessage(messageData))
        // Scaffold: acknowledge immediately. Wire real request/response
        // handling here once the command vocabulary is defined.
        replyHandler(Data())
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        if let data = userInfo[SystemWatchConnector.payloadKey] as? Data {
            continuation.yield(.didReceiveUserInfo(data))
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        if let data = applicationContext[SystemWatchConnector.payloadKey] as? Data {
            continuation.yield(.didReceiveContext(data))
        }
    }

    func session(_ session: WCSession, didReceive file: WCSessionFile) {
        // The system deletes `file.fileURL` when this method returns, so move
        // it synchronously into a location this process owns.
        let fileManager = FileManager.default
        let destination = fileManager.temporaryDirectory
            .appendingPathComponent(file.fileURL.lastPathComponent)
        try? fileManager.removeItem(at: destination)
        do {
            try fileManager.moveItem(at: file.fileURL, to: destination)
            continuation.yield(.didReceiveFile(destination))
        } catch {
            // Nothing safe to hand back — drop it rather than vend a dead URL.
            logger.error(
                "received watch file but failed to move it out of the system's temp location; dropping it",
                metadata: ["error": error.localizedDescription, "file": file.fileURL.lastPathComponent]
            )
        }
    }
}

// MARK: - Single-resume reply guard

/// Guarantees a `CheckedContinuation` is resumed exactly once across the two
/// racing sources in ``SystemWatchConnector/deliver(_:)``: `WCSession`'s
/// reply/error handlers and the task's cancellation handler. Also tolerates a
/// resume that lands **before** the continuation is attached (cancellation can
/// fire the instant the operation starts).
private final class ReplyBox: @unchecked Sendable {

    private let lock = NSLock()
    private var continuation: CheckedContinuation<Data, Error>?
    private var pendingResult: Result<Data, Error>?
    private var finished = false

    /// Wire up the continuation, or resume it immediately if a result already
    /// arrived (e.g. the task was cancelled before `sendMessageData` returned).
    func attach(_ continuation: CheckedContinuation<Data, Error>) {
        lock.lock()
        if let pending = pendingResult {
            lock.unlock()
            continuation.resume(with: pending)
            return
        }
        self.continuation = continuation
        lock.unlock()
    }

    /// Resume with the first result to arrive; later calls are ignored.
    func resume(with result: Result<Data, Error>) {
        lock.lock()
        guard !finished else { lock.unlock(); return }
        finished = true
        if let continuation {
            self.continuation = nil
            lock.unlock()
            continuation.resume(with: result)
        } else {
            pendingResult = result
            lock.unlock()
        }
    }
}

#endif
