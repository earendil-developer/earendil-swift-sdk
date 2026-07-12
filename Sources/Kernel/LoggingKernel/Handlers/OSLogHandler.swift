import Foundation
import os

/// Bridges log entries to Apple's unified logging system (`os.Logger`),
/// visible in Console.app and Instruments with zero configuration. This
/// is the default handler when ``LoggingSystem`` is never bootstrapped.
///
/// One `os.Logger` is cached per handler instance (i.e. per ``Logger``
/// label), since the factory receives the label as the category.
public struct OSLogHandler: LogHandler {

    private let logger: os.Logger

    public init(subsystem: String, category: String) {
        self.logger = os.Logger(subsystem: subsystem, category: category)
    }

    public func log(_ entry: LogEntry) {
        logger.log(
            level: Self.osType(for: entry.level),
            "\(Self.render(entry), privacy: .public)"
        )
    }

    /// `LogLevel` has finer granularity than `OSLogType`; this is the
    /// documented lossy mapping.
    private static func osType(for level: LogLevel) -> OSLogType {
        switch level {
        case .trace, .debug: .debug
        case .info:          .info
        case .notice,
             .warning:       .default
        case .error:         .error
        case .critical:      .fault
        }
    }

    private static func render(_ entry: LogEntry) -> String {
        guard !entry.metadata.isEmpty else { return entry.message }
        let pairs = entry.metadata
            .sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: " ")
        return "\(entry.message) {\(pairs)}"
    }
}
