import Foundation
import Testing
@testable import NetworkFoundation

struct InterceptorTests {

    struct Ping: Codable, Sendable { let pong: Bool }

    struct AddHeaderInterceptor: NetworkInterceptor {
        let name: String
        let value: String
        func intercept(request: URLRequest) async throws -> URLRequest {
            var request = request
            request.setValue(value, forHTTPHeaderField: name)
            return request
        }
    }

    actor Counter {
        private(set) var value: Int = 0
        func increment() { value += 1 }
    }

    struct RetryOnceOn401Interceptor: NetworkInterceptor {
        let counter: Counter
        func intercept(response: NetworkResponse, for request: URLRequest) async throws -> InterceptorAction {
            guard response.statusCode == 401 else { return .proceed }
            await counter.increment()
            return .retry
        }
    }

    @Test
    func adaptRequestAddsHeader() async throws {
        let data = try JSONEncoder().encode(Ping(pong: true))
        let stub = StubNetworkClient(stubs: [
            .response(NetworkResponse(data: data, statusCode: 200))
        ])
        let intercepted = InterceptingClient(
            downstream: stub,
            interceptor: AddHeaderInterceptor(name: "X-Trace", value: "42")
        )
        let client = RESTClient(
            configuration: NetworkConfiguration(baseURL: URL(string: "https://api")!),
            networkClient: intercepted,
            logger: NoopNetworkLogger()
        )

        let _: Ping = try await client.get("/ping")
        let sent = await stub.handled[0].request
        #expect(sent.value(forHTTPHeaderField: "X-Trace") == "42")
    }

    @Test
    func retryDirectiveReplaysRequest() async throws {
        let json = try JSONEncoder().encode(Ping(pong: true))
        let counter = Counter()

        let stub = StubNetworkClient(stubs: [
            .response(NetworkResponse(data: Data(), statusCode: 401)),
            .response(NetworkResponse(data: json, statusCode: 200))
        ])

        let intercepted = InterceptingClient(
            downstream: stub,
            interceptor: RetryOnceOn401Interceptor(counter: counter)
        )
        let client = RESTClient(
            configuration: NetworkConfiguration(baseURL: URL(string: "https://api")!),
            networkClient: intercepted,
            logger: NoopNetworkLogger()
        )

        let ping: Ping = try await client.get("/ping")
        #expect(ping.pong == true)
        let handled = await stub.handled
        #expect(handled.count == 2)
        await #expect(counter.value == 1)
    }
}

/// Test-only helper that mimics ``URLSessionNetworkClient``'s interceptor
/// pipeline without touching URLSession.
private final class InterceptingClient: NetworkClient, @unchecked Sendable {

    let downstream: any NetworkClient
    let interceptor: any NetworkInterceptor

    init(downstream: any NetworkClient, interceptor: any NetworkInterceptor) {
        self.downstream = downstream
        self.interceptor = interceptor
    }

    func send(_ request: URLRequest) async throws -> NetworkResponse {
        try await send(request, retried: false)
    }

    private func send(_ request: URLRequest, retried: Bool) async throws -> NetworkResponse {
        let adapted = try await interceptor.intercept(request: request)
        let response = try await downstream.send(adapted)
        let action = try await interceptor.intercept(response: response, for: adapted)
        if action == .retry, !retried {
            return try await send(request, retried: true)
        }
        return response
    }
}
