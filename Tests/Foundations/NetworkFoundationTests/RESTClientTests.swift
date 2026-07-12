import Foundation
import Testing
@testable import NetworkFoundation

struct RESTClientTests {

    // MARK: - Fixtures

    struct User: Codable, Sendable, Equatable {
        let id: Int
        let name: String
        let emailAddress: String
    }

    struct CreatePayload: Codable, Sendable, Equatable {
        let name: String
        let emailAddress: String
    }

    struct ServerErrorBody: Codable, Sendable, Equatable {
        let code: String
        let message: String
    }

    private func makeClient(with stub: StubNetworkClient) -> RESTClient {
        RESTClient(
            configuration: NetworkConfiguration(
                baseURL: URL(string: "https://api.acme.io")!,
                defaultHeaders: ["X-App": "test"]
            ),
            networkClient: stub,
            logger: NoopNetworkLogger()
        )
    }

    private func makeJSON<T: Encodable>(_ value: T) throws -> Data {
        try RESTClient.defaultEncoder().encode(value)
    }

    // MARK: - Happy paths

    @Test
    func decodesGETResponse() async throws {
        let user = User(id: 1, name: "Ada", emailAddress: "ada@acme.io")
        let data = try makeJSON(user)
        let stub = StubNetworkClient(stubs: [
            .response(NetworkResponse(data: data, statusCode: 200))
        ])
        let client = makeClient(with: stub)

        let received: User = try await client.get("/users/1")
        #expect(received == user)

        let sent = await stub.handled[0].request
        #expect(sent.url?.absoluteString == "https://api.acme.io/users/1")
        #expect(sent.httpMethod == "GET")
        #expect(sent.value(forHTTPHeaderField: "X-App") == "test")
    }

    @Test
    func mergesQueryItems() async throws {
        let user = User(id: 2, name: "Grace", emailAddress: "g@acme.io")
        let stub = StubNetworkClient(stubs: [
            .response(NetworkResponse(data: try makeJSON(user), statusCode: 200))
        ])
        let client = makeClient(with: stub)

        let _: User = try await client.get(
            "/users",
            query: [URLQueryItem(name: "role", value: "admin")]
        )

        let handled = await stub.handled
        let url = try #require(handled.first?.request.url)
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        #expect(components.queryItems?.contains(URLQueryItem(name: "role", value: "admin")) == true)
    }

    @Test
    func encodesJSONBodyOnPOST() async throws {
        let user = User(id: 3, name: "Alan", emailAddress: "alan@acme.io")
        let payload = CreatePayload(name: "Alan", emailAddress: "alan@acme.io")
        let stub = StubNetworkClient(stubs: [
            .response(NetworkResponse(data: try makeJSON(user), statusCode: 201))
        ])
        let client = makeClient(with: stub)

        let created: User = try await client.post("/users", body: payload)
        #expect(created == user)

        let sent = await stub.handled[0].request
        #expect(sent.httpMethod == "POST")
        #expect(sent.value(forHTTPHeaderField: "Content-Type") == "application/json")

        // Body must have been snake_cased by the default encoder.
        let bodyString = String(data: sent.httpBody ?? Data(), encoding: .utf8) ?? ""
        #expect(bodyString.contains("email_address"))
    }

    @Test
    func perEndpointHeaderOverridesDefault() async throws {
        let user = User(id: 4, name: "Linus", emailAddress: "l@acme.io")
        let stub = StubNetworkClient(stubs: [
            .response(NetworkResponse(data: try makeJSON(user), statusCode: 200))
        ])
        let client = makeClient(with: stub)

        let endpoint = Endpoint(
            path: "/users/4",
            headers: ["X-App": "override"]
        )
        let _: User = try await client.send(endpoint)

        let sent = await stub.handled[0].request
        #expect(sent.value(forHTTPHeaderField: "X-App") == "override")
    }

    @Test
    func acceptsAbsolutePath() async throws {
        let user = User(id: 5, name: "Dan", emailAddress: "d@example.com")
        let stub = StubNetworkClient(stubs: [
            .response(NetworkResponse(data: try makeJSON(user), statusCode: 200))
        ])
        let client = makeClient(with: stub)

        let _: User = try await client.get("https://elsewhere.io/api/users/5")

        let sent = await stub.handled[0].request
        #expect(sent.url?.absoluteString == "https://elsewhere.io/api/users/5")
    }

    // MARK: - Error paths

    @Test
    func promotes4xxToAPIError() async throws {
        let body = ServerErrorBody(code: "user_not_found", message: "No such user.")
        let data = try makeJSON(body)
        let stub = StubNetworkClient(stubs: [
            .response(NetworkResponse(data: data, statusCode: 404))
        ])
        let client = makeClient(with: stub)

        do {
            let _: User = try await client.get("/users/999")
            Issue.record("Expected .api error")
        } catch let error as NetworkFoundationError {
            let apiError = try #require(error.apiError)
            #expect(apiError.statusCode == 404)
            #expect(apiError.isNotFound)
            let decoded = try apiError.decode(as: ServerErrorBody.self, decoder: RESTClient.defaultDecoder())
            #expect(decoded == body)
        }
    }

    @Test
    func extractsMessageFromCommonEnvelopes() async throws {
        let json = #"{"message":"something broke"}"#.data(using: .utf8)!
        let stub = StubNetworkClient(stubs: [
            .response(NetworkResponse(data: json, statusCode: 500))
        ])
        let client = makeClient(with: stub)

        do {
            let _: User = try await client.get("/oops")
            Issue.record("Expected .api error")
        } catch let error as NetworkFoundationError {
            #expect(error.apiError?.message == "something broke")
            #expect(error.apiError?.isServerError == true)
        }
    }

    @Test
    func surfacesDecodingErrors() async throws {
        let bad = #"{"not":"a user"}"#.data(using: .utf8)!
        let stub = StubNetworkClient(stubs: [
            .response(NetworkResponse(data: bad, statusCode: 200))
        ])
        let client = makeClient(with: stub)

        do {
            let _: User = try await client.get("/users/1")
            Issue.record("Expected .decoding error")
        } catch NetworkFoundationError.decoding {
            // ok
        }
    }

    // MARK: - EmptyResponse

    @Test
    func emptyResponseDecodesFromNoBody() async throws {
        let stub = StubNetworkClient(stubs: [
            .response(NetworkResponse(data: Data(), statusCode: 204))
        ])
        let client = makeClient(with: stub)

        let _: EmptyResponse = try await client.delete("/sessions/1", as: EmptyResponse.self)
    }
}
