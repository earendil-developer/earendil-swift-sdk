//
//  Drawer.swift
//  DesignComponents
//
//  An edge-anchored drawer that reveals with a pan gesture from any of the
//  four edges. UIKit-only (uses `UIGestureRecognizerRepresentable`).
//

#if canImport(UIKit) && !os(watchOS)
import SwiftUI
import DesignFoundation

/// A container that reveals a drawer from a screen edge with a pan gesture.
///
/// `Drawer` composes two views — a `drawer` panel and the main `content` — and
/// slides the panel into view as the user swipes from the chosen ``edge``. The
/// main content is pushed away from that edge and dimmed by a tappable
/// backdrop. Consumers observe the open state via a `Binding<Bool>` and, if
/// needed, the intermediate reveal progress via
/// ``SwiftUICore/EnvironmentValues/drawerProgress``.
///
/// Prefer the ``SwiftUICore/View/drawer(_:isPresented:content:)`` modifier for
/// the common case; use this container directly when it reads better:
///
/// ```swift
/// Drawer(.leading, isOpen: $isMenuOpen) {
///     MenuContent()
/// } content: {
///     HomeView()
/// }
/// ```
///
/// `Drawer` is purely behavioural — it carries no design opinion. Its defaults
/// are neutral (280 pt extent, a color-scheme-adaptive dimming backdrop — a
/// dark scrim in light mode, a faint light one in dark — the system interactive
/// spring) and every visual is overridable via the `drawer…` modifiers, so an
/// app or design system layers its own styling on top rather than the component
/// reaching into one.
public struct Drawer<DrawerContent: View, Content: View>: View {

    var edge: Edge = .leading
    var isSwipeGestureEnabled: Bool = true
    var gestureCoordination: DrawerGestureCoordination = .yieldToScrollView
    var isInteractiveDismissDisabled: Bool = false
    var closeAccessibilityLabel: LocalizedStringResource = "Close"
    var onTransitionEnd: ((Bool) -> Void)? = nil

    // Neutral, overridable presentation defaults.
    var size: CGFloat = 280
    var cornerRadius: CGFloat? = nil
    var backgroundStyle: AnyShapeStyle = AnyShapeStyle(.background)
    var glass: Glass? = nil                        // nil → no Liquid Glass
    var glassPlacement: DrawerGlassPlacement = .over
    var elevation: ElevationToken? = nil           // nil → no shadow
    var backdropStyle: AnyShapeStyle? = nil        // nil → black
    var backdropMaxOpacity: CGFloat? = nil         // nil → color-scheme-adaptive
    var backgroundInteraction: DrawerBackgroundInteraction = .automatic
    var animation: Animation = .interactiveSpring

    @Binding var isOpen: Bool

    @ViewBuilder var drawerContent: () -> DrawerContent
    @ViewBuilder var content: () -> Content

    @State private var state: DrawerState
    @State private var gestureStartWasOpen: Bool = false
    @State private var haptics: Bool = false

    @Environment(\.colorScheme) private var colorScheme

    public init(
        _ edge: Edge = .leading,
        isOpen: Binding<Bool>,
        @ViewBuilder drawer: @escaping () -> DrawerContent,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.edge = edge
        self._isOpen = isOpen
        self.drawerContent = drawer
        self.content = content
        self._state = State(initialValue: isOpen.wrappedValue ? .open : .closed)
    }

    private var offset: CGFloat { state.offset(extent: size) }
    private var progress: CGFloat { state.progress(extent: size) }

    public var body: some View {
        ZStack(alignment: edge.drawerAlignment) {
            drawerPanel

            contentSurface
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(.rect)
        .gesture(
            DrawerGesture(
                edge: edge,
                isEnabled: isSwipeGestureEnabled && !isInteractiveDismissDisabled,
                coordination: gestureCoordination,
                isExpanded: $isOpen
            ) { gesture in
                handleGesture(gesture)
            }
        )
        .sensoryFeedback(.impact(weight: .light), trigger: haptics)
        .accessibilityAction(.escape) {
            // Escape stays available even when dismiss is disabled — it's the
            // accessibility escape hatch, not an "interactive" gesture.
            if isOpen { isOpen = false }
        }
        .onChange(of: isOpen) { _, newValue in
            withAnimation(animation) {
                state = newValue ? .open : .closed
            } completion: {
                onTransitionEnd?(newValue)
            }
            haptics.toggle()
        }
    }

    // MARK: Pieces

    /// The pushed-away main content: its shape, backdrop, mask and offset. With
    /// ``drawerElevation(_:)`` it casts a theme shadow so it reads as a raised
    /// sheet floating above the revealed drawer. The shadow only shows once the
    /// content's edge clears the screen, i.e. as the drawer opens.
    @ViewBuilder
    private var contentSurface: some View {
        let surface = mainContent
            .background { contentBase }
            .overlay { backdrop }
            .mask {
                backgroundShape
                    .ignoresSafeArea()
            }
            .compositingGroup()
            .offset(edge.contentTranslation(reveal: offset))

        if let elevation {
            surface.elevation(elevation)
        } else {
            surface
        }
    }

    @ViewBuilder
    private var drawerPanel: some View {
        let panel = drawerContent()
            .opacity(progress)
            .scaleEffect(0.95 + (0.05 * progress))
            .environment(\.drawerProgress, progress)
            .accessibilityHidden(!isOpen)
            .accessibilityAddTraits(isOpen ? .isModal : [])

        switch edge.drawerAxis {
        case .horizontal: panel.frame(width: size).frame(maxHeight: .infinity)
        case .vertical:   panel.frame(height: size).frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private var mainContent: some View {
        let view = content().environment(\.drawerProgress, progress)
        switch edge.drawerAxis {
        case .horizontal: view.containerRelativeFrame(.horizontal).frame(maxHeight: .infinity)
        case .vertical:   view.containerRelativeFrame(.vertical).frame(maxWidth: .infinity)
        }
    }

    /// Default veil colour: a dark scrim in light mode (dims), and a light
    /// scrim in dark mode (a faint lift rather than more black-on-black).
    private var resolvedBackdropStyle: AnyShapeStyle {
        backdropStyle ?? AnyShapeStyle(colorScheme == .dark ? Color.white : Color.black)
    }

    /// Light mode dims noticeably; dark mode only lifts very slightly.
    private var resolvedBackdropMaxOpacity: CGFloat {
        backdropMaxOpacity ?? (colorScheme == .dark ? 0.1 : 0.25)
    }

    /// Drawn **under** the content (its background). Native Liquid Glass when
    /// ``drawerGlass(_:placement:)`` uses ``DrawerGlassPlacement/under`` — the
    /// content stays crisp and sits on the glass — otherwise the plain fill.
    @ViewBuilder
    private var contentBase: some View {
        if let glass, glassPlacement == .under {
            glassLayer(glass).opacity(progress)
        } else {
            backgroundShape.fill(backgroundStyle)
        }
    }

    private var backdrop: some View {
        veil
            .ignoresSafeArea()
            .contentShape(.rect)
            .onTapGesture {
                if !isInteractiveDismissDisabled { isOpen = false }
            }
            .allowsHitTesting(progress > 0 && !isInteractiveDismissDisabled && backdropBlocks)
            .accessibilityLabel(Text(closeAccessibilityLabel))
            .accessibilityAddTraits(isInteractiveDismissDisabled ? [] : .isButton)
            .accessibilityHidden(!isOpen || isInteractiveDismissDisabled)
    }

    /// The layer drawn **over** the main content as the drawer reveals. With
    /// ``drawerGlass(_:placement:)`` in ``DrawerGlassPlacement/over`` it is native
    /// Liquid Glass that frosts and refracts the content, fading in with the
    /// reveal; with ``DrawerGlassPlacement/under`` the glass lives behind the
    /// content so nothing is drawn on top; otherwise the plain dimming scrim.
    @ViewBuilder
    private var veil: some View {
        if let glass, glassPlacement == .over {
            glassLayer(glass).opacity(progress)
        } else if glass == nil {
            backgroundShape
                .fill(resolvedBackdropStyle)
                .opacity(progress * resolvedBackdropMaxOpacity)
        } else {
            Color.clear // glass is under the content; keep the tap target only
        }
    }

    /// A clear panel carrying the native Liquid Glass material, shaped to the
    /// drawer surface.
    private func glassLayer(_ glass: Glass) -> some View {
        backgroundShape
            .fill(.clear)
            .glassEffect(glass, in: backgroundShape)
    }

    // MARK: Gesture

    private func handleGesture(_ gesture: UIPanGestureRecognizer) {
        let phase = gesture.state
        let translation = gesture.translation(in: gesture.view)
        let velocity = gesture.velocity(in: gesture.view)
        let translationVector = CGSize(width: translation.x, height: translation.y)
        let velocityVector = CGSize(width: velocity.x, height: velocity.y)
        let transition = DrawerTransition(extent: size)

        if phase == .began {
            gestureStartWasOpen = isOpen
        }

        if phase == .began || phase == .changed {
            let startState: DrawerState = gestureStartWasOpen ? .open : .closed
            let revealTranslation = edge.revealComponent(translationVector)
            let dragged = transition.draggingOffset(from: startState, translation: revealTranslation)
            state = .dragging(offset: dragged)
        } else {
            let currentOffset = state.offset(extent: size)
            let revealVelocity = edge.revealComponent(velocityVector)
            let settled = transition.settled(offset: currentOffset, velocity: revealVelocity)
            if settled.isOpen != isOpen {
                // Setting the binding triggers `onChange` → animation + haptics.
                isOpen = settled.isOpen
            } else {
                withAnimation(animation) { state = settled }
            }
        }
    }

    // MARK: Styling

    /// The shape of the revealed surface: a fixed-radius rounded rectangle when
    /// ``cornerRadius`` is set, otherwise concentric corners.
    private var backgroundShape: AnyShape {
        if let cornerRadius {
            AnyShape(RoundedRectangle(cornerRadius: cornerRadius))
        } else {
            AnyShape(ConcentricRectangle(corners: .concentric, isUniform: true))
        }
    }

    /// Whether the backdrop intercepts touches (and offers tap-to-dismiss).
    /// `false` for pass-through interaction, leaving the content behind live.
    private var backdropBlocks: Bool {
        backgroundInteraction != .enabled
    }
}

#endif
