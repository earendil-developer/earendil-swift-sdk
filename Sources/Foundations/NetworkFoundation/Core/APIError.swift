import Foundation

/// A structured error representing an HTTP failure response (`4xx` / `5xx`).
///
/// `APIError` keeps the raw payload around so callers can either read the
/// short human-readable ``message`` or decode a typed error body via
/// ``decode(as:decoder:)``.
///
/// ```swift
/// struct ServerErrorBody: Decodable {
///     let code: String
///     let message: String
/// }
///
/// do {
///     let user: User = try await client.get("/me")
/// } catch let error as NetworkFoundationError {
///     if let apiError = error.apiError {
///         let body = try? apiError.decode(as: ServerErrorBody.self)
///         print("API code:", body?.code ?? "unknown")
///     }
/// }
/// ```
public struct APIError: Error, LocalizedError, Sendable {

    /// The HTTP status code returned by the server.
    public let statusCode: Int

    /// A short, human-readable message. Populated from the response body
    /// when it looks like plain text or a common `{ "message": "..." }`
    /// JSON envelope; `nil` otherwise.
    public let message: String?

    /// The raw response body, if any.
    public let data: Data?

    /// The response headers (case-preserving keys as returned by the server).
    public let headers: [String: String]

    /// The request URL that produced this error, if available.
    public let requestURL: URL?

    public init(
        statusCode: Int,
        message: String? = nil,
        data: Data? = nil,
        headers: [String: String] = [:],
        requestURL: URL? = nil
    ) {
        self.statusCode = statusCode
        self.message = message
        self.data = data
        self.headers = headers
        self.requestURL = requestURL
    }

    /// `true` if the status is in the `4xx` range.
    public var isClientError: Bool { HTTPStatusCode.isClientError(statusCode) }

    /// `true` if the status is in the `5xx` range.
    public var isServerError: Bool { HTTPStatusCode.isServerError(statusCode) }

    /// `true` for `401 Unauthorized`.
    public var isUnauthorized: Bool { statusCode == 401 }

    /// `true` for `403 Forbidden`.
    public var isForbidden: Bool { statusCode == 403 }

    /// `true` for `404 Not Found`.
    public var isNotFound: Bool { statusCode == 404 }

    /// Decodes the response body into a typed error payload.
    ///
    /// - Throws: ``NetworkFoundationError/decoding(reason:path:)`` if the body
    ///   is missing or cannot be decoded.
    public func decode<T: Decodable>(
        as type: T.Type = T.self,
        decoder: JSONDecoder = JSONDecoder()
    ) throws -> T {
        guard let data else {
            throw NetworkFoundationError.decoding(reason: "APIError has no response body.", path: nil)
        }
        do {
            return try decoder.decode(type, from: data)
        } catch let error as DecodingError {
            throw NetworkFoundationError.decoding(reason: error.humanReadableDescription, path: error.codingPathString)
        } catch {
            throw NetworkFoundationError.decoding(reason: error.localizedDescription, path: nil)
        }
    }

    /// The response body decoded as a UTF-8 string, when possible.
    public var bodyString: String? {
        guard let data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public var errorDescription: String? {
        if let message, !message.isEmpty {
            return "HTTP \(statusCode) — \(message)"
        }
        return "HTTP \(statusCode)"
    }
}

extension DecodingError {

    var codingPathString: String? {
        let path: [CodingKey]
        switch self {
        case .keyNotFound(_, let ctx),
             .typeMismatch(_, let ctx),
             .valueNotFound(_, let ctx),
             .dataCorrupted(let ctx):
            path = ctx.codingPath
        @unknown default:
            return nil
        }
        guard !path.isEmpty else { return nil }
        return path.map(\.stringValue).joined(separator: ".")
    }

    var humanReadableDescription: String {
        switch self {
        case .keyNotFound(let key, _):
            return "Missing key '\(key.stringValue)'."
        case .typeMismatch(let type, let ctx):
            return "Type mismatch — expected \(type). \(ctx.debugDescription)"
        case .valueNotFound(let type, let ctx):
            return "Missing value of type \(type). \(ctx.debugDescription)"
        case .dataCorrupted(let ctx):
            return "Corrupted data. \(ctx.debugDescription)"
        @unknown default:
            return localizedDescription
        }
    }
}
