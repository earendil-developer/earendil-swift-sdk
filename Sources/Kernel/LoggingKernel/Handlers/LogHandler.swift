import Foundation

/// A synchronous transport for ``LogEntry`` values — a file sink, an
/// `os.Logger` bridge, a network shipper, a test recorder.
///
/// Logging is intentionally **synchronous**: it's a diagnostic
/// side-channel that must be callable from any context without an
/// `await`, and it never participates in control flow. Handlers that do
/// I/O should buffer/offload internally rather than block the caller.
public protocol LogHandler: Sendable {
    func log(_ entry: LogEntry)
}
