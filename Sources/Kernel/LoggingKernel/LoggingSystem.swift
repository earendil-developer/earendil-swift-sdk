import Foundation
import Synchronization

/// The one-shot bootstrap that wires the ambient ``Logger/init(label:)``
/// path to a real backend. Call it once, early, from the app's
/// composition root; until then, `Logger(label:)` falls back to
/// ``OSLogHandler``.
///
/// ```swift
/// // App launch:
/// LoggingSystem.bootstrap(logLevel: .debug) { label in
///     OSLogHandler(subsystem: "com.acme.app", category: label)
/// }
/// ```
///
/// Tests should prefer the injected `Logger(label:handler:)` initializer
/// and leave the global untouched.
public enum LoggingSystem {

    private struct Configuration {
        var make: @Sendable (String) -> any LogHandler
        var defaultLevel: LogLevel
        var isBootstrapped: Bool
    }

    private static let configuration = Mutex(
        Configuration(
            make: { label in OSLogHandler(subsystem: defaultSubsystem, category: label) },
            defaultLevel: .info,
            isBootstrapped: false
        )
    )

    private static var defaultSubsystem: String {
        Bundle.main.bundleIdentifier ?? "EarendilKit"
    }

    /// Installs the handler factory. Precondition: called at most once —
    /// a second call is a programmer error, not a silent override.
    public static func bootstrap(
        logLevel: LogLevel = .info,
        _ make: @escaping @Sendable (String) -> any LogHandler
    ) {
        configuration.withLock { config in
            precondition(
                !config.isBootstrapped,
                "LoggingSystem.bootstrap must be called at most once."
            )
            config.make = make
            config.defaultLevel = logLevel
            config.isBootstrapped = true
        }
    }

    static func makeLogger(label: String) -> Logger {
        configuration.withLock { config in
            Logger(label: label, handler: config.make(label), logLevel: config.defaultLevel)
        }
    }
}
