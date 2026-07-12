import Foundation

/// A `Sendable` wrapper around a raw HTTP response.
///
/// `NetworkResponse` is what the pure networking layer surfaces before any
/// decoding takes place. The REST layer consumes it to produce typed values.
public struct NetworkResponse: Sendable {

    /// The raw response body.
    public let data: Data

    /// The status code returned by the server.
    public let statusCode: Int

    /// The response headers, preserving the casing of the original response.
    public let headers: [String: String]

    /// The URL that ultimately served the response (after redirects, if any).
    public let url: URL?

    public init(data: Data, statusCode: Int, headers: [String: String] = [:], url: URL? = nil) {
        self.data = data
        self.statusCode = statusCode
        self.headers = headers
        self.url = url
    }

    /// `true` if the status code is in the `2xx` range.
    public var isSuccess: Bool { HTTPStatusCode.isSuccess(statusCode) }

    /// Case-insensitive header lookup.
    public func header(_ name: String) -> String? {
        let target = name.lowercased()
        return headers.first(where: { $0.key.lowercased() == target })?.value
    }
}

extension NetworkResponse {

    /// Builds a ``NetworkResponse`` from a `URLSession`-style tuple.
    init(data: Data, response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else {
            throw NetworkFoundationError.invalidResponse(reason: "Response is not an HTTPURLResponse.")
        }
        let headers = http.allHeaderFields.reduce(into: [String: String]()) { partial, entry in
            if let key = entry.key as? String, let value = entry.value as? String {
                partial[key] = value
            }
        }
        self.init(
            data: data,
            statusCode: http.statusCode,
            headers: headers,
            url: http.url
        )
    }
}
