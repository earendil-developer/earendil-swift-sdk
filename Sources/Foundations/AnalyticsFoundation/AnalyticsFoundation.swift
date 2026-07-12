import Foundation

/// # AnalyticsFoundation
///
/// A provider-agnostic analytics contract for Apple apps (iOS 26+, Swift 6).
///
/// The library defines *what* an analytics tracker can do — track events,
/// track screens, identify users, honour consent — and provides three
/// ready-to-use implementations:
///
/// - ``NoOpAnalyticsTracker`` for tests, previews, or opted-out runtimes.
/// - ``CompositeAnalyticsTracker`` to fan out one event to N providers.
/// - ``RecordingAnalyticsTracker`` for unit tests that need to introspect
///   the sequence of dispatched events.
///
/// Concrete provider bindings (Mixpanel, Amplitude, Segment, Firebase, ...)
/// are intentionally **not** shipped: they live in each app or in a
/// dedicated adapter package, keeping the core dependency-free.
public enum AnalyticsFoundation {
    /// Semantic version of the library.
    public static let version = "1.0.0"
}
