import Foundation

/// A declarative description of a single REST call.
///
/// `Endpoint` is deliberately dumb — it carries data, no behavior. The
/// ``RESTClient`` converts it into a `URLRequest` at send time.
///
/// ```swift
/// let endpoint = Endpoint(
///     path: "/users/\(id)",
///     method: .patch,
///     headers: ["X-Trace-ID": traceID],
///     body: try .json(UpdatePayload(name: "Jane"))
/// )
/// let updated: User = try await client.send(endpoint)
/// ```
public struct Endpoint: Sendable {

    /// A path *relative* to the client's ``NetworkConfiguration/baseURL`` or a
    /// full absolute URL string. Both are supported.
    public var path: String

    /// The HTTP verb.
    public var method: HTTPMethod

    /// Query items appended to the URL.
    public var query: [URLQueryItem]

    /// Per-endpoint headers. These are merged on top of
    /// ``NetworkConfiguration/defaultHeaders`` — endpoint values win.
    public var headers: [String: String]

    /// The request body, if any. Encoded up-front — see ``RequestBody``.
    public var body: RequestBody?

    /// Per-endpoint timeout override.
    public var timeout: TimeInterval?

    /// Per-endpoint cache policy override.
    public var cachePolicy: URLRequest.CachePolicy?

    public init(
        path: String,
        method: HTTPMethod = .get,
        query: [URLQueryItem] = [],
        headers: [String: String] = [:],
        body: RequestBody? = nil,
        timeout: TimeInterval? = nil,
        cachePolicy: URLRequest.CachePolicy? = nil
    ) {
        self.path = path
        self.method = method
        self.query = query
        self.headers = headers
        self.body = body
        self.timeout = timeout
        self.cachePolicy = cachePolicy
    }
}
