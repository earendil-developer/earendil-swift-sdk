//
//  DrawerGestureCoordination.swift
//  DesignComponents
//
//  Strategy for how ``Drawer``'s pan gesture coordinates with other gesture
//  recognizers in the view hierarchy (typically scroll views).
//

/// How ``Drawer``'s reveal gesture coexists with other gesture recognizers in
/// the view hierarchy.
///
/// The default `.yieldToScrollView` keeps the reveal gesture from fighting with
/// scrollable content: the drawer only takes over when the enclosing scroll
/// view has nothing left to scroll toward the drawer's edge.
public enum DrawerGestureCoordination: Sendable, Equatable {

    /// Yield to `UIScrollView` descendants while they can still scroll toward
    /// the drawer's edge. Best when the content area contains paging or
    /// scrollable views along the same axis.
    case yieldToScrollView

    /// Never yield — the drawer gesture wins by default and competes directly
    /// with other gesture recognizers.
    case standalone
}
