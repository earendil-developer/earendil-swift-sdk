import Foundation

/// Fans a single call out to every registered reporter concurrently.
///
/// Same rationale as ``AnalyticsFoundation.CompositeAnalyticsTracker`` —
/// running several backends in parallel bounds latency to the slowest
/// sink instead of accumulating them.
public struct CompositeErrorReporter: ErrorReporter {

    private let reporters: [any ErrorReporter]

    public init(_ reporters: [any ErrorReporter]) {
        self.reporters = reporters
    }

    public func report(_ error: any Error, severity: ErrorSeverity, context: ErrorContext) async {
        // `Error` is not Sendable — capture a Sendable projection before entering the group.
        let projection = SendableErrorProjection(error: error)
        await withTaskGroup(of: Void.self) { group in
            for reporter in reporters {
                group.addTask { await reporter.report(projection, severity: severity, context: context) }
            }
        }
    }

    public func addBreadcrumb(_ breadcrumb: Breadcrumb) async {
        await withTaskGroup(of: Void.self) { group in
            for reporter in reporters {
                group.addTask { await reporter.addBreadcrumb(breadcrumb) }
            }
        }
    }

    public func setUser(_ userID: String?, traits: [String: String]) async {
        await withTaskGroup(of: Void.self) { group in
            for reporter in reporters {
                group.addTask { await reporter.setUser(userID, traits: traits) }
            }
        }
    }

    public func setTag(_ key: String, value: String?) async {
        await withTaskGroup(of: Void.self) { group in
            for reporter in reporters {
                group.addTask { await reporter.setTag(key, value: value) }
            }
        }
    }

    public func clearContext() async {
        await withTaskGroup(of: Void.self) { group in
            for reporter in reporters {
                group.addTask { await reporter.clearContext() }
            }
        }
    }
}

// MARK: - Sendable projection

/// A `Sendable` view of an arbitrary `Error` — snapshots the localized
/// description and the type name so the composite can hand the same value
/// across task boundaries. Adapters bridging to vendor SDKs can inspect
/// ``typeName`` and ``localizedDescription`` for grouping heuristics.
private struct SendableErrorProjection: Error, LocalizedError, Sendable {

    let typeName: String
    let localizedMessage: String

    init(error: any Error) {
        self.typeName = String(reflecting: type(of: error))
        self.localizedMessage = (error as? LocalizedError)?.errorDescription
            ?? error.localizedDescription
    }

    var errorDescription: String? { localizedMessage }
}
