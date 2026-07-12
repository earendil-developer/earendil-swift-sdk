import Foundation

/// A snapshot of an in-flight upload's progress.
///
/// Mirrors ``DownloadProgress`` but the semantic direction is reversed —
/// ``bytesSent`` grows towards ``expectedBytes`` as the request body flows
/// to the server.
///
/// ```swift
/// try await client.upload(request, from: photoData) { progress in
///     Task { @MainActor in
///         self.percent = progress.fraction ?? 0
///     }
/// }
/// ```
public struct UploadProgress: Sendable, Equatable {

    /// Number of bytes sent so far.
    public let bytesSent: Int64

    /// Total bytes expected to be sent, when the request advertises a
    /// `Content-Length`. `nil` for streamed / chunked uploads of unknown size.
    public let expectedBytes: Int64?

    public init(bytesSent: Int64, expectedBytes: Int64?) {
        self.bytesSent = max(0, bytesSent)
        if let expected = expectedBytes, expected > 0 {
            self.expectedBytes = expected
        } else {
            self.expectedBytes = nil
        }
    }

    /// The completion fraction in `0.0…1.0`, or `nil` when the total size is
    /// unknown.
    public var fraction: Double? {
        guard let expected = expectedBytes, expected > 0 else { return nil }
        let raw = Double(bytesSent) / Double(expected)
        return min(1.0, max(0.0, raw))
    }

    /// `true` when the server-advertised or client-computed total size is
    /// known, letting the UI show a determinate progress bar.
    public var isDeterminate: Bool { expectedBytes != nil }

    /// `true` once all expected bytes have been sent.
    public var isFinished: Bool {
        guard let expected = expectedBytes else { return false }
        return bytesSent >= expected
    }

    /// Convenience `0…100` integer, or `nil` when the total size is unknown.
    public var percentage: Int? {
        fraction.map { Int($0 * 100) }
    }
}
