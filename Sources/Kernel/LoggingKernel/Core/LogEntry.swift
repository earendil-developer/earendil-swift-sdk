import Foundation

/// A single, fully-resolved log record handed to a ``LogHandler``.
///
/// By the time a handler sees a `LogEntry` the level threshold has
/// already passed and the message autoclosure has been evaluated, so a
/// handler's only job is to *transport* — never to make filter or format
/// decisions that belong upstream.
public struct LogEntry: Sendable {

    public let timestamp: Date
    public let level: LogLevel
    /// The originating ``Logger``'s label, e.g. `"NetworkFoundation"`.
    public let label: String
    public let message: String
    public let metadata: [String: String]
    public let file: String
    public let function: String
    public let line: UInt

    public init(
        timestamp: Date = .now,
        level: LogLevel,
        label: String,
        message: String,
        metadata: [String: String] = [:],
        file: String,
        function: String,
        line: UInt
    ) {
        self.timestamp = timestamp
        self.level = level
        self.label = label
        self.message = message
        self.metadata = metadata
        self.file = file
        self.function = function
        self.line = line
    }
}
