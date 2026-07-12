import Foundation

/// Retry an async operation according to `policy`.
///
/// The operation is executed up to ``RetryPolicy/maxAttempts`` times. Any
/// error for which ``RetryPolicy/shouldRetry`` returns `false` is rethrown
/// immediately without further attempts — useful for aborting on
/// business-logic errors (401, validation, ...) while still retrying
/// transport failures.
///
/// The delay before each retry follows an exponential backoff with
/// optional jitter, capped by ``RetryPolicy/maxDelay``. `Task.sleep` is
/// used, so cooperative cancellation propagates naturally: cancelling the
/// caller aborts the wait *and* skips remaining attempts.
///
/// ```swift
/// let data = try await retry(policy: .exponential(maxAttempts: 5)) {
///     try await client.fetch(endpoint)
/// }
/// ```
public func retry<T>(
    policy: RetryPolicy = .default,
    operation: @Sendable () async throws -> T
) async throws -> T {
    var attempt = 1
    var delay = policy.initialDelay

    while true {
        do {
            return try await operation()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            let hasAttemptsLeft = attempt < policy.maxAttempts
            let isRetriable = policy.shouldRetry(error)
            guard hasAttemptsLeft, isRetriable else { throw error }

            let jittered = jitter(delay, factor: policy.jitter)
            try await Task.sleep(for: jittered)

            delay = nextDelay(current: delay, policy: policy)
            attempt += 1
        }
    }
}

// MARK: - Internal helpers

/// Apply symmetric jitter to a base duration.
///
/// A factor of `0.2` returns a duration uniformly picked in `[base * 0.8, base * 1.2]`.
/// Exposed at file scope so it can be unit-tested indirectly through the retry helper.
private func jitter(_ base: Duration, factor: Double) -> Duration {
    guard factor > 0 else { return base }
    let baseSeconds = seconds(base)
    let range = baseSeconds * factor
    let offset = Double.random(in: -range...range)
    let jittered = max(0, baseSeconds + offset)
    return .seconds(jittered)
}

/// Compute the next delay after a failed attempt, capped by ``RetryPolicy/maxDelay``.
private func nextDelay(current: Duration, policy: RetryPolicy) -> Duration {
    let currentSeconds = seconds(current)
    let candidateSeconds = currentSeconds * policy.backoffMultiplier
    let cappedSeconds = min(candidateSeconds, seconds(policy.maxDelay))
    return .seconds(cappedSeconds)
}

/// Convert a `Duration` to `Double` seconds — the underlying `components`
/// are fixed-point `(seconds: Int64, attoseconds: Int64)`.
private func seconds(_ duration: Duration) -> Double {
    let comps = duration.components
    return Double(comps.seconds) + Double(comps.attoseconds) * 1e-18
}
