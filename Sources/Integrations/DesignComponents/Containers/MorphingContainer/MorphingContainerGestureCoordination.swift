//
//  MorphingContainerGestureCoordination.swift
//  DesignComponents
//
//  Strategy for how ``MorphingContainer``'s pan gesture coordinates with other
//  gesture recognizers in the expanded content (typically a scroll view).
//

/// How ``MorphingContainer``'s expand/collapse gesture coexists with other
/// gesture recognizers inside the expanded content.
///
/// The default `.yieldToScrollView` keeps the collapse gesture from fighting
/// with scrollable expanded content: a downward drag only starts collapsing the
/// container once the enclosing scroll view has been pulled to its top.
public enum MorphGestureCoordination: Sendable, Equatable {

    /// Yield to `UIScrollView` descendants while they can still scroll upward.
    /// Best when the expanded content scrolls vertically — the container only
    /// collapses once the scroll view is already at the top.
    case yieldToScrollView

    /// Never yield — the collapse gesture wins by default and competes directly
    /// with other gesture recognizers.
    case standalone
}
