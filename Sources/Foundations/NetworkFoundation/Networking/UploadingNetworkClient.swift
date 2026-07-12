import Foundation

/// A ``NetworkClient`` that can additionally stream a **request** body while
/// reporting incremental ``UploadProgress``.
///
/// Kept as a distinct protocol from ``StreamingNetworkClient`` so that mocks
/// only opt into what they need. ``URLSessionNetworkClient`` conforms to
/// both.
///
/// ```swift
/// let response = try await client.upload(request, from: imageData) { progress in
///     print(progress.percentage ?? -1, "%")
/// }
/// ```
public protocol UploadingNetworkClient: NetworkClient {

    /// Send the request with an in-memory body payload, reporting
    /// ``UploadProgress`` as bytes leave the device.
    func upload(
        _ request: URLRequest,
        from data: Data,
        onProgress: @Sendable @escaping (UploadProgress) -> Void
    ) async throws -> NetworkResponse

    /// Send the request with a body streamed from a file on disk. Preferred
    /// for large payloads (video, backups) where memory-buffering the body
    /// is not acceptable.
    func upload(
        _ request: URLRequest,
        fromFile fileURL: URL,
        onProgress: @Sendable @escaping (UploadProgress) -> Void
    ) async throws -> NetworkResponse
}

// MARK: - URLSession delegate proxy

/// Bridges `URLSessionUploadTask`'s delegate callbacks into a Swifty
/// ``UploadProgress`` stream. Internal — used by
/// ``URLSessionNetworkClient/upload(_:from:onProgress:)`` and its file
/// variant.
final class URLSessionUploadProgressDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {

    private let onProgress: @Sendable (UploadProgress) -> Void

    init(onProgress: @Sendable @escaping (UploadProgress) -> Void) {
        self.onProgress = onProgress
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didSendBodyData bytesSent: Int64,
        totalBytesSent: Int64,
        totalBytesExpectedToSend: Int64
    ) {
        let expected: Int64? = totalBytesExpectedToSend > 0 ? totalBytesExpectedToSend : nil
        onProgress(UploadProgress(bytesSent: totalBytesSent, expectedBytes: expected))
    }
}
