import Foundation

/// # FeatureFlagsFoundation
///
/// A provider-agnostic contract for reading feature flag values.
///
/// The same white-label story as ``AnalyticsFoundation`` and
/// ``ErrorReportingFoundation``: the library defines *what* a flags
/// provider can do (read typed values, refresh its cache), and each app
/// wires whichever backend it prefers (LaunchDarkly, PostHog, Firebase
/// Remote Config, a bundled JSON, or a custom HTTP endpoint).
///
/// The library ships three implementations:
/// - ``NoOpFeatureFlagsProvider`` — always returns `nil`, letting default
///   values flow through unchanged.
/// - ``InMemoryFeatureFlagsProvider`` — an actor-backed store, ideal for
///   tests, previews, and the debug menu.
/// - ``CompositeFeatureFlagsProvider`` — a waterfall that asks providers
///   in order until one has a value.
///
/// Typed keys via ``FeatureFlag`` give call sites compile-time safety:
/// the default value lives next to the key definition, so there is no
/// stringly-typed fallback logic sprinkled through the codebase.
public enum FeatureFlagsFoundation {
    public static let version = "1.0.0"
}
