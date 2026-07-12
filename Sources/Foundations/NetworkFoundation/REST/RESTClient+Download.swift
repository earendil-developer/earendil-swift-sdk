import Foundation

public extension RESTClient {

    /// Perform the endpoint and stream the response body into memory, calling
    /// ``onProgress`` as bytes arrive.
    ///
    /// - Throws: ``NetworkFoundationError/invalidRequest(reason:)`` when the
    ///   underlying ``NetworkClient`` does not support streaming.
    ///   ``NetworkFoundationError/api(_:)`` when the response is not `2xx`.
    ///
    /// ```swift
    /// let data = try await client.download(
    ///     Endpoint(path: "/exports/report.pdf"),
    ///     onProgress: { print($0.percentage ?? -1, "%") }
    /// )
    /// ```
    func download(
        _ endpoint: Endpoint,
        onProgress: @Sendable @escaping (DownloadProgress) -> Void
    ) async throws -> Data {
        let streaming = try requireStreamingClient()
        let request = try buildRequest(from: endpoint)
        let response = try await streaming.download(request, onProgress: onProgress)

        if !response.isSuccess {
            let apiError = APIError(
                statusCode: response.statusCode,
                message: nil,
                data: response.data,
                headers: response.headers,
                requestURL: request.url
            )
            logger.log(.warning, message: "Download failed with \(response.statusCode) for \(request.url?.absoluteString ?? "?")", metadata: [:])
            throw NetworkFoundationError.api(apiError)
        }
        return response.data
    }

    /// Perform the endpoint and stream the response body directly to
    /// `destination` on disk, calling ``onProgress`` in chunks as bytes are
    /// written. Preferred for large payloads (video, archives, PDFs).
    ///
    /// - Throws: ``NetworkFoundationError/invalidRequest(reason:)`` when the
    ///   underlying ``NetworkClient`` does not support streaming.
    ///   ``NetworkFoundationError/api(_:)`` when the response is not `2xx`.
    func downloadToFile(
        _ endpoint: Endpoint,
        destination: URL,
        onProgress: @Sendable @escaping (DownloadProgress) -> Void
    ) async throws {
        let streaming = try requireStreamingClient()
        let request = try buildRequest(from: endpoint)
        let response = try await streaming.downloadToFile(request, destination: destination, onProgress: onProgress)

        if !response.isSuccess {
            // The file may already have been moved to `destination` even on
            // non-2xx (some servers send a body with the error). Clean it up
            // so callers don't consume a corrupt payload.
            try? FileManager.default.removeItem(at: destination)
            let apiError = APIError(
                statusCode: response.statusCode,
                message: nil,
                data: nil,
                headers: response.headers,
                requestURL: request.url
            )
            logger.log(.warning, message: "Download-to-file failed with \(response.statusCode) for \(request.url?.absoluteString ?? "?")", metadata: [:])
            throw NetworkFoundationError.api(apiError)
        }
    }

    private func requireStreamingClient() throws -> any StreamingNetworkClient {
        guard let streaming = networkClient as? any StreamingNetworkClient else {
            throw NetworkFoundationError.invalidRequest(
                reason: "The configured NetworkClient does not conform to StreamingNetworkClient. Use URLSessionNetworkClient or a custom streaming implementation."
            )
        }
        return streaming
    }
}
