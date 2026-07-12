import Foundation
import Testing
import NetworkFoundation
@testable import AuthFoundation

struct CredentialTests {

    private func makeRequest(url: String = "https://api.acme.io/me") -> URLRequest {
        URLRequest(url: URL(string: url)!)
    }

    @Test
    func bearerSetsAuthorization() {
        let request = Credential.bearer("abc123").apply(to: makeRequest())
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer abc123")
    }

    @Test
    func tokenSetsAuthorization() {
        let request = Credential.token("xyz").apply(to: makeRequest())
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Token xyz")
    }

    @Test
    func basicEncodesUsernameAndPassword() {
        let request = Credential.basic(username: "aladdin", password: "opensesame").apply(to: makeRequest())
        // base64("aladdin:opensesame") == "YWxhZGRpbjpvcGVuc2VzYW1l"
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Basic YWxhZGRpbjpvcGVuc2VzYW1l")
    }

    @Test
    func customSchemeIsRespected() {
        let request = Credential.custom(scheme: "SSWS", token: "okta-token").apply(to: makeRequest())
        #expect(request.value(forHTTPHeaderField: "Authorization") == "SSWS okta-token")
    }

    @Test
    func apiKeyHeaderUsesCustomField() {
        let request = Credential.apiKeyHeader(field: "X-API-Key", value: "sekret").apply(to: makeRequest())
        #expect(request.value(forHTTPHeaderField: "X-API-Key") == "sekret")
        #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
    }

    @Test
    func apiKeyQueryAppendsToURL() {
        let request = Credential.apiKeyQuery(name: "key", value: "sekret").apply(to: makeRequest())
        let url = try? #require(request.url)
        #expect(url?.absoluteString.contains("key=sekret") == true)
    }

    @Test
    func apiKeyQueryPreservesExistingQuery() {
        let request = Credential.apiKeyQuery(name: "key", value: "sekret").apply(
            to: makeRequest(url: "https://api.acme.io/search?q=swift")
        )
        let url = try? #require(request.url)
        let string = url?.absoluteString ?? ""
        #expect(string.contains("q=swift"))
        #expect(string.contains("key=sekret"))
    }
}

struct InMemoryTokenStoreTests {

    @Test
    func returnsInitialCredential() async {
        let store = InMemoryTokenStore(initial: .bearer("start"))
        let credential = await store.currentCredential()
        #expect(credential == .bearer("start"))
    }

    @Test
    func setCredentialUpdatesStore() async {
        let store = InMemoryTokenStore(initial: .bearer("start"))
        await store.setCredential(.bearer("updated"))
        #expect(await store.currentCredential() == .bearer("updated"))
    }

    @Test
    func refreshWithoutRefresherReturnsNil() async throws {
        let store = InMemoryTokenStore(initial: .bearer("stale"))
        let refreshed = try await store.refreshCredential()
        #expect(refreshed == nil)
    }

    @Test
    func refreshInvokesClosureAndCachesResult() async throws {
        let store = InMemoryTokenStore(
            initial: .bearer("stale"),
            refresher: { current in
                #expect(current == .bearer("stale"))
                return .bearer("fresh")
            }
        )
        let refreshed = try await store.refreshCredential()
        #expect(refreshed == .bearer("fresh"))
        let currentAfter = await store.currentCredential()
        #expect(currentAfter == .bearer("fresh"))
    }

    @Test
    func concurrentRefreshCoalesces() async throws {
        let counter = Counter()
        let store = InMemoryTokenStore(
            initial: .bearer("stale"),
            refresher: { _ in
                await counter.increment()
                try await Task.sleep(nanoseconds: 20_000_000) // 20ms
                return .bearer("fresh")
            }
        )

        async let a = store.refreshCredential()
        async let b = store.refreshCredential()
        async let c = store.refreshCredential()

        let results = try await [a, b, c]
        #expect(results.allSatisfy { $0 == .bearer("fresh") })

        // Only one actual refresher invocation despite 3 callers.
        let calls = await counter.value
        #expect(calls == 1)
    }

    actor Counter {
        private(set) var value: Int = 0
        func increment() { value += 1 }
    }
}

struct AuthenticatingInterceptorTests {

    @Test
    func applyCurrentCredentialOnRequest() async throws {
        let store = InMemoryTokenStore(initial: .bearer("tok"))
        let interceptor = AuthenticatingInterceptor(tokenStore: store)
        var request = URLRequest(url: URL(string: "https://api.acme.io/me")!)
        request.httpMethod = "GET"

        let adapted = try await interceptor.intercept(request: request)
        #expect(adapted.value(forHTTPHeaderField: "Authorization") == "Bearer tok")
    }

    @Test
    func noCredentialLeavesRequestUnchanged() async throws {
        let store = InMemoryTokenStore(initial: nil)
        let interceptor = AuthenticatingInterceptor(tokenStore: store)
        let request = URLRequest(url: URL(string: "https://api.acme.io/me")!)

        let adapted = try await interceptor.intercept(request: request)
        #expect(adapted.value(forHTTPHeaderField: "Authorization") == nil)
    }

    @Test
    func triggersRetryOn401WhenRefreshSucceeds() async throws {
        let store = InMemoryTokenStore(
            initial: .bearer("expired"),
            refresher: { _ in .bearer("fresh") }
        )
        let interceptor = AuthenticatingInterceptor(tokenStore: store)
        let response = NetworkResponse(data: Data(), statusCode: 401)
        let request = URLRequest(url: URL(string: "https://api.acme.io/me")!)

        let action = try await interceptor.intercept(response: response, for: request)
        #expect(action == .retry)
    }

    @Test
    func proceedsOn401WhenRefresherReturnsNil() async throws {
        let store = InMemoryTokenStore(
            initial: .bearer("expired"),
            refresher: { _ in nil }
        )
        let interceptor = AuthenticatingInterceptor(tokenStore: store)
        let response = NetworkResponse(data: Data(), statusCode: 401)
        let request = URLRequest(url: URL(string: "https://api.acme.io/me")!)

        let action = try await interceptor.intercept(response: response, for: request)
        #expect(action == .proceed)
    }

    @Test
    func proceedsOnNon401() async throws {
        let store = InMemoryTokenStore(initial: .bearer("tok"))
        let interceptor = AuthenticatingInterceptor(tokenStore: store)
        let response = NetworkResponse(data: Data(), statusCode: 500)
        let request = URLRequest(url: URL(string: "https://api.acme.io/me")!)

        let action = try await interceptor.intercept(response: response, for: request)
        #expect(action == .proceed)
    }

    @Test
    func refreshDisabledSkipsRefresh() async throws {
        let store = InMemoryTokenStore(
            initial: .bearer("expired"),
            refresher: { _ in .bearer("fresh") }
        )
        let interceptor = AuthenticatingInterceptor(
            tokenStore: store,
            attemptRefreshOnUnauthorized: false
        )
        let response = NetworkResponse(data: Data(), statusCode: 401)
        let request = URLRequest(url: URL(string: "https://api.acme.io/me")!)

        let action = try await interceptor.intercept(response: response, for: request)
        #expect(action == .proceed)
    }
}
