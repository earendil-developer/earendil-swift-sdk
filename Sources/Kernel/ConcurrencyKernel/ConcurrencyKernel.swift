import Foundation

/// # ConcurrencyKernel
///
/// Small, dependency-free utilities that fill the gaps in Swift's stdlib
/// concurrency toolkit — the ones every app ends up hand-rolling and
/// getting wrong in subtle ways.
///
/// The library exposes three families:
/// - **Retry** — ``retry(policy:operation:)`` with configurable
///   ``RetryPolicy`` (attempts, backoff, jitter, per-error predicate).
/// - **Timeout** — ``withTimeout(_:operation:)`` races an operation
///   against a deadline, propagating cancellation to the operation.
/// - **Coalescing** — ``TaskCoalescer`` dedups concurrent async work
///   keyed by an identifier (e.g. one refresh call per token, not N).
public enum ConcurrencyKernel {
    public static let version = "1.0.0"
}
