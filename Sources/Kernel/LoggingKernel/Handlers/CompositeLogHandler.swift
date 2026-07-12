import Foundation

/// Fans one entry out to every registered handler, in order.
///
/// Unlike the analytics/error sinks, handlers run **serially** here: a
/// log call is on the hot path and the handlers are expected to be
/// non-blocking, so a task group would cost more than it saves.
///
/// ```swift
/// LoggingSystem.bootstrap { label in
///     CompositeLogHandler([
///         OSLogHandler(subsystem: "com.acme.app", category: label),
///         FileLogHandler(url: logFileURL, category: label)
///     ])
/// }
/// ```
public struct CompositeLogHandler: LogHandler {

    private let handlers: [any LogHandler]

    public init(_ handlers: [any LogHandler]) {
        self.handlers = handlers
    }

    public func log(_ entry: LogEntry) {
        for handler in handlers {
            handler.log(entry)
        }
    }
}
