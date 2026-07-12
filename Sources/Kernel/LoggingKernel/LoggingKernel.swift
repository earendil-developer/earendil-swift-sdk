import Foundation

/// # LoggingKernel
///
/// A minimal, dependency-free logging *façade* — the Kernel-tier
/// substrate every Foundation can emit diagnostics through without
/// pulling a backend, a vendor, or an opinion about *where* logs go.
///
/// The design mirrors swift-log, deliberately: a tiny value-type
/// ``Logger`` that callers hold, a ``LogHandler`` backend protocol, and
/// a one-shot ``LoggingSystem/bootstrap(logLevel:_:)`` that the app wires
/// at launch. Two consumption models coexist by design:
///
/// - **Ambient** — `Logger(label:)` resolves through the bootstrapped
///   handler. Ergonomic; the one cross-cutting concern where a global is
///   defensible, because a log is a fire-and-forget side-channel with a
///   safe no-op default.
/// - **Injected** — `Logger(label:handler:)` bypasses the global
///   entirely. Used by tests and any call site that prefers DI.
///
/// Ships three handlers: ``NoOpLogHandler``, ``OSLogHandler`` (the
/// default, bridging to Apple's unified logging), ``CompositeLogHandler``
/// to fan out, and ``RecordingLogHandler`` for test assertions.
public enum LoggingKernel {
    public static let version = "1.0.0"
}
