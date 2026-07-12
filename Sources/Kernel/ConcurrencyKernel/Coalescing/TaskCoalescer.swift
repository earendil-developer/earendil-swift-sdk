import Foundation

/// Deduplicates concurrent async work keyed by an identifier.
///
/// Consider N callers hitting a `refreshToken()` path at the same moment
/// — the naive implementation fires N refresh requests. A `TaskCoalescer`
/// ensures that only the *first* caller's work actually runs; all
/// subsequent callers arriving while it is in flight await the same
/// `Task`. When it resolves, everyone gets the same value (or the same
/// error).
///
/// This is a **coalescer**, not a cache: once the in-flight task resolves,
/// its entry is removed. The next call for the same key re-executes the
/// operation. Layer a real cache on top if you also want result memoisation.
///
/// ```swift
/// let coalescer = TaskCoalescer<String, Credential>()
/// // N concurrent callers, one network request
/// let credential = try await coalescer.value(for: "refresh") {
///     try await tokenService.refresh()
/// }
/// ```
public actor TaskCoalescer<Key: Hashable & Sendable, Value: Sendable> {

    private var inFlight: [Key: Task<Value, any Error>] = [:]

    public init() {}

    /// Return the value for `key`, running `operation` at most once even
    /// under concurrent callers.
    ///
    /// - Throws: Whatever `operation` throws — propagated to *every*
    ///   concurrent caller that awaited the same in-flight task.
    public func value(
        for key: Key,
        operation: @Sendable @escaping () async throws -> Value
    ) async throws -> Value {
        if let existing = inFlight[key] {
            return try await existing.value
        }

        let task = Task { try await operation() }
        inFlight[key] = task

        defer { inFlight[key] = nil }
        return try await task.value
    }

    /// Cancel and drop the in-flight task for `key`, if any. Concurrent
    /// callers awaiting it will observe `CancellationError`.
    public func cancel(_ key: Key) {
        inFlight[key]?.cancel()
        inFlight[key] = nil
    }

    /// Cancel every in-flight task.
    public func cancelAll() {
        for task in inFlight.values {
            task.cancel()
        }
        inFlight.removeAll()
    }

    /// Number of currently in-flight coalesced tasks.
    public var inFlightCount: Int { inFlight.count }
}
