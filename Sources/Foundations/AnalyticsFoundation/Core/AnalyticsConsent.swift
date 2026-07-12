import Foundation

/// The user's current tracking consent state.
///
/// Consent gates dispatch inside tracker implementations that honour it —
/// ``NoOpAnalyticsTracker`` obviously ignores it, but real provider
/// adapters and ``CompositeAnalyticsTracker`` propagate the value so each
/// downstream sink can respect it. The ``unknown`` case exists explicitly
/// (rather than defaulting to `denied`) so apps can distinguish "the user
/// has not been asked yet" from "the user opted out".
public enum AnalyticsConsent: Sendable, Hashable {
    case granted
    case denied
    case unknown
}
