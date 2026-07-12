import Foundation

/// An actor-backed tracker that records every dispatched call for later
/// inspection. Purpose-built for unit tests — assertions can await the
/// captured collections without worrying about race conditions.
///
/// ```swift
/// let tracker = RecordingAnalyticsTracker()
/// await feature.performAction(using: tracker)
///
/// let events = await tracker.events
/// #expect(events.map(\.name) == ["signup_started", "signup_completed"])
/// ```
public actor RecordingAnalyticsTracker: AnalyticsTracker {

    /// Snapshot of a screen call.
    public struct ScreenCall: Sendable, Hashable {
        public let name: String
        public let properties: AnalyticsProperties
    }

    /// Snapshot of an identify call.
    public struct IdentifyCall: Sendable, Hashable {
        public let userID: String
        public let traits: AnalyticsProperties
    }

    public private(set) var events: [AnalyticsEvent] = []
    public private(set) var screens: [ScreenCall] = []
    public private(set) var identifies: [IdentifyCall] = []
    public private(set) var resetCount: Int = 0
    public private(set) var consent: AnalyticsConsent = .unknown

    public init() {}

    public func track(_ event: AnalyticsEvent) async {
        events.append(event)
    }

    public func screen(_ name: String, properties: AnalyticsProperties) async {
        screens.append(ScreenCall(name: name, properties: properties))
    }

    public func identify(userID: String, traits: AnalyticsProperties) async {
        identifies.append(IdentifyCall(userID: userID, traits: traits))
    }

    public func reset() async {
        resetCount += 1
    }

    public func setConsent(_ consent: AnalyticsConsent) async {
        self.consent = consent
    }

    /// Clear every recorded call — useful between test cases sharing a
    /// long-lived recorder.
    public func clear() {
        events.removeAll()
        screens.removeAll()
        identifies.removeAll()
        resetCount = 0
        consent = .unknown
    }
}
