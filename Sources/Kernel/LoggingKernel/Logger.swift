import Foundation

/// A lightweight, `Sendable` value that emits log entries through a
/// ``LogHandler``. Copy it freely, stash it on types, capture it in
/// closures — it carries its handler and a per-instance metadata bag.
///
/// ```swift
/// // Ambient — resolves through the bootstrapped handler:
/// let log = Logger(label: "NetworkFoundation")
/// log.debug("request sent", metadata: ["method": "GET", "path": "/me"])
///
/// // Injected — no global involved (tests, DI):
/// let log = Logger(label: "NetworkFoundation", handler: recorder)
/// ```
public struct Logger: Sendable {

    public let label: String
    /// Entries below this level are dropped before the message closure
    /// is even evaluated.
    public var logLevel: LogLevel
    /// Metadata merged into every entry this logger emits; per-call
    /// metadata wins on key collisions.
    public var metadata: [String: String]

    private let handler: any LogHandler

    /// Ambient initializer — resolves the handler and default level from
    /// ``LoggingSystem``.
    public init(label: String) {
        self = LoggingSystem.makeLogger(label: label)
    }

    /// Explicit initializer — bypasses the global entirely.
    public init(
        label: String,
        handler: any LogHandler,
        logLevel: LogLevel = .info,
        metadata: [String: String] = [:]
    ) {
        self.label = label
        self.handler = handler
        self.logLevel = logLevel
        self.metadata = metadata
    }

    public func log(
        _ level: LogLevel,
        _ message: @autoclosure () -> String,
        metadata callMetadata: [String: String] = [:],
        file: String = #fileID,
        function: String = #function,
        line: UInt = #line
    ) {
        guard level >= logLevel else { return }
        let merged = callMetadata.isEmpty
            ? metadata
            : metadata.merging(callMetadata) { _, new in new }
        handler.log(
            LogEntry(
                level: level,
                label: label,
                message: message(),
                metadata: merged,
                file: file,
                function: function,
                line: line
            )
        )
    }

    // MARK: Convenience — the message stays lazy across the forward,
    // because `message()` is captured into `log`'s own @autoclosure.

    public func trace(_ message: @autoclosure () -> String, metadata: [String: String] = [:], file: String = #fileID, function: String = #function, line: UInt = #line) {
        log(.trace, message(), metadata: metadata, file: file, function: function, line: line)
    }
    public func debug(_ message: @autoclosure () -> String, metadata: [String: String] = [:], file: String = #fileID, function: String = #function, line: UInt = #line) {
        log(.debug, message(), metadata: metadata, file: file, function: function, line: line)
    }
    public func info(_ message: @autoclosure () -> String, metadata: [String: String] = [:], file: String = #fileID, function: String = #function, line: UInt = #line) {
        log(.info, message(), metadata: metadata, file: file, function: function, line: line)
    }
    public func notice(_ message: @autoclosure () -> String, metadata: [String: String] = [:], file: String = #fileID, function: String = #function, line: UInt = #line) {
        log(.notice, message(), metadata: metadata, file: file, function: function, line: line)
    }
    public func warning(_ message: @autoclosure () -> String, metadata: [String: String] = [:], file: String = #fileID, function: String = #function, line: UInt = #line) {
        log(.warning, message(), metadata: metadata, file: file, function: function, line: line)
    }
    public func error(_ message: @autoclosure () -> String, metadata: [String: String] = [:], file: String = #fileID, function: String = #function, line: UInt = #line) {
        log(.error, message(), metadata: metadata, file: file, function: function, line: line)
    }
    public func critical(_ message: @autoclosure () -> String, metadata: [String: String] = [:], file: String = #fileID, function: String = #function, line: UInt = #line) {
        log(.critical, message(), metadata: metadata, file: file, function: function, line: line)
    }
}
