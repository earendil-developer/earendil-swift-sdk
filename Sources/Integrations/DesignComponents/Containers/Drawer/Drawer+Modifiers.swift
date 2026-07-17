//
//  Drawer+Modifiers.swift
//  DesignComponents
//
//  The `.drawer(_:isPresented:content:)` view modifier — the ergonomic,
//  `.sheet`-shaped entry point — plus chainable configuration modifiers on
//  ``Drawer``. Each configuration modifier returns a new instance with a single
//  field flipped, matching SwiftUI's value-type customization convention.
//

#if canImport(UIKit) && !os(watchOS)
import SwiftUI
import DesignFoundation

/// Where a ``Drawer``'s Liquid Glass sits relative to the main content, set via
/// ``SwiftUICore/View/drawer(_:isPresented:content:)``'s
/// ``DesignComponents/Drawer/drawerGlass(_:placement:)``.
public enum DrawerGlassPlacement: Sendable, Equatable {
    /// The glass is drawn **over** the content, frosting and refracting it as
    /// the drawer reveals (the content blurs behind the material).
    case over
    /// The glass is drawn **under** the content, which stays crisp and sits on
    /// the glass as its material base.
    case under
}

/// How the backdrop behind a ``Drawer`` handles touches — the binary-reveal
/// analogue of `.presentationBackgroundInteraction`.
public enum DrawerBackgroundInteraction: Sendable, Equatable {
    /// System default — the backdrop blocks touches and offers tap-to-dismiss.
    case automatic
    /// The backdrop passes touches through, leaving the content behind live
    /// (and disabling tap-to-dismiss).
    case enabled
    /// The backdrop blocks touches (explicit form of ``automatic``).
    case disabled
}

public extension View {

    /// Reveals a drawer from the given `edge` when `isPresented` is `true`.
    ///
    /// The receiver becomes the main content; the `content` closure builds the
    /// drawer panel. This mirrors the shape of `.sheet(isPresented:content:)`
    /// but the presentation is *inline* — the content slides away from the edge
    /// rather than a modal appearing over it.
    ///
    /// The returned value is a ``Drawer``, so the configuration modifiers
    /// (`drawerSwipeGesture(_:)`, `drawerInteractiveDismissDisabled(_:)`, …)
    /// chain directly:
    ///
    /// ```swift
    /// HomeView()
    ///     .drawer(.trailing, isPresented: $isOpen) { FiltersPanel() }
    ///     .drawerInteractiveDismissDisabled()
    /// ```
    func drawer<Panel: View>(
        _ edge: Edge = .leading,
        isPresented: Binding<Bool>,
        @ViewBuilder content: @escaping () -> Panel
    ) -> Drawer<Panel, Self> {
        Drawer(edge, isOpen: isPresented, drawer: content) { self }
    }

    /// Reveals a drawer bound to an optional `item`: it opens while `item` is
    /// non-`nil` and closes (setting `item` to `nil`) on dismissal. The
    /// `content` closure receives the unwrapped item — the `.sheet(item:)`
    /// shape.
    ///
    /// The last non-`nil` item is retained for the duration of the close
    /// animation, so the panel keeps rendering its data while it slides away
    /// instead of blanking the instant `item` becomes `nil`.
    ///
    /// ```swift
    /// HomeView()
    ///     .drawer(.trailing, item: $selectedFilter) { filter in
    ///         FilterPanel(filter)
    ///     }
    /// ```
    ///
    /// Unlike the `isPresented` form this returns an opaque view, so the
    /// chainable `drawer…` configuration modifiers don't apply here.
    func drawer<Item: Identifiable, Panel: View>(
        _ edge: Edge = .leading,
        item: Binding<Item?>,
        @ViewBuilder content: @escaping (Item) -> Panel
    ) -> some View {
        modifier(ItemDrawerModifier(edge: edge, item: item, panel: content))
    }
}

/// Bridges a `Binding<Item?>` to the `isPresented` ``Drawer``, caching the last
/// non-`nil` item so the panel survives the close animation.
private struct ItemDrawerModifier<Item: Identifiable, Panel: View>: ViewModifier {

    let edge: Edge
    @Binding var item: Item?
    @ViewBuilder let panel: (Item) -> Panel

    @State private var cached: Item?

    func body(content: Content) -> some View {
        content
            .drawer(edge, isPresented: isPresented) {
                // While open, `item` is fresh; while closing it's `nil`, so we
                // fall back to the cached copy until the drawer is hidden.
                if let shown = item ?? cached {
                    panel(shown)
                }
            }
            .onChange(of: item?.id) {
                if let item { cached = item }
            }
    }

    private var isPresented: Binding<Bool> {
        Binding(
            get: { item != nil },
            set: { presented in if !presented { item = nil } }
        )
    }
}

public extension Drawer {

    /// Enables or disables the pan gesture used to reveal the drawer.
    ///
    /// The drawer can still be opened or closed by binding mutation regardless
    /// of this setting.
    func drawerSwipeGesture(_ isEnabled: Bool) -> Self {
        var copy = self
        copy.isSwipeGestureEnabled = isEnabled
        return copy
    }

    /// Controls how the reveal gesture cooperates with other gesture
    /// recognizers (typically scroll views).
    ///
    /// Defaults to ``DrawerGestureCoordination/yieldToScrollView``.
    func drawerGestureCoordination(_ coordination: DrawerGestureCoordination) -> Self {
        var copy = self
        copy.gestureCoordination = coordination
        return copy
    }

    /// Prevents the user from dismissing the drawer via interactive gestures.
    ///
    /// When enabled, the swipe-to-close gesture and the tap-outside-to-close
    /// action are both blocked. Programmatic dismissal via the `isOpen` binding
    /// and the VoiceOver escape action remain functional — escape stays
    /// available as an accessibility escape hatch even when interactive
    /// dismissal is disabled, matching Apple's convention on sheets.
    func drawerInteractiveDismissDisabled(_ disabled: Bool = true) -> Self {
        var copy = self
        copy.isInteractiveDismissDisabled = disabled
        return copy
    }

    /// Overrides the accessibility label announced for the tap-to-dismiss
    /// backdrop. Defaults to `"Close"`.
    func drawerCloseAccessibilityLabel(_ label: LocalizedStringResource) -> Self {
        var copy = self
        copy.closeAccessibilityLabel = label
        return copy
    }

    /// Sets the reveal extent — the drawer's thickness along its axis, in
    /// points. Defaults to `280`.
    func drawerSize(_ size: CGFloat) -> Self {
        var copy = self
        copy.size = size
        return copy
    }

    /// Overrides the corner radius of the revealed surface. When `nil` (the
    /// default) concentric corners are used. Mirrors `.presentationCornerRadius`.
    func drawerCornerRadius(_ radius: CGFloat?) -> Self {
        var copy = self
        copy.cornerRadius = radius
        return copy
    }

    /// Overrides the fill of the revealed surface with any `ShapeStyle`
    /// (a color, gradient, material…). Defaults to the semantic `.background`.
    /// Mirrors `.presentationBackground`.
    func drawerBackground<S: ShapeStyle>(_ style: S) -> Self {
        var copy = self
        copy.backgroundStyle = AnyShapeStyle(style)
        return copy
    }

    /// Replaces the dimming backdrop with **native Liquid Glass**, fading in with
    /// the reveal. `placement` chooses whether the glass sits *over* the content
    /// (frosting and refracting it — ``DrawerGlassPlacement/over``, the default)
    /// or *under* it (the content stays crisp on a glass base —
    /// ``DrawerGlassPlacement/under``).
    ///
    /// Off by default. Because it's the genuine material it composites correctly
    /// with the rest of the UI, unlike a hand-rolled refraction shader. Overrides
    /// ``drawerBackdrop(_:maxOpacity:)`` while set.
    ///
    /// ```swift
    /// HomeView()
    ///     .drawer(.leading, isPresented: $isOpen) { Menu() }
    ///     .drawerGlass()                       // .regular, over the content
    ///     .drawerGlass(.clear, placement: .under)
    /// ```
    func drawerGlass(_ glass: Glass = .regular, placement: DrawerGlassPlacement = .over) -> Self {
        var copy = self
        copy.glass = glass
        copy.glassPlacement = placement
        return copy
    }

    /// Raises the main content into a shadowed sheet floating above the revealed
    /// drawer, using a theme ``DesignFoundation/ElevationToken``. The shadow
    /// appears as the drawer opens (it spills off screen while closed).
    ///
    /// Off by default. Pass a rung of the theme's elevation ladder:
    ///
    /// ```swift
    /// HomeView()
    ///     .drawer(.leading, isPresented: $isOpen) { Menu() }
    ///     .drawerElevation(theme.elevation.lg)
    /// ```
    func drawerElevation(_ token: ElevationToken) -> Self {
        var copy = self
        copy.elevation = token
        return copy
    }

    /// Overrides the dimming backdrop's style and, optionally, its maximum
    /// opacity (reached when fully open).
    ///
    /// By default the backdrop adapts to the color scheme — a dark scrim that
    /// dims in light mode, and a faint light scrim in dark mode. Passing
    /// `maxOpacity` pins a fixed value; leaving it `nil` keeps the adaptive
    /// default.
    func drawerBackdrop<S: ShapeStyle>(_ style: S, maxOpacity: CGFloat? = nil) -> Self {
        var copy = self
        copy.backdropStyle = AnyShapeStyle(style)
        copy.backdropMaxOpacity = maxOpacity
        return copy
    }

    /// Overrides the open/close animation. Defaults to `.interactiveSpring`.
    func drawerAnimation(_ animation: Animation) -> Self {
        var copy = self
        copy.animation = animation
        return copy
    }

    /// Controls whether the backdrop blocks touches or passes them through to
    /// the content behind. Mirrors `.presentationBackgroundInteraction`.
    ///
    /// Defaults to ``DrawerBackgroundInteraction/automatic`` (blocking, with
    /// tap-to-dismiss).
    func drawerBackgroundInteraction(_ interaction: DrawerBackgroundInteraction) -> Self {
        var copy = self
        copy.backgroundInteraction = interaction
        return copy
    }

    /// Registers a callback that fires when the open/close transition animation
    /// *completes*.
    ///
    /// The `isOpen` binding updates at the *start* of the transition, so
    /// `.onChange(of:)` on the binding tells you the intent, not the finished
    /// state. This callback is the correct hook for analytics, VoiceOver
    /// announcements, or deferred work that shouldn't compete with the
    /// animation. It receives the final `isOpen` value.
    func onDrawerTransitionEnd(_ handler: @escaping (Bool) -> Void) -> Self {
        var copy = self
        copy.onTransitionEnd = handler
        return copy
    }
}

#endif
