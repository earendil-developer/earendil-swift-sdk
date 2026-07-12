import Foundation

/// A minimal, `Sendable` logging contract used by every `NetworkFoundation`
/// layer.
///
/// Only ``log(_:message:metadata:)`` is required — the four
/// request/response/error helpers ship with default implementations that
/// compose a nicely-formatted single-line message and delegate.
///
/// ```swift
/// struct PrintLogger: NetworkLogger {
///     func log(_ level: LogLevel, message: String, metadata: [String : String]) {
///         print("[\(level)] \(message)")
///     }
/// }
/// ```
public protocol NetworkLogger: Sendable {

    /// Emit a message at the given level. `metadata` is a free-form dictionary
    /// of key/value pairs the concrete logger may attach to its backend.
    func log(_ level: LogLevel, message: String, metadata: [String: String])

    /// Called by the networking layer just before a request goes on the wire.
    func logRequest(_ request: URLRequest)

    /// Called after a response has been received.
    func logResponse(_ response: NetworkResponse, for request: URLRequest, duration: TimeInterval)

    /// Called when a transport-level error is thrown.
    func logError(_ error: Error, for request: URLRequest?)
}

public extension NetworkLogger {

    func logRequest(_ request: URLRequest) {
        let method = request.httpMethod ?? "GET"
        let url = request.url?.absoluteString ?? "<no-url>"
        var metadata: [String: String] = ["method": method, "url": url]
        if let size = request.httpBody?.count, size > 0 {
            metadata["body_bytes"] = "\(size)"
        }
        log(.info, message: "→ \(method) \(url)", metadata: metadata)
    }

    func logResponse(_ response: NetworkResponse, for request: URLRequest, duration: TimeInterval) {
        let method = request.httpMethod ?? "GET"
        let url = request.url?.absoluteString ?? "<no-url>"
        let ms = String(format: "%.0f", duration * 1000)
        let level: LogLevel = response.isSuccess ? .info : .warning
        let arrow = response.isSuccess ? "←" : "⚠︎"
        log(
            level,
            message: "\(arrow) \(response.statusCode) \(method) \(url) (\(ms)ms, \(response.data.count) B)",
            metadata: [
                "method": method,
                "url": url,
                "status": "\(response.statusCode)",
                "duration_ms": ms,
                "bytes": "\(response.data.count)"
            ]
        )
    }

    func logError(_ error: Error, for request: URLRequest?) {
        var metadata: [String: String] = ["error": String(describing: error)]
        if let request {
            metadata["method"] = request.httpMethod
            metadata["url"] = request.url?.absoluteString
        }
        log(.error, message: "✗ \(error.localizedDescription)", metadata: metadata)
    }
}
