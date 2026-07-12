import Foundation

/// A snapshot of an in-flight download's progress.
///
/// Emitted by ``StreamingNetworkClient`` implementations during a download.
/// The type is a value type and `Sendable`, so it flows freely across
/// concurrency domains — you can hop into `@MainActor` inside the progress
/// callback to update SwiftUI state without any bridging noise.
///
/// ```swift
/// try await client.download(request) { progress in
///     Task { @MainActor in
///         self.percentage = progress.fraction ?? 0
///     }
/// }
/// ```
public struct DownloadProgress: Sendable, Equatable {

    /// Number of bytes received so far.
    public let bytesReceived: Int64

    /// Total number of bytes expected, when the server provides a
    /// `Content-Length` header. `nil` for streaming responses of unknown size.
    public let expectedBytes: Int64?

    public init(bytesReceived: Int64, expectedBytes: Int64?) {
        self.bytesReceived = max(0, bytesReceived)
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
        let raw = Double(bytesReceived) / Double(expected)
        return min(1.0, max(0.0, raw))
    }

    /// `true` when the server advertised a total size, letting the UI show a
    /// determinate progress bar.
    public var isDeterminate: Bool { expectedBytes != nil }

    /// `true` once all expected bytes have been received.
    public var isFinished: Bool {
        guard let expected = expectedBytes else { return false }
        return bytesReceived >= expected
    }

    /// Convenience accessor for the fraction as an `Int` in `0…100`. Returns
    /// `nil` when the total size is unknown.
    public var percentage: Int? {
        fraction.map { Int($0 * 100) }
    }
}
