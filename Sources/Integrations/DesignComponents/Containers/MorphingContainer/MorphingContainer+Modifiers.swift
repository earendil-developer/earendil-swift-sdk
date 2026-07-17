//
//  MorphingContainer+Modifiers.swift
//  DesignComponents
//
//  The `.morphingContainer(isExpanded:minimized:expanded:)` view modifier — the
//  ergonomic, overlay-shaped entry point — plus chainable configuration
//  modifiers on ``MorphingContainer``. Each configuration modifier returns a new
//  instance with a single field flipped, matching SwiftUI's value-type
//  customization convention.
//

#if canImport(UIKit) && !os(watchOS)
import SwiftUI
import DesignFoundation

public extension View {

    /// Overlays a morphing container on the receiver, presenting a floating
    /// miniature that expands to a full-bleed screen (and back) with a drag.
    ///
    /// The receiver becomes the app content behind the container; the
    /// `minimized` closure builds the persistent floating bar and `expanded`
    /// builds the full-screen presentation. This mirrors the shape of
    /// `.overlay` but adds the drag-to-morph physics and a `Binding<Bool>` for
    /// the expanded state.
    ///
    /// The returned value is a ``MorphingContainer``, so the configuration
    /// modifiers (`morphingContainerMiniHeight(_:)`,
    /// `morphingContainerBackground(_:)`, …) chain directly:
    ///
    /// ```swift
    /// TabBarView()
    ///     .morphingContainer(isExpanded: $isPlayerOpen) {
    ///         MiniNowPlayingBar()
    ///     } expanded: {
    ///         NowPlayingScreen()
    ///     }
    ///     .morphingContainerMiniHeight(72)
    ///     .morphingContainerBackground(.thinMaterial)
    /// ```
    func morphingContainer<Minimized: View, Expanded: View>(
        isExpanded: Binding<Bool>,
        @ViewBuilder minimized: @escaping () -> Minimized,
        @ViewBuilder expanded: @escaping () -> Expanded
    ) -> MorphingContainer<Minimized, Expanded, Self> {
        MorphingContainer(isExpanded: isExpanded, minimized: minimized, expanded: expanded) { self }
    }
}

public extension MorphingContainer {

    /// Enables or disables the pan gesture used to expand and collapse the
    /// container.
    ///
    /// The container can still be expanded or collapsed by binding mutation
    /// regardless of this setting (and the collapsed bar's tap-to-expand stays
    /// active).
    func morphingContainerSwipeGesture(_ isEnabled: Bool) -> Self {
        var copy = self
        copy.isSwipeGestureEnabled = isEnabled
        return copy
    }

    /// Controls how the collapse gesture cooperates with other gesture
    /// recognizers in the expanded content (typically a scroll view).
    ///
    /// Defaults to ``MorphGestureCoordination/yieldToScrollView``.
    func morphingContainerGestureCoordination(_ coordination: MorphGestureCoordination) -> Self {
        var copy = self
        copy.gestureCoordination = coordination
        return copy
    }

    /// Sets the height of the floating miniature bar, in points. Defaults to
    /// `64`.
    func morphingContainerMiniHeight(_ height: CGFloat) -> Self {
        var copy = self
        copy.miniHeight = height
        return copy
    }

    /// Sets how far the floating miniature is inset from the screen edges — the
    /// horizontal gap on each side and the gap above the bottom safe area, in
    /// points. Default to `8` each.
    func morphingContainerInsets(horizontal: CGFloat, bottom: CGFloat) -> Self {
        var copy = self
        copy.horizontalInset = horizontal
        copy.bottomInset = bottom
        return copy
    }

    /// Overrides the surface's corner radius at each end of the morph — the
    /// floating miniature and the full-bleed expanded state.
    ///
    /// The default `expanded` is `nil`, which makes the expanded corners
    /// **concentric with the display** — the surface reads the container's
    /// corner radius (`GeometryProxy.containerCornerInsets`) and morphs toward
    /// it, so at full height it hugs the screen corners exactly and collapses to
    /// square edges on hardware that has them. Pass an explicit value to pin a
    /// fixed radius instead. `mini` defaults to `16`.
    func morphingContainerCornerRadius(mini: CGFloat, expanded: CGFloat? = nil) -> Self {
        var copy = self
        copy.miniCornerRadius = mini
        copy.expandedCornerRadius = expanded
        return copy
    }

    /// Overrides the fill of the surface with any `ShapeStyle` (a color,
    /// gradient, material…). Defaults to the semantic `.background`.
    func morphingContainerBackground<S: ShapeStyle>(_ style: S) -> Self {
        var copy = self
        copy.backgroundStyle = AnyShapeStyle(style)
        return copy
    }

    /// Overrides the surface's float shadow with a theme
    /// ``DesignFoundation/ElevationToken``. The shadow still fades out as the
    /// surface grows to full screen. Defaults to a neutral built-in shadow.
    ///
    /// ```swift
    /// content.morphingContainer(isExpanded: $open) { … } expanded: { … }
    ///     .morphingContainerElevation(theme.elevation.lg)
    /// ```
    func morphingContainerElevation(_ token: ElevationToken) -> Self {
        var copy = self
        copy.elevation = token
        return copy
    }

    /// Overrides the expand/collapse animation. Defaults to `.interactiveSpring`.
    func morphingContainerAnimation(_ animation: Animation) -> Self {
        var copy = self
        copy.animation = animation
        return copy
    }

    /// Registers a callback that fires when the expand/collapse transition
    /// animation *completes*.
    ///
    /// The `isExpanded` binding updates at the *start* of the transition, so
    /// `.onChange(of:)` on the binding tells you the intent, not the finished
    /// state. This callback is the correct hook for analytics or deferred work
    /// that shouldn't compete with the animation. It receives the final
    /// `isExpanded` value.
    func onMorphingContainerTransitionEnd(_ handler: @escaping (Bool) -> Void) -> Self {
        var copy = self
        copy.onTransitionEnd = handler
        return copy
    }
}

#endif
