import Foundation

/// Error thrown when an operation wrapped in ``withTimeout(_:operation:)``
/// exceeds its allotted duration.
public struct TimeoutError: Error, LocalizedError, Sendable, Equatable {

    public let duration: Duration

    public init(duration: Duration) {
        self.duration = duration
    }

    public var errorDescription: String? {
        "Operation timed out after \(duration)."
    }
}

/// Race an async operation against a deadline.
///
/// If `operation` completes first, its result is returned. If the deadline
/// expires first, ``TimeoutError`` is thrown and the operation task is
/// cancelled — well-behaved code that honours `Task.checkCancellation()`
/// will exit promptly.
///
/// ```swift
/// let data = try await withTimeout(.seconds(5)) {
///     try await client.fetch(endpoint)
/// }
/// ```
///
/// - Note: Swift's structured concurrency model means the timeout Task
///   and the operation Task are both cancelled once one side wins the
///   race — no runaway work continues in the background.
public func withTimeout<T: Sendable>(
    _ duration: Duration,
    operation: @Sendable @escaping () async throws -> T
) async throws -> T {
    try await withThrowingTaskGroup(of: T.self) { group in
        group.addTask {
            try await operation()
        }
        group.addTask {
            try await Task.sleep(for: duration)
            throw TimeoutError(duration: duration)
        }

        // Whichever task returns first wins. Cancelling the group
        // propagates cancellation to the still-running child.
        do {
            let winner = try await group.next()!
            group.cancelAll()
            return winner
        } catch {
            group.cancelAll()
            throw error
        }
    }
}
