import Foundation

public extension RESTClient {

    /// Upload an ``Encodable`` body as JSON, reporting ``UploadProgress``.
    /// Useful for large payloads (JSON exports, batch imports).
    ///
    /// The endpoint's method should be one that carries a body (`POST`,
    /// `PUT`, `PATCH`).
    @discardableResult
    func upload<Body: Encodable & Sendable, Response: Decodable & Sendable>(
        _ endpoint: Endpoint,
        body: Body,
        onProgress: @Sendable @escaping (UploadProgress) -> Void = { _ in },
        as type: Response.Type = Response.self
    ) async throws -> Response {
        let payload = try JSONEncodedBody(body: body, encoder: encoder)
        return try await upload(
            endpoint,
            payload: payload.data,
            contentType: payload.contentType,
            onProgress: onProgress,
            as: type
        )
    }

    /// Upload a ``MultipartFormData`` payload with progress. This is the
    /// go-to for image / document / avatar uploads.
    @discardableResult
    func upload<Response: Decodable & Sendable>(
        _ endpoint: Endpoint,
        multipart: MultipartFormData,
        onProgress: @Sendable @escaping (UploadProgress) -> Void = { _ in },
        as type: Response.Type = Response.self
    ) async throws -> Response {
        try await upload(
            endpoint,
            payload: multipart.encoded(),
            contentType: multipart.contentType,
            onProgress: onProgress,
            as: type
        )
    }

    /// Upload the contents of a file on disk with progress. The body is
    /// streamed from the file, so this stays memory-safe on very large
    /// payloads (video, backups).
    @discardableResult
    func upload<Response: Decodable & Sendable>(
        _ endpoint: Endpoint,
        fromFile fileURL: URL,
        contentType: String,
        onProgress: @Sendable @escaping (UploadProgress) -> Void = { _ in },
        as type: Response.Type = Response.self
    ) async throws -> Response {
        let uploading = try requireUploadingClient()
        var request = try buildRequest(from: endpoint)
        request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        request.httpBody = nil

        let response = try await uploading.upload(request, fromFile: fileURL, onProgress: onProgress)
        try promoteAPIErrorIfNeeded(response: response, requestURL: request.url)
        return try decode(type, from: response)
    }

    // MARK: - Private

    private func upload<Response: Decodable & Sendable>(
        _ endpoint: Endpoint,
        payload: Data,
        contentType: String,
        onProgress: @Sendable @escaping (UploadProgress) -> Void,
        as type: Response.Type
    ) async throws -> Response {
        let uploading = try requireUploadingClient()
        var request = try buildRequest(from: endpoint)
        request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        request.httpBody = nil // URLSession.upload(for:from:) uses `from:` explicitly

        let response = try await uploading.upload(request, from: payload, onProgress: onProgress)
        try promoteAPIErrorIfNeeded(response: response, requestURL: request.url)
        return try decode(type, from: response)
    }

    private func requireUploadingClient() throws -> any UploadingNetworkClient {
        guard let uploading = networkClient as? any UploadingNetworkClient else {
            throw NetworkFoundationError.invalidRequest(
                reason: "The configured NetworkClient does not conform to UploadingNetworkClient. Use URLSessionNetworkClient or a custom uploading implementation."
            )
        }
        return uploading
    }

    private func promoteAPIErrorIfNeeded(response: NetworkResponse, requestURL: URL?) throws {
        guard !response.isSuccess else { return }
        let apiError = APIError(
            statusCode: response.statusCode,
            message: nil,
            data: response.data,
            headers: response.headers,
            requestURL: requestURL
        )
        logger.log(.warning, message: "Upload failed with \(response.statusCode) for \(requestURL?.absoluteString ?? "?")", metadata: [:])
        throw NetworkFoundationError.api(apiError)
    }

    private func decode<T: Decodable>(_ type: T.Type, from response: NetworkResponse) throws -> T {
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
}

/// Small internal helper: pre-encoded JSON body + content-type. Keeps the
/// public upload signatures free of raw `Data` juggling.
private struct JSONEncodedBody {
    let data: Data
    let contentType: String

    init<Body: Encodable>(body: Body, encoder: JSONEncoder) throws {
        do {
            self.data = try encoder.encode(body)
            self.contentType = "application/json"
        } catch {
            throw NetworkFoundationError.invalidRequest(reason: "Failed to encode JSON body: \(error.localizedDescription)")
        }
    }
}
