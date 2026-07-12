import Foundation

/// A ``NetworkClient`` that can additionally stream a response body while
/// reporting incremental ``DownloadProgress``.
///
/// Kept as a distinct protocol so plain mocks that only implement
/// ``NetworkClient/send(_:)`` remain valid — you only opt into the streaming
/// contract on clients that actually stream (e.g.
/// ``URLSessionNetworkClient``).
///
/// ```swift
/// let client: any StreamingNetworkClient = URLSessionNetworkClient(...)
/// let response = try await client.download(request) { progress in
///     print(progress.percentage ?? -1, "%")
/// }
/// ```
public protocol StreamingNetworkClient: NetworkClient {

    /// Perform the request, buffering the body in memory and invoking
    /// ``onProgress`` as bytes arrive.
    ///
    /// - Note: The callback fires on an unspecified concurrency context and
    ///   is throttled internally (about 1% or 50 ms cadence, whichever comes
    ///   first) to keep UI updates cheap.
    func download(
        _ request: URLRequest,
        onProgress: @Sendable @escaping (DownloadProgress) -> Void
    ) async throws -> NetworkResponse

    /// Perform the request, streaming the body directly to `destination` on
    /// disk. Suitable for large payloads (videos, archives, PDFs) where
    /// buffering in memory is not acceptable.
    ///
    /// The returned ``NetworkResponse`` carries empty ``NetworkResponse/data``
    /// — the body lives at `destination`.
    func downloadToFile(
        _ request: URLRequest,
        destination: URL,
        onProgress: @Sendable @escaping (DownloadProgress) -> Void
    ) async throws -> NetworkResponse
}

// MARK: - URLSession delegate proxy

/// Bridges `URLSessionDownloadTask`'s delegate callbacks into a Swifty
/// ``DownloadProgress`` stream. Internal — used by
/// ``URLSessionNetworkClient/downloadToFile(_:destination:onProgress:)``.
final class URLSessionDownloadProgressDelegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {

    private let onProgress: @Sendable (DownloadProgress) -> Void

    init(onProgress: @Sendable @escaping (DownloadProgress) -> Void) {
        self.onProgress = onProgress
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        let expected: Int64? = totalBytesExpectedToWrite > 0 ? totalBytesExpectedToWrite : nil
        onProgress(DownloadProgress(bytesReceived: totalBytesWritten, expectedBytes: expected))
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        // No-op: `URLSession.download(for:delegate:)` returns the temp URL
        // itself via async/await, so we don't need to react here.
    }
}
