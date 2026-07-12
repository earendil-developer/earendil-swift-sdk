import Foundation

/// The lowest-level abstraction in `NetworkFoundation` — takes a fully-formed
/// `URLRequest` in, produces a ``NetworkResponse`` out.
///
/// Everything above (`RESTClient`, `Endpoint`, generic Codable helpers) is
/// built on top of this single method. Substitute a mock implementation in
/// tests to observe the exact request that would have been sent.
///
/// ```swift
/// struct MockNetworkClient: NetworkClient {
///     let stub: NetworkResponse
///     func send(_ request: URLRequest) async throws -> NetworkResponse { stub }
/// }
/// ```
public protocol NetworkClient: Sendable {

    /// Send a fully-formed request and await the raw response. Throws a
    /// ``NetworkFoundationError`` for transport failures, invalid responses,
    /// and cancellations. HTTP-status-based failures are *not* thrown here —
    /// they surface at the REST layer.
    func send(_ request: URLRequest) async throws -> NetworkResponse
}
