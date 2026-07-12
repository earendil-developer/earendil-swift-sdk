//
//  Marquee.swift
//  DesignComponents
//
//  A single-line "ticker" that scrolls its content horizontally, forever.
//

import SwiftUI
import DesignFoundation

/// A single-line container that scrolls its content horizontally on a seamless,
/// never-ending loop — the classic marquee / news-ticker.
///
/// The scroll is **automatic and only happens when it needs to**: the marquee
/// sizes to its content but never grows wider than the space its parent offers,
/// so it hugs a short label and shows it statically. Only when the parent is too
/// narrow to fit the content does it start rolling. Two copies of the content
/// then trail each other by ``spacing``
/// so the wrap-around is invisible: as the first copy leaves on the leading edge,
/// the second is already sliding into the exact spot it vacated. Anything that
/// spills past the box is clipped, so the marquee never disturbs the surrounding
/// layout. Its height is that of a single line of the content.
///
/// Motion is driven by a `TimelineView`, so it is frame-accurate and pauses on
/// its own whenever the marquee is off screen. *Reduce Motion* is honoured — with
/// that accessibility setting on, the content stays static even when it overflows.
///
/// ```swift
/// Marquee {
///     Text("Breaking news — this line just keeps on rolling …")
/// }
/// .frame(maxWidth: 200) // rolls once it can't fit; hugs the text when it does
/// ```
public struct Marquee<Content: View>: View {

    private let velocity: CGFloat
    private let spacing: CGFloat?
    @ViewBuilder private let content: () -> Content

    @Environment(\.designTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var contentSize: CGSize = .zero
    @State private var containerWidth: CGFloat = 0
    @State private var start = Date()

    /// Creates a marquee.
    ///
    /// - Parameters:
    ///   - velocity: Scroll speed in points per second. Defaults to `40`.
    ///   - spacing: The gap between the trailing edge of the content and the
    ///     start of its repeat. Defaults to ``SpacingTokens/xl``.
    public init(
        velocity: CGFloat = 40,
        spacing: CGFloat? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.velocity = velocity
        self.spacing = spacing
        self.content = content
    }

    public var body: some View {
        let gap = spacing ?? theme.spacing.xl
        let unit = contentSize.width + gap
        // Only roll when the content is genuinely wider than the box it's given.
        let scrolls = !reduceMotion && contentSize.width > containerWidth

        // `Color.clear` is the size anchor: it accepts whatever width the parent
        // proposes (and the measured content height), so the marquee fills the
        // offered space instead of ballooning to its content's natural width. The
        // scrolling track lives in an overlay that is free to overflow, and the
        // final `.clipped()` crops that overflow to the box.
        Color.clear
            // Size to the content, but never past what the parent offers: the
            // width settles at `min(proposedWidth, contentWidth)`. So it hugs a
            // short label and only fills — then scrolls — once the parent is too
            // narrow to show it all.
            .frame(maxWidth: contentSize.width, alignment: .leading)
            .frame(height: contentSize.height)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { containerWidth = $0 }
            .overlay(alignment: .leading) {
                ticker(gap: gap, unit: unit, scrolls: scrolls)
            }
            .clipped()
            .background(alignment: .leading) {
                // Measured at its natural, single-line size — immune to the box's
                // own (derived) width and height, so neither dimension feeds back
                // on itself.
                copy
                    .hidden()
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { contentSize = $0 }
            }
    }

    @ViewBuilder
    private func ticker(gap: CGFloat, unit: CGFloat, scrolls: Bool) -> some View {
        if !scrolls {
            // Fits (or Reduce Motion): a single, static, leading label.
            copy
        } else {
            TimelineView(.animation) { context in
                HStack(spacing: gap) {
                    copy
                    copy
                }
                .offset(x: offset(at: context.date, unit: unit))
            }
        }
    }

    /// One instance of the content, locked to a single line at its natural size
    /// so it is never wrapped or compressed to the container.
    private var copy: some View {
        content()
            .lineLimit(1)
            .fixedSize()
    }

    /// The horizontal offset for a given moment, wrapping within one repeat so
    /// the second copy slides in exactly where the first left off.
    ///
    /// The value lives in `(-unit, 0]` and moves the content leading-ward (to
    /// the left in a left-to-right layout). Elapsed time is measured from the
    /// view's own ``start`` so the arithmetic stays small and precise.
    private func offset(at date: Date, unit: CGFloat) -> CGFloat {
        guard unit > 0 else { return 0 }
        let distance = date.timeIntervalSince(start) * Double(velocity)
        return -CGFloat(distance.truncatingRemainder(dividingBy: Double(unit)))
    }
}
