import Foundation

/// A `Sendable`, pre-encoded request body.
///
/// `RequestBody` holds the encoded `Data` and the `Content-Type` it advertises.
/// Encoding happens at construction time via the static factory methods, so
/// callers don't have to store an `Encodable` existential (which would fight
/// Swift 6 concurrency).
public struct RequestBody: Sendable, Equatable {

    /// The encoded body payload.
    public let data: Data

    /// The MIME type advertised for the payload.
    public let contentType: String

    public init(data: Data, contentType: String) {
        self.data = data
        self.contentType = contentType
    }

    /// JSON-encode a value and produce a body with `Content-Type: application/json`.
    public static func json<T: Encodable>(
        _ value: T,
        encoder: JSONEncoder = JSONEncoder()
    ) throws -> RequestBody {
        do {
            let data = try encoder.encode(value)
            return RequestBody(data: data, contentType: "application/json")
        } catch {
            throw NetworkFoundationError.invalidRequest(reason: "Failed to encode JSON body: \(error.localizedDescription)")
        }
    }

    /// Wrap arbitrary raw data with an explicit `Content-Type`.
    public static func data(_ data: Data, contentType: String) -> RequestBody {
        RequestBody(data: data, contentType: contentType)
    }

    /// Encode a flat `[String: String]` payload as
    /// `application/x-www-form-urlencoded`.
    public static func urlEncoded(_ parameters: [String: String]) throws -> RequestBody {
        var components = URLComponents()
        components.queryItems = parameters.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let query = components.percentEncodedQuery,
              let data = query.data(using: .utf8) else {
            throw NetworkFoundationError.invalidRequest(reason: "Failed to encode url-encoded body.")
        }
        return RequestBody(data: data, contentType: "application/x-www-form-urlencoded; charset=utf-8")
    }

    /// A UTF-8 string body with `Content-Type: text/plain`.
    public static func text(_ text: String) -> RequestBody {
        RequestBody(data: Data(text.utf8), contentType: "text/plain; charset=utf-8")
    }
}
