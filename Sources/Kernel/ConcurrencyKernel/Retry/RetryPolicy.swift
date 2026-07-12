import Foundation

/// How ``retry(policy:operation:)`` should behave when an operation fails.
///
/// Every knob has a sensible default so the common case (`retry(operation:)`)
/// covers "try three times with exponential backoff and light jitter".
/// The `shouldRetry` predicate lets callers opt out per error type — a
/// 4xx response is rarely worth retrying, unlike a transport error.
public struct RetryPolicy: Sendable {

    /// The maximum number of attempts, including the first. `1` disables retrying.
    public let maxAttempts: Int

    /// Delay before the *second* attempt. Subsequent delays grow by
    /// ``backoffMultiplier``, capped by ``maxDelay``.
    public let initialDelay: Duration

    /// Factor applied to the delay after each failed attempt.
    /// `1.0` = constant, `2.0` = classic exponential.
    public let backoffMultiplier: Double

    /// Ceiling on the delay between attempts, regardless of backoff.
    public let maxDelay: Duration

    /// Random fraction added/subtracted to each delay (0…1). `0.2` means
    /// each delay lands in `[base * 0.8, base * 1.2]` — spreads out
    /// simultaneous retries from many clients ("thundering herd").
    public let jitter: Double

    /// Predicate deciding whether a given error is worth retrying.
    /// Default: retry any error.
    public let shouldRetry: @Sendable (any Error) -> Bool

    public init(
        maxAttempts: Int = 3,
        initialDelay: Duration = .milliseconds(200),
        backoffMultiplier: Double = 2.0,
        maxDelay: Duration = .seconds(10),
        jitter: Double = 0.2,
        shouldRetry: @escaping @Sendable (any Error) -> Bool = { _ in true }
    ) {
        precondition(maxAttempts >= 1, "maxAttempts must be >= 1")
        precondition(backoffMultiplier >= 1.0, "backoffMultiplier must be >= 1.0")
        precondition(0.0...1.0 ~= jitter, "jitter must be in 0.0...1.0")
        self.maxAttempts = maxAttempts
        self.initialDelay = initialDelay
        self.backoffMultiplier = backoffMultiplier
        self.maxDelay = maxDelay
        self.jitter = jitter
        self.shouldRetry = shouldRetry
    }

    // MARK: - Presets

    /// Three attempts, exponential backoff, light jitter — a safe default
    /// for network calls to well-behaved backends.
    public static let `default` = RetryPolicy()

    /// Attempts with **no** delay between them — for cheap in-process
    /// operations that fail transiently (rare).
    public static func immediate(maxAttempts: Int) -> RetryPolicy {
        RetryPolicy(
            maxAttempts: maxAttempts,
            initialDelay: .zero,
            backoffMultiplier: 1.0,
            maxDelay: .zero,
            jitter: 0
        )
    }

    /// Custom exponential preset.
    public static func exponential(
        maxAttempts: Int = 3,
        initialDelay: Duration = .milliseconds(200),
        maxDelay: Duration = .seconds(10)
    ) -> RetryPolicy {
        RetryPolicy(
            maxAttempts: maxAttempts,
            initialDelay: initialDelay,
            backoffMultiplier: 2.0,
            maxDelay: maxDelay,
            jitter: 0.2
        )
    }
}
