import Foundation
import ConcurrencyKernel

/// A typed REST client built on top of a raw ``NetworkClient``.
///
/// `RESTClient` exposes ergonomic generic methods over `Codable` values. It:
/// - Builds a `URLRequest` from an ``Endpoint`` and the client's
///   ``NetworkConfiguration``
/// - Delegates transport to a ``NetworkClient``
/// - Translates non-`2xx` responses into ``APIError``
/// - Decodes the body into the caller-provided `Decodable`
///
/// ```swift
/// let config = NetworkConfiguration(baseURL: URL(string: "https://api.acme.io")!)
/// let client = RESTClient(configuration: config)
///
/// struct User: Decodable, Sendable { let id: Int; let name: String }
///
/// let me: User = try await client.get("/users/me")
/// let created: User = try await client.post("/users", body: NewUser(name: "Ada"))
/// ```
public actor RESTClient {

    /// The active configuration.
    public let configuration: NetworkConfiguration

    /// The transport used to send every request. Exposed at package
    /// visibility so the download / upload extensions can check for
    /// ``StreamingNetworkClient`` / ``UploadingNetworkClient`` conformance.
    let networkClient: any NetworkClient
    let decoder: JSONDecoder
    let encoder: JSONEncoder
    let logger: NetworkLogger
    let resilience: Resilience

    /// Create a REST client backed by a ``URLSessionNetworkClient`` under the
    /// hood.
    ///
    /// - Parameter resilience: Opt-in retry + timeout wrapper applied to
    ///   every request. Defaults to ``Resilience/none`` for zero overhead —
    ///   pass ``Resilience`` with a ``RetryPolicy/networkDefault(maxAttempts:initialDelay:maxDelay:)``
    ///   to enable automatic retries on transport and `5xx` failures.
    public init(
        configuration: NetworkConfiguration,
        session: URLSession = .shared,
        decoder: JSONDecoder = RESTClient.defaultDecoder(),
        encoder: JSONEncoder = RESTClient.defaultEncoder(),
        interceptors: [any NetworkInterceptor] = [],
        logger: NetworkLogger = OSNetworkLogger(),
        resilience: Resilience = .none
    ) {
        self.configuration = configuration
        self.networkClient = URLSessionNetworkClient(
            configuration: configuration,
            session: session,
            interceptors: interceptors,
            logger: logger
        )
        self.decoder = decoder
        self.encoder = encoder
        self.logger = logger
        self.resilience = resilience
    }

    /// Create a REST client that delegates transport to a custom
    /// ``NetworkClient`` — useful for tests, or to stack multiple layers.
    public init(
        configuration: NetworkConfiguration,
        networkClient: any NetworkClient,
        decoder: JSONDecoder = RESTClient.defaultDecoder(),
        encoder: JSONEncoder = RESTClient.defaultEncoder(),
        logger: NetworkLogger = OSNetworkLogger(),
        resilience: Resilience = .none
    ) {
        self.configuration = configuration
        self.networkClient = networkClient
        self.decoder = decoder
        self.encoder = encoder
        self.logger = logger
        self.resilience = resilience
    }

    // MARK: - Core send

    /// Send an endpoint and decode the response into `Response`.
    ///
    /// - Throws: ``NetworkFoundationError`` for any failure — transport,
    ///   invalid request, non-`2xx` status (`.api`), or decoding.
    @discardableResult
    public func send<Response: Decodable & Sendable>(
        _ endpoint: Endpoint,
        as type: Response.Type = Response.self
    ) async throws -> Response {
        let response = try await sendRaw(endpoint)
        return try decode(Response.self, from: response)
    }

    /// Send an endpoint and return the raw ``NetworkResponse`` — useful when
    /// you need headers or an unusual payload type. Still throws on non-`2xx`.
    ///
    /// Applies the configured ``Resilience`` transparently: transport /
    /// `5xx` failures may retry, and each attempt is capped by the
    /// resilience timeout when set.
    @discardableResult
    public func sendRaw(_ endpoint: Endpoint) async throws -> NetworkResponse {
        // Capture the isolated actor into a Sendable reference so the
        // Sendable closure below can hop back to us on every attempt.
        let this = self
        let attemptOperation: @Sendable () async throws -> NetworkResponse = {
            try await this.sendRawOnce(endpoint)
        }

        let withTimeoutIfNeeded: @Sendable () async throws -> NetworkResponse
        if let timeout = resilience.timeout {
            withTimeoutIfNeeded = {
                try await withTimeout(timeout, operation: attemptOperation)
            }
        } else {
            withTimeoutIfNeeded = attemptOperation
        }

        if let policy = resilience.retryPolicy {
            return try await retry(policy: policy, operation: withTimeoutIfNeeded)
        } else {
            return try await withTimeoutIfNeeded()
        }
    }

    /// The bare per-attempt request — used by ``sendRaw(_:)`` inside the
    /// resilience wrapper. Kept internal so it stays outside the retry loop.
    private func sendRawOnce(_ endpoint: Endpoint) async throws -> NetworkResponse {
        let request = try buildRequest(from: endpoint)
        let response = try await networkClient.send(request)

        if !response.isSuccess {
            let apiError = APIError(
                statusCode: response.statusCode,
                message: extractMessage(from: response.data),
                data: response.data,
                headers: response.headers,
                requestURL: request.url
            )
            logger.log(.warning, message: "API error \(response.statusCode) for \(request.url?.absoluteString ?? "?")", metadata: [:])
            throw NetworkFoundationError.api(apiError)
        }
        return response
    }

    // MARK: - Ergonomic verbs

    /// Perform a `GET` request.
    @discardableResult
    public func get<Response: Decodable & Sendable>(
        _ path: String,
        query: [URLQueryItem] = [],
        headers: [String: String] = [:],
        as type: Response.Type = Response.self
    ) async throws -> Response {
        try await send(
            Endpoint(path: path, method: .get, query: query, headers: headers),
            as: type
        )
    }

    /// Perform a `POST` request with an `Encodable` JSON body.
    @discardableResult
    public func post<Body: Encodable & Sendable, Response: Decodable & Sendable>(
        _ path: String,
        body: Body,
        query: [URLQueryItem] = [],
        headers: [String: String] = [:],
        as type: Response.Type = Response.self
    ) async throws -> Response {
        try await send(
            Endpoint(
                path: path,
                method: .post,
                query: query,
                headers: headers,
                body: try .json(body, encoder: encoder)
            ),
            as: type
        )
    }

    /// Perform a `POST` request with no body.
    @discardableResult
    public func post<Response: Decodable & Sendable>(
        _ path: String,
        query: [URLQueryItem] = [],
        headers: [String: String] = [:],
        as type: Response.Type = Response.self
    ) async throws -> Response {
        try await send(
            Endpoint(path: path, method: .post, query: query, headers: headers),
            as: type
        )
    }

    /// Perform a `PUT` request with an `Encodable` JSON body.
    @discardableResult
    public func put<Body: Encodable & Sendable, Response: Decodable & Sendable>(
        _ path: String,
        body: Body,
        query: [URLQueryItem] = [],
        headers: [String: String] = [:],
        as type: Response.Type = Response.self
    ) async throws -> Response {
        try await send(
            Endpoint(
                path: path,
                method: .put,
                query: query,
                headers: headers,
                body: try .json(body, encoder: encoder)
            ),
            as: type
        )
    }

    /// Perform a `PATCH` request with an `Encodable` JSON body.
    @discardableResult
    public func patch<Body: Encodable & Sendable, Response: Decodable & Sendable>(
        _ path: String,
        body: Body,
        query: [URLQueryItem] = [],
        headers: [String: String] = [:],
        as type: Response.Type = Response.self
    ) async throws -> Response {
        try await send(
            Endpoint(
                path: path,
                method: .patch,
                query: query,
                headers: headers,
                body: try .json(body, encoder: encoder)
            ),
            as: type
        )
    }

    /// Perform a `DELETE` request. Use ``EmptyResponse`` when the server
    /// returns no body.
    @discardableResult
    public func delete<Response: Decodable & Sendable>(
        _ path: String,
        query: [URLQueryItem] = [],
        headers: [String: String] = [:],
        as type: Response.Type = Response.self
    ) async throws -> Response {
        try await send(
            Endpoint(path: path, method: .delete, query: query, headers: headers),
            as: type
        )
    }

    // MARK: - Defaults

    /// The default `JSONDecoder` — snake-case keys and ISO-8601 dates. Callers
    /// can supply their own to tailor conventions.
    public static func defaultDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    /// The default `JSONEncoder` — snake-case keys and ISO-8601 dates.
    public static func defaultEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    // MARK: - Private

    func buildRequest(from endpoint: Endpoint) throws -> URLRequest {
        let url = try resolvedURL(for: endpoint)
        var request = URLRequest(
            url: url,
            cachePolicy: endpoint.cachePolicy ?? configuration.cachePolicy,
            timeoutInterval: endpoint.timeout ?? configuration.timeout
        )
        request.httpMethod = endpoint.method.rawValue

        for (key, value) in configuration.defaultHeaders {
            request.setValue(value, forHTTPHeaderField: key)
        }
        for (key, value) in endpoint.headers {
            request.setValue(value, forHTTPHeaderField: key)
        }
        if let body = endpoint.body {
            request.httpBody = body.data
            if request.value(forHTTPHeaderField: "Content-Type") == nil {
                request.setValue(body.contentType, forHTTPHeaderField: "Content-Type")
            }
        }
        return request
    }

    private func resolvedURL(for endpoint: Endpoint) throws -> URL {
        let base: URL
        if let absolute = URL(string: endpoint.path), absolute.scheme != nil {
            base = absolute
        } else {
            base = configuration.baseURL.appendingRelativePath(endpoint.path)
        }

        guard endpoint.query.isEmpty == false else { return base }

        guard var components = URLComponents(url: base, resolvingAgainstBaseURL: false) else {
            throw NetworkFoundationError.invalidRequest(reason: "URL is not decomposable: \(base.absoluteString)")
        }
        var existing = components.queryItems ?? []
        existing.append(contentsOf: endpoint.query)
        components.queryItems = existing
        guard let final = components.url else {
            throw NetworkFoundationError.invalidRequest(reason: "Failed to append query items to \(base.absoluteString)")
        }
        return final
    }

    private func decode<T: Decodable>(_ type: T.Type, from response: NetworkResponse) throws -> T {
        // Fast path for callers that expect no payload.
        if type == EmptyResponse.self {
            return EmptyResponse() as! T
        }

        do {
            return try decoder.decode(type, from: response.data)
        } catch let error as DecodingError {
            throw NetworkFoundationError.decoding(
                reason: error.humanReadableDescription,
                path: error.codingPathString
            )
        } catch {
            throw NetworkFoundationError.decoding(reason: error.localizedDescription, path: nil)
        }
    }

    private func extractMessage(from data: Data) -> String? {
        guard !data.isEmpty else { return nil }
        if let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let message = object["message"] as? String { return message }
            if let error = object["error"] as? String { return error }
            if let description = object["error_description"] as? String { return description }
            if let detail = object["detail"] as? String { return detail }
        }
        if let text = String(data: data, encoding: .utf8), text.count < 512 {
            return text
        }
        return nil
    }
}

private extension URL {

    /// Appends `path` to the receiver while gracefully handling leading `/`.
    func appendingRelativePath(_ path: String) -> URL {
        guard !path.isEmpty else { return self }
        let trimmed = path.hasPrefix("/") ? String(path.dropFirst()) : path
        return self.appending(path: trimmed)
    }
}
