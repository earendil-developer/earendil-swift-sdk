import Foundation
import os

/// A production-ready ``NetworkLogger`` backed by Apple's unified logging
/// system (`os.Logger`).
///
/// Configure the subsystem/category to match your app so Console.app can
/// filter your networking traffic:
///
/// ```swift
/// let logger = OSNetworkLogger(
///     subsystem: "io.padam.myapp",
///     category: "network",
///     minimumLevel: .info
/// )
/// ```
public struct OSNetworkLogger: NetworkLogger {

    private let logger: Logger
    private let minimumLevel: LogLevel

    public init(
        subsystem: String = "NetworkFoundation",
        category: String = "networking",
        minimumLevel: LogLevel = .info
    ) {
        self.logger = Logger(subsystem: subsystem, category: category)
        self.minimumLevel = minimumLevel
    }

    public func log(_ level: LogLevel, message: String, metadata: [String: String]) {
        guard level >= minimumLevel else { return }
        let formatted = format(message: message, metadata: metadata)
        switch level {
        case .debug: logger.debug("\(formatted, privacy: .public)")
        case .info: logger.info("\(formatted, privacy: .public)")
        case .warning: logger.warning("\(formatted, privacy: .public)")
        case .error: logger.error("\(formatted, privacy: .public)")
        }
    }

    private func format(message: String, metadata: [String: String]) -> String {
        guard !metadata.isEmpty else { return message }
        let pairs = metadata
            .sorted(by: { $0.key < $1.key })
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: " ")
        return "\(message) — \(pairs)"
    }
}

/// A ``NetworkLogger`` that discards every message. Handy for tests.
public struct NoopNetworkLogger: NetworkLogger {

    public init() {}

    public func log(_ level: LogLevel, message: String, metadata: [String: String]) {}

    public func logRequest(_ request: URLRequest) {}

    public func logResponse(_ response: NetworkResponse, for request: URLRequest, duration: TimeInterval) {}

    public func logError(_ error: Error, for request: URLRequest?) {}
}
