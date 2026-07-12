/// # DesignComponents
///
/// Concrete, reusable SwiftUI views built on top of ``DesignFoundation``.
///
/// This module hosts client-agnostic UI primitives that are theme-driven via
/// the ``DesignTheme`` environment but carry no app-specific logic.
///
/// Components that rely on UIKit-only APIs (e.g. `UIGestureRecognizer` bridging)
/// are gated with `#if canImport(UIKit)` and are therefore unavailable on
/// platforms without UIKit (macOS, watchOS).
public enum DesignComponents {
    /// The current DesignComponents package version.
    public static let version = "1.0.0"
}
