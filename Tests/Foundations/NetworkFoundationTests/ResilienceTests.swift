import Foundation
import Testing
import ConcurrencyKernel
@testable import NetworkFoundation

@Suite("Resilience — retry & timeout wiring")
struct ResilienceTests {

    private struct Payload: Codable, Sendable, Equatable {
        let id: Int
    }

    private let baseURL = URL(string: "https://api.example.com")!

    private func successResponse(_ payload: Payload) throws -> NetworkResponse {
        let data = try JSONEncoder().encode(payload)
        return NetworkResponse(data: data, statusCode: 200, headers: [:], url: baseURL)
    }

    private func errorResponse(status: Int) -> NetworkResponse {
        NetworkResponse(data: Data(), statusCode: status, headers: [:], url: baseURL)
    }

    // MARK: - 5xx retry

    @Test("client retries transient 5xx and returns the eventual success")
    func retries5xx() async throws {
        let stub = StubNetworkClient(stubs: [
            .response(errorResponse(status: 503)),
            .response(errorResponse(status: 503)),
            .response(try successResponse(Payload(id: 7)))
        ])

        let client = RESTClient(
            configuration: NetworkConfiguration(baseURL: baseURL),
            networkClient: stub,
            resilience: Resilience(retryPolicy: .networkDefault(
                maxAttempts: 3,
                initialDelay: .milliseconds(1),   // keep tests fast
                maxDelay: .milliseconds(5)
            ))
        )

        let result: Payload = try await client.get("/id")
        #expect(result == Payload(id: 7))
        #expect(await stub.handled.count == 3)
    }

    // MARK: - 4xx no retry

    @Test("client does NOT retry 4xx responses")
    func doesNotRetry4xx() async throws {
        let stub = StubNetworkClient(stubs: [
            .response(errorResponse(status: 404))
        ])

        let client = RESTClient(
            configuration: NetworkConfiguration(baseURL: baseURL),
            networkClient: stub,
            resilience: Resilience(retryPolicy: .networkDefault(
                maxAttempts: 3,
                initialDelay: .milliseconds(1),
                maxDelay: .milliseconds(5)
            ))
        )

        do {
            let _: Payload = try await client.get("/missing")
            Issue.record("expected the call to throw")
        } catch {
            // Expected — 4xx surfaces immediately.
        }

        #expect(await stub.handled.count == 1)
    }

    // MARK: - Transport retry

    @Test("client retries transport failures then succeeds")
    func retriesTransport() async throws {
        struct BoomError: Error {}

        let stub = StubNetworkClient(stubs: [
            .failure(NetworkFoundationError.transport(underlying: BoomError())),
            .response(try successResponse(Payload(id: 42)))
        ])

        let client = RESTClient(
            configuration: NetworkConfiguration(baseURL: baseURL),
            networkClient: stub,
            resilience: Resilience(retryPolicy: .networkDefault(
                maxAttempts: 3,
                initialDelay: .milliseconds(1),
                maxDelay: .milliseconds(5)
            ))
        )

        let result: Payload = try await client.get("/id")
        #expect(result == Payload(id: 42))
        #expect(await stub.handled.count == 2)
    }

    // MARK: - Zero-overhead default

    @Test("Resilience.none is a passthrough (one attempt, no wrapping)")
    func noneIsPassthrough() async throws {
        let stub = StubNetworkClient(stubs: [
            .response(try successResponse(Payload(id: 1)))
        ])

        let client = RESTClient(
            configuration: NetworkConfiguration(baseURL: baseURL),
            networkClient: stub
            // resilience defaults to .none
        )

        let result: Payload = try await client.get("/x")
        #expect(result == Payload(id: 1))
        #expect(await stub.handled.count == 1)
    }
}
