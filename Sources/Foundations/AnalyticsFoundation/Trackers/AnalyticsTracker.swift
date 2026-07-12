import Foundation

/// The contract every analytics sink must satisfy.
///
/// The protocol is deliberately minimal — it is the *intersection* of
/// features every real-world provider (Mixpanel, Amplitude, Segment,
/// Firebase, PostHog, custom) can implement without contortion. Provider
/// bindings live outside this package: adapters wrap the vendor SDK into
/// an ``AnalyticsTracker`` conformance and expose provider-specific
/// features through the concrete adapter type.
///
/// All methods are `async` so that:
/// - actor-based trackers (``RecordingAnalyticsTracker``) can conform naturally,
/// - the ``CompositeAnalyticsTracker`` can fan out concurrently,
/// - network-backed sinks can await batching/flushing without hidden queues.
///
/// Callers on the main actor typically wrap dispatch in a detached `Task`.
public protocol AnalyticsTracker: Sendable {

    /// Record an event.
    func track(_ event: AnalyticsEvent) async

    /// Record a screen view.
    func screen(_ name: String, properties: AnalyticsProperties) async

    /// Associate subsequent events with a user identity and set traits on them.
    func identify(userID: String, traits: AnalyticsProperties) async

    /// Forget the current identity — invoke on logout or account switch.
    func reset() async

    /// Update the user's tracking consent. Implementations that respect
    /// consent should stop dispatching (or flush + stop) when consent is
    /// not ``AnalyticsConsent/granted``.
    func setConsent(_ consent: AnalyticsConsent) async
}

// MARK: - Ergonomic call sites

public extension AnalyticsTracker {

    /// Convenience for the common `track` call without an event value.
    func track(_ name: String, properties: AnalyticsProperties = [:]) async {
        await track(AnalyticsEvent(name: name, properties: properties))
    }

    /// Convenience `screen` without properties.
    func screen(_ name: String) async {
        await screen(name, properties: [:])
    }

    /// Convenience `identify` without traits.
    func identify(userID: String) async {
        await identify(userID: userID, traits: [:])
    }
}
