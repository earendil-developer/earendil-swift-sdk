import Foundation

/// Fans a single call out to every registered tracker in parallel.
///
/// Providers rarely have interlocking behaviour; running them
/// concurrently is safe and keeps the caller's latency bounded by the
/// slowest sink rather than by the *sum* of their latencies.
///
/// ```swift
/// let tracker = CompositeAnalyticsTracker([
///     MixpanelTracker(token: token),
///     FirebaseTracker(),
///     LoggingAnalyticsTracker(subsystem: "com.acme")
/// ])
/// ```
public struct CompositeAnalyticsTracker: AnalyticsTracker {

    private let trackers: [any AnalyticsTracker]

    public init(_ trackers: [any AnalyticsTracker]) {
        self.trackers = trackers
    }

    public func track(_ event: AnalyticsEvent) async {
        await withTaskGroup(of: Void.self) { group in
            for tracker in trackers {
                group.addTask { await tracker.track(event) }
            }
        }
    }

    public func screen(_ name: String, properties: AnalyticsProperties) async {
        await withTaskGroup(of: Void.self) { group in
            for tracker in trackers {
                group.addTask { await tracker.screen(name, properties: properties) }
            }
        }
    }

    public func identify(userID: String, traits: AnalyticsProperties) async {
        await withTaskGroup(of: Void.self) { group in
            for tracker in trackers {
                group.addTask { await tracker.identify(userID: userID, traits: traits) }
            }
        }
    }

    public func reset() async {
        await withTaskGroup(of: Void.self) { group in
            for tracker in trackers {
                group.addTask { await tracker.reset() }
            }
        }
    }

    public func setConsent(_ consent: AnalyticsConsent) async {
        await withTaskGroup(of: Void.self) { group in
            for tracker in trackers {
                group.addTask { await tracker.setConsent(consent) }
            }
        }
    }
}
