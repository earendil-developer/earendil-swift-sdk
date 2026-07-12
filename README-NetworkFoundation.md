# NetworkFoundation

A **client-agnostic** Swift Package that provides a production-grade
networking foundation. Two layered abstractions — a *pure networking* layer
around `URLSession`, and a *REST layer* with generic `Codable` helpers — plus
first-class error handling and logging.

`NetworkFoundation` intentionally ships **no** feature-specific API clients
(no `UserAPI`, no `OrdersAPI`). Each client project builds its own concrete
API layer on top. That way the foundation stays reusable across every
freelance engagement, and each client owns its own domain layer.

- Language: Swift 6 (strict concurrency, `Sendable` everywhere)
- Distribution: Swift Package Manager
- Platforms: iOS 26+, macOS 26+, tvOS 26+, watchOS 26+, visionOS 26+
- Zero third-party dependencies

---

## Table of contents

1. [Installation](#installation)
2. [Architecture](#architecture)
3. [Quick start](#quick-start)
4. [Pure networking layer](#pure-networking-layer)
5. [REST layer](#rest-layer)
6. [Interceptors](#interceptors)
7. [Error handling](#error-handling)
8. [Logging](#logging)
9. [Testing](#testing)
10. [Project layout](#project-layout)

---

## Installation

Add the package to your app's `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/<you>/NetworkFoundation.git", from: "1.0.0")
]
```

Then, per target:

```swift
.target(
    name: "MyApp",
    dependencies: [
        .product(name: "NetworkFoundation", package: "NetworkFoundation")
    ]
)
```

Or in Xcode: *File → Add Package Dependencies…* → paste the repo URL.

---

## Architecture

```
┌────────────────────────────────────────────────────┐
│ Client app                                         │
│  ├─ UserAPI (your domain layer)                    │
│  └─ OrdersAPI                                      │
└──────────────┬─────────────────────────────────────┘
               │  Codable in / Codable out
┌──────────────▼─────────────────────────────────────┐
│ RESTClient                          (REST layer)   │
│   send<T: Decodable>(_ endpoint) async throws → T  │
│   get / post / put / patch / delete                │
└──────────────┬─────────────────────────────────────┘
               │  URLRequest / NetworkResponse
┌──────────────▼─────────────────────────────────────┐
│ NetworkClient                    (pure network)    │
│   URLSessionNetworkClient (default)                │
│   – interceptor chain                              │
│   – transient retry                                │
│   – logging                                        │
└──────────────┬─────────────────────────────────────┘
               │
       ┌───────▼───────┐
       │  URLSession   │
       └───────────────┘
```

The **pure layer** speaks HTTP: it takes a `URLRequest`, returns a
`NetworkResponse`. It knows nothing about JSON, Codable, or your domain
types. Substitute a mock ``NetworkClient`` and every REST call above becomes
deterministic in tests.

The **REST layer** speaks Codable: it turns an ``Endpoint`` into a request,
runs it through the pure layer, promotes non-`2xx` responses to ``APIError``,
and decodes the body into the caller's type.

---

## Quick start

```swift
import NetworkFoundation

struct User: Decodable, Sendable {
    let id: Int
    let name: String
    let email: String
}

struct CreateUserPayload: Encodable, Sendable {
    let name: String
    let email: String
}

let client = RESTClient(
    configuration: NetworkConfiguration(
        baseURL: URL(string: "https://api.acme.io")!,
        defaultHeaders: [
            "Accept": "application/json",
            "X-App-Version": "1.0.0"
        ],
        timeout: 30,
        maxTransientRetries: 2
    )
)

// GET
let me: User = try await client.get("/users/me")

// POST + Codable body
let created: User = try await client.post(
    "/users",
    body: CreateUserPayload(name: "Ada", email: "ada@acme.io")
)

// DELETE with no response body
_ = try await client.delete("/users/\(id)", as: EmptyResponse.self)
```

---

## Pure networking layer

The pure layer is a single protocol:

```swift
public protocol NetworkClient: Sendable {
    func send(_ request: URLRequest) async throws -> NetworkResponse
}
```

The default implementation, `URLSessionNetworkClient`, is an actor that:

- runs the interceptor chain in order for outgoing requests
- runs it in reverse order for responses (letting the innermost interceptor
  react first — e.g. token refresh on `401`)
- retries transient failures on idempotent verbs (`GET`, `PUT`, `DELETE`, …)
  up to ``NetworkConfiguration/maxTransientRetries`` times
- funnels every event through a ``NetworkLogger``

Use it directly when you need low-level control:

```swift
let network = URLSessionNetworkClient(
    configuration: NetworkConfiguration(baseURL: baseURL),
    interceptors: [BearerTokenInterceptor(tokenProvider: { … })]
)

var request = URLRequest(url: baseURL.appendingPathComponent("/ping"))
request.httpMethod = "GET"
let response = try await network.send(request)
print(response.statusCode, response.data)
```

---

## REST layer

`RESTClient` is the ergonomic entry point. It builds `URLRequest`s from
``Endpoint`` values and decodes responses into `Codable` types.

### Endpoint

```swift
public struct Endpoint: Sendable {
    var path: String                          // relative or absolute
    var method: HTTPMethod = .get
    var query: [URLQueryItem] = []
    var headers: [String: String] = [:]
    var body: RequestBody? = nil
    var timeout: TimeInterval? = nil
    var cachePolicy: URLRequest.CachePolicy? = nil
}
```

### Building a body

```swift
// JSON (Codable) — encoded up front so the value is Sendable
let body = try RequestBody.json(CreateUserPayload(name: "Ada", email: "…"))

// application/x-www-form-urlencoded
let form = try RequestBody.urlEncoded(["grant_type": "password", "username": "…"])

// Arbitrary payload with explicit Content-Type
let raw = RequestBody.data(pngData, contentType: "image/png")

// Plain text
let hello = RequestBody.text("Hello world")
```

### Verbs

```swift
public func get<Response: Decodable & Sendable>(_ path: String, ...) async throws -> Response
public func post<Body: Encodable & Sendable, Response: Decodable & Sendable>(_ path: String, body: Body, ...) async throws -> Response
public func post<Response: Decodable & Sendable>(_ path: String, ...) async throws -> Response        // body-less
public func put<Body, Response>(_ path: String, body: Body, ...) async throws -> Response
public func patch<Body, Response>(_ path: String, body: Body, ...) async throws -> Response
public func delete<Response: Decodable & Sendable>(_ path: String, ...) async throws -> Response
```

Full control — pass a hand-built `Endpoint`:

```swift
let endpoint = Endpoint(
    path: "/search",
    method: .get,
    query: [URLQueryItem(name: "q", value: "swift")],
    headers: ["X-Feature-Flag": "beta"]
)
let results: SearchResults = try await client.send(endpoint)
```

Need headers or an unusual body? Ask for the raw response:

```swift
let response: NetworkResponse = try await client.sendRaw(endpoint)
print(response.header("X-RateLimit-Remaining") ?? "?")
```

### JSON conventions

Default encoder/decoder use **snake_case ↔ camelCase** and **ISO-8601** dates.
Override at construction if your API disagrees:

```swift
let client = RESTClient(
    configuration: config,
    decoder: {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .useDefaultKeys
        d.dateDecodingStrategy = .secondsSince1970
        return d
    }(),
    encoder: JSONEncoder()      // your custom encoder
)
```

---

## Interceptors

`NetworkInterceptor` lets you observe and mutate traffic. Two hooks:

```swift
public protocol NetworkInterceptor: Sendable {
    func intercept(request: URLRequest) async throws -> URLRequest
    func intercept(response: NetworkResponse, for request: URLRequest) async throws -> InterceptorAction
}
```

Both have default no-op implementations, so implement only what you need.

### Bearer token

```swift
struct BearerTokenInterceptor: NetworkInterceptor {
    let tokenStore: TokenStore

    func intercept(request: URLRequest) async throws -> URLRequest {
        var request = request
        if let token = await tokenStore.accessToken {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        return request
    }
}
```

### Refresh on `401`

```swift
struct RefreshOn401Interceptor: NetworkInterceptor {
    let tokenStore: TokenStore

    func intercept(response: NetworkResponse, for request: URLRequest) async throws -> InterceptorAction {
        guard response.statusCode == 401 else { return .proceed }
        try await tokenStore.refresh()
        return .retry           // the client re-runs the whole chain
    }
}
```

The retry re-applies `intercept(request:)` on every interceptor, so a
freshly refreshed token flows into the retried request automatically.

Install interceptors at construction time:

```swift
let client = RESTClient(
    configuration: config,
    interceptors: [
        BearerTokenInterceptor(tokenStore: store),
        RefreshOn401Interceptor(tokenStore: store)
    ]
)
```

Or attach them at runtime to the pure client:

```swift
let network = URLSessionNetworkClient(configuration: config)
await network.addInterceptor(BearerTokenInterceptor(tokenStore: store))
```

---

## Error handling

Every failure surfaces as ``NetworkFoundationError``:

```swift
public enum NetworkFoundationError: Error, LocalizedError {
    case invalidRequest(reason: String)
    case transport(underlying: Error)
    case decoding(reason: String, path: String?)
    case invalidResponse(reason: String)
    case api(APIError)
    case cancelled
}
```

`APIError` carries everything you need to react to a server error, including
the raw body — decode it into your own typed error payload if the API
returns structured errors:

```swift
struct ServerErrorBody: Decodable {
    let code: String
    let message: String
}

do {
    let me: User = try await client.get("/users/me")
} catch let error as NetworkFoundationError {
    switch error {
    case .api(let apiError) where apiError.isUnauthorized:
        await session.logout()

    case .api(let apiError):
        if let body = try? apiError.decode(as: ServerErrorBody.self) {
            presentAlert("Server error [\(body.code)]: \(body.message)")
        } else {
            presentAlert("HTTP \(apiError.statusCode)")
        }

    case .transport:
        presentAlert("You're offline.")

    case .decoding(let reason, let path):
        assertionFailure("Bad payload at \(path ?? "?"): \(reason)")

    default:
        presentAlert(error.localizedDescription)
    }
}
```

Convenience accessors:

```swift
error.apiError?.isUnauthorized  // 401
error.apiError?.isForbidden     // 403
error.apiError?.isNotFound      // 404
error.statusCode                // Int?
```

---

## Logging

Every event flows through a ``NetworkLogger``. Implement the single required
method — the request/response/error helpers are provided by default.

```swift
public protocol NetworkLogger: Sendable {
    func log(_ level: LogLevel, message: String, metadata: [String: String])
    // + logRequest / logResponse / logError (defaulted)
}
```

Three implementations ship with the package:

| Logger | Purpose |
|--------|---------|
| ``OSNetworkLogger`` | Default — routes to `os.Logger`. Configurable subsystem, category and minimum level. |
| ``NoopNetworkLogger`` | Discards every message. Handy in tests. |
| *Your own* | Implement one line to route to Sentry, Datadog, print, … |

```swift
let logger = OSNetworkLogger(
    subsystem: "io.padam.myapp",
    category: "network",
    minimumLevel: .info
)

let client = RESTClient(configuration: config, logger: logger)
```

Sample output in Console.app:

```
→ GET https://api.acme.io/users/me — method=GET url=…
← 200 GET https://api.acme.io/users/me (183ms, 412 B) — bytes=412 duration_ms=183 method=GET status=200 url=…
```

---

## Testing

Substitute a mock ``NetworkClient`` — the REST layer is completely
deterministic on top of it:

```swift
struct StubNetworkClient: NetworkClient {
    let stub: NetworkResponse

    func send(_ request: URLRequest) async throws -> NetworkResponse { stub }
}

let stubData = try JSONEncoder().encode(User(id: 1, name: "Ada", email: "ada@acme.io"))
let network = StubNetworkClient(
    stub: NetworkResponse(data: stubData, statusCode: 200)
)

let client = RESTClient(
    configuration: NetworkConfiguration(baseURL: URL(string: "https://test")!),
    networkClient: network,
    logger: NoopNetworkLogger()
)

let me: User = try await client.get("/users/me")
#expect(me.name == "Ada")
```

For end-to-end HTTP testing, plug a `URLSession` configured with
`URLProtocol` stubs into `URLSessionNetworkClient`.

---

## Project layout

```
NetworkFoundation/
├── Package.swift
├── README.md
└── Sources/
    └── NetworkFoundation/
        ├── NetworkFoundation.swift
        ├── Core/
        │   ├── HTTPMethod.swift
        │   ├── HTTPStatusCode.swift
        │   ├── NetworkFoundationError.swift
        │   └── APIError.swift
        ├── Networking/
        │   ├── NetworkClient.swift
        │   ├── URLSessionNetworkClient.swift
        │   ├── NetworkConfiguration.swift
        │   ├── NetworkResponse.swift
        │   └── NetworkInterceptor.swift
        ├── REST/
        │   ├── RESTClient.swift
        │   ├── Endpoint.swift
        │   ├── RequestBody.swift
        │   └── EmptyResponse.swift
        └── Logging/
            ├── NetworkLogger.swift
            ├── OSNetworkLogger.swift
            └── LogLevel.swift
```
