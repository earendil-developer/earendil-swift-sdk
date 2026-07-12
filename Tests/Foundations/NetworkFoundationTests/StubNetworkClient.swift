import Foundation
@testable import NetworkFoundation

/// A deterministic ``NetworkClient`` used by tests.
///
/// Configure it with a queue of stubbed responses (or errors) and it will
/// hand them out in FIFO order while recording every request it sees.
actor StubNetworkClient: NetworkClient {

    struct Handled: Sendable {
        let request: URLRequest
    }

    enum Stub: @unchecked Sendable {
        case response(NetworkResponse)
        case failure(Error)
    }

    private var stubs: [Stub]
    private var _handled: [Handled] = []

    init(stubs: [Stub] = []) {
        self.stubs = stubs
    }

    func enqueue(_ stub: Stub) {
        stubs.append(stub)
    }

    nonisolated func send(_ request: URLRequest) async throws -> NetworkResponse {
        try await sendIsolated(request)
    }

    /// Snapshot of requests observed so far, for assertions.
    var handled: [Handled] { _handled }

    private func sendIsolated(_ request: URLRequest) throws -> NetworkResponse {
        _handled.append(Handled(request: request))
        guard !stubs.isEmpty else {
            throw NetworkFoundationError.invalidResponse(reason: "No stub configured for \(request.url?.absoluteString ?? "?")")
        }
        let stub = stubs.removeFirst()
        switch stub {
        case .response(let response): return response
        case .failure(let error): throw error
        }
    }
}
