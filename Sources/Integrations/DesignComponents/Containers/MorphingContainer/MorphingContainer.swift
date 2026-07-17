//
//  MorphingContainer.swift
//  DesignComponents
//
//  A two-size container that morphs a full-bleed presentation into a floating
//  miniature with a downward drag, and back with an upward drag or a tap.
//  UIKit-only (uses `UIGestureRecognizerRepresentable`).
//

#if canImport(UIKit) && !os(watchOS)
import SwiftUI
import DesignFoundation

/// A container that presents a single surface at two sizes — a full-bleed
/// **expanded** state and a small **minimized** state floating above the bottom
/// safe area — and morphs between them.
///
/// This is the interaction popularised by the Apple Music "now playing" screen:
/// the expanded view is dragged *downward* to collapse into a persistent mini
/// bar, and the mini bar is dragged *upward* (or tapped) to expand again. The
/// surface's frame, corner radius and content cross-fade all interpolate
/// continuously with the drag, and the intermediate value is published via
/// ``SwiftUICore/EnvironmentValues/morphProgress`` so the two content closures
/// can animate in lock-step.
///
/// Prefer the ``SwiftUICore/View/morphingContainer(isExpanded:minimized:expanded:)``
/// modifier for the common case, where the receiver is the app content behind
/// the container:
///
/// ```swift
/// LibraryView()
///     .morphingContainer(isExpanded: $isPlayerOpen) {
///         MiniNowPlayingBar()
///     } expanded: {
///         NowPlayingScreen()
///     }
/// ```
///
/// ## Placement
///
/// The minimized bar anchors to the **bottom safe area of wherever the modifier
/// is applied**, so *where you attach it decides what it floats above*. Attach
/// it **inside** the content that owns the bottom chrome you want it to clear —
/// e.g. inside a `Tab`'s content, so the tab bar counts as bottom safe-area inset
/// and the bar floats above it rather than covering it. Attaching it *around* a
/// whole `TabView` anchors it to the screen's home indicator instead, so it
/// overlaps the tab bar:
///
/// ```swift
/// TabView {
///     Tab("Music", systemImage: "music.note") {
///         LibraryView()
///             .morphingContainer(isExpanded: $isPlayerOpen) { … } expanded: { … }
///     }
/// }
/// ```
///
/// The container draws its surface above its content, so any sheet or `drawer`
/// that should sit **above** the mini bar must be applied *after* (outside) the
/// container; anything applied before (inside) is covered by it.
///
/// `MorphingContainer` is purely behavioural — it carries no design opinion.
/// The two content closures supply every pixel of the player; the container
/// only owns the geometry, the drag physics and a neutral surface (a
/// `.background` fill with concentric-ish rounded corners and a soft float
/// shadow). All of that is overridable via the `morphingContainer…` modifiers.
public struct MorphingContainer<Minimized: View, Expanded: View, Content: View>: View {

    var isSwipeGestureEnabled: Bool = true
    var gestureCoordination: MorphGestureCoordination = .yieldToScrollView
    var animation: Animation = .interactiveSpring
    var onTransitionEnd: ((Bool) -> Void)? = nil

    // Neutral, overridable presentation defaults.
    var miniHeight: CGFloat = 64
    var horizontalInset: CGFloat = 8
    var bottomInset: CGFloat = 8
    var miniCornerRadius: CGFloat = 16
    var expandedCornerRadius: CGFloat? = nil   // nil → concentric with the display
    var backgroundStyle: AnyShapeStyle = AnyShapeStyle(.background)
    var elevation: ElevationToken? = nil       // nil → neutral built-in float shadow

    @Binding var isExpanded: Bool

    @ViewBuilder var minimizedContent: () -> Minimized
    @ViewBuilder var expandedContent: () -> Expanded
    @ViewBuilder var content: () -> Content

    @State private var state: MorphState
    @State private var gestureStartWasExpanded: Bool = false
    @State private var haptics: Bool = false
    @State private var safeArea: EdgeInsets = EdgeInsets()

    public init(
        isExpanded: Binding<Bool>,
        @ViewBuilder minimized: @escaping () -> Minimized,
        @ViewBuilder expanded: @escaping () -> Expanded,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self._isExpanded = isExpanded
        self.minimizedContent = minimized
        self.expandedContent = expanded
        self.content = content
        self._state = State(initialValue: isExpanded.wrappedValue ? .expanded : .minimized)
    }

    public var body: some View {
        ZStack {
            content()

            // A transparent full-screen reader that positions the surface. It
            // ignores the safe area so its bounds cover the whole display —
            // required both for the edge-to-edge expanded frame and for
            // `containerCornerInsets` to report the screen's corner radius (a
            // safe-area-inset reader's corners don't overlap the bezel, so they
            // read as zero). Its empty area has no hit target, so touches fall
            // through to `content` everywhere except the surface itself.
            GeometryReader { proxy in
                surfaceLayer(in: geometry(for: proxy))
            }
            .ignoresSafeArea()
        }
        // The reader above reports zero safe-area insets (it ignores them), so
        // capture the real device insets from the safe-area-respecting root.
        .onGeometryChange(for: EdgeInsets.self) { proxy in
            proxy.safeAreaInsets
        } action: { newValue in
            safeArea = newValue
        }
        .sensoryFeedback(.impact(weight: .light), trigger: haptics)
        .onChange(of: isExpanded) { _, newValue in
            withAnimation(animation) {
                state = newValue ? .expanded : .minimized
            } completion: {
                onTransitionEnd?(newValue)
            }
            haptics.toggle()
        }
    }

    // MARK: Surface

    @ViewBuilder
    private func surfaceLayer(in geometry: MorphGeometry) -> some View {
        let extent = geometry.extent
        let progress = min(max(state.progress(extent: extent), 0), 1)
        let rect = geometry.frame(at: progress)
        let radius = geometry.cornerRadius(at: progress)

        surface(progress: progress, radius: radius, safeArea: geometry.safeArea)
            .frame(width: rect.width, height: rect.height)
            .offset(x: rect.minX, y: rect.minY)
            .gesture(
                MorphingContainerGesture(
                    isEnabled: isSwipeGestureEnabled,
                    coordination: gestureCoordination,
                    isExpanded: $isExpanded
                ) { gesture in
                    handleGesture(gesture, extent: extent)
                }
            )
    }

    @ViewBuilder
    private func surface(progress: CGFloat, radius: CGFloat, safeArea: EdgeInsets) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)

        shape
            .fill(backgroundStyle)
            .overlay {
                // Expanded content fills the surface, fading in as it grows.
                // The surface bleeds past the device safe area (so backgrounds
                // reach the screen edges), which strips SwiftUI's safe-area
                // context from this manually-positioned view — so we re-inject
                // the device insets, scaled by progress so the chrome tracks the
                // surface as it grows. The expanded view then behaves like a
                // normal full-screen root: bleed with `.ignoresSafeArea()`,
                // controls stay clear of the notch and home indicator.
                expandedContent()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .safeAreaPadding(safeArea.scaled(by: progress))
                    .opacity(progress)
                    .allowsHitTesting(progress > 0.5)
            }
            .overlay(alignment: .top) {
                // Minimized content sits in a bar at the surface's top edge,
                // fading out as the surface grows past it.
                minimizedContent()
                    .frame(height: miniHeight)
                    .frame(maxWidth: .infinity)
                    .opacity(1 - progress)
                    .allowsHitTesting(progress <= 0.5)
            }
            .clipShape(shape)
            .contentShape(shape)
            // Tap the collapsed bar (outside its own controls) to expand.
            .onTapGesture {
                if progress <= 0.5 { isExpanded = true }
            }
            // Soft float shadow that fades away as the surface fills the screen.
            // Uses a theme ``ElevationToken`` when set, else a neutral built-in.
            .shadow(
                color: (elevation?.color ?? .black).opacity((elevation?.opacity ?? 0.18) * (1 - progress)),
                radius: (elevation?.radius ?? 18) * (1 - progress),
                x: (elevation?.offsetX ?? 0) * (1 - progress),
                y: (elevation?.offsetY ?? 8) * (1 - progress)
            )
            .environment(\.morphProgress, progress)
            .accessibilityAddTraits(progress > 0.5 ? .isModal : [])
    }

    private func geometry(for proxy: GeometryProxy) -> MorphGeometry {
        MorphGeometry(
            size: proxy.size,
            safeArea: safeArea,
            miniHeight: miniHeight,
            horizontalInset: horizontalInset,
            bottomInset: bottomInset,
            miniCornerRadius: miniCornerRadius,
            expandedCornerRadius: expandedCornerRadius ?? Self.concentricRadius(for: proxy)
        )
    }

    /// The display's corner radius — the concentric target the expanded surface
    /// morphs toward when no explicit expanded radius is set. Read from the
    /// container so the full-bleed surface hugs the screen corners exactly, the
    /// way `ConcentricRectangle` would if the surface weren't manually
    /// positioned. Resolves to `0` on square-cornered containers (e.g. a Mac
    /// window without controls), matching their edges.
    private static func concentricRadius(for proxy: GeometryProxy) -> CGFloat {
        let insets = proxy.containerCornerInsets
        return max(
            insets.topLeading.width, insets.topTrailing.width,
            insets.bottomLeading.width, insets.bottomTrailing.width
        )
    }

    // MARK: Gesture

    private func handleGesture(_ gesture: UIPanGestureRecognizer, extent: CGFloat) {
        let phase = gesture.state
        let translation = gesture.translation(in: gesture.view)
        let velocity = gesture.velocity(in: gesture.view)
        let transition = MorphTransition(extent: extent)

        if phase == .began {
            gestureStartWasExpanded = isExpanded
        }

        if phase == .began || phase == .changed {
            let startState: MorphState = gestureStartWasExpanded ? .expanded : .minimized
            // Upward drag (negative y) expands.
            let expansionTranslation = -translation.y
            let dragged = transition.draggingOffset(from: startState, translation: expansionTranslation)
            state = .dragging(offset: dragged)
        } else {
            let currentOffset = state.offset(extent: extent)
            let expansionVelocity = -velocity.y
            let settled = transition.settled(offset: currentOffset, velocity: expansionVelocity)
            if settled.isExpanded != isExpanded {
                // Setting the binding triggers `onChange` → animation + haptics.
                isExpanded = settled.isExpanded
            } else {
                withAnimation(animation) { state = settled }
            }
        }
    }
}

#endif
