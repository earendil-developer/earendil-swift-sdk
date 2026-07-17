/// # DesignComponents
///
/// Concrete, reusable SwiftUI views built on top of ``DesignFoundation``.
///
/// This module hosts client-agnostic UI primitives that are theme-driven via
/// the ``DesignTheme`` environment but carry no app-specific logic.
///
/// Components that rely on UIKit gesture APIs (e.g. `UIGestureRecognizer`
/// bridging) are gated with `#if canImport(UIKit) && !os(watchOS)` and are
/// therefore unavailable on macOS and watchOS. Note `canImport(UIKit)` alone is
/// true on watchOS, so the `!os(watchOS)` clause is required: watchOS ships a
/// UIKit module but marks `UIPanGestureRecognizer`/`UIScrollView`/etc. as
/// unavailable.
public enum DesignComponents {
    /// The current DesignComponents package version.
    public static let version = "1.0.0"
}
