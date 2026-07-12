import Foundation
import Synchronization

/// Captures every entry for later inspection in unit tests.
///
/// Because ``LogHandler/log(_:)`` is synchronous, this is a `Mutex`-backed
/// `final class` rather than an `actor` (as the async analytics recorder
/// is) — assertions read `entries` directly, no `await`.
///
/// ```swift
/// let recorder = RecordingLogHandler()
/// let log = Logger(label: "test", handler: recorder, logLevel: .trace)
/// log.warning("disk almost full", metadata: ["free": "42MB"])
///
/// #expect(recorder.entries.map(\.level) == [.warning])
/// #expect(recorder.entries.first?.metadata["free"] == "42MB")
/// ```
public final class RecordingLogHandler: LogHandler {

    private let storage = Mutex<[LogEntry]>([])

    public init() {}

    public func log(_ entry: LogEntry) {
        storage.withLock { $0.append(entry) }
    }

    /// Snapshot of everything captured so far.
    public var entries: [LogEntry] {
        storage.withLock { $0 }
    }

    /// Drop all captured entries — useful between test cases sharing a
    /// long-lived recorder.
    public func clear() {
        storage.withLock { $0.removeAll() }
    }
}
