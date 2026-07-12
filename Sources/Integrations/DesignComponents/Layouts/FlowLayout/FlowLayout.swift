//
//  FlowLayout.swift
//  DesignComponents
//
//  A wrapping layout that flows items left-to-right and onto new lines when
//  they run out of horizontal room — the classic "tags" / "chips" arrangement.
//

import SwiftUI
import DesignFoundation

/// A container that lays its content out in reading order, wrapping to a new
/// line whenever the next item would overflow the available width.
///
/// This is the layout behind tag clouds, chip groups and keyword lists: items
/// keep their intrinsic size and simply flow onto the next line as needed.
/// Like ``ResponsiveStack`` it is a thin ``SwiftUI/Layout`` — it sizes to its
/// content and evaluates each item once.
///
/// Spacing defaults to ``SpacingTokens/sm`` on both axes.
///
/// ```swift
/// FlowLayout {
///     ForEach(tags, id: \.self) { tag in
///         TagChip(tag)
///     }
/// }
/// ```
public struct FlowLayout<Content: View>: View {

    private let spacing: CGFloat?
    private let lineSpacing: CGFloat?
    private let alignment: HorizontalAlignment
    @ViewBuilder private let content: () -> Content

    @Environment(\.designTheme) private var theme

    /// Creates a flow layout.
    ///
    /// - Parameters:
    ///   - spacing: Horizontal gap between items on a line. Defaults to
    ///     ``SpacingTokens/sm``.
    ///   - lineSpacing: Vertical gap between lines. Defaults to `spacing`.
    ///   - alignment: Horizontal alignment of each line within the available
    ///     width. Defaults to `.leading`.
    public init(
        spacing: CGFloat? = nil,
        lineSpacing: CGFloat? = nil,
        alignment: HorizontalAlignment = .leading,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.spacing = spacing
        self.lineSpacing = lineSpacing
        self.alignment = alignment
        self.content = content
    }

    public var body: some View {
        let resolvedSpacing = spacing ?? theme.spacing.sm
        FlowLayoutStrategy(
            spacing: resolvedSpacing,
            lineSpacing: lineSpacing ?? resolvedSpacing,
            alignment: alignment
        ) {
            content()
        }
    }
}

/// The layout backing ``FlowLayout``. All arrangement math lives in the pure,
/// testable ``arrange(sizes:availableWidth:spacing:lineSpacing:alignment:)``.
struct FlowLayoutStrategy: Layout {

    var spacing: CGFloat
    var lineSpacing: CGFloat
    var alignment: HorizontalAlignment

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        return Self.arrange(
            sizes: sizes,
            availableWidth: proposal.width ?? .infinity,
            spacing: spacing,
            lineSpacing: lineSpacing,
            alignment: alignment
        ).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let result = Self.arrange(
            sizes: sizes,
            availableWidth: bounds.width,
            spacing: spacing,
            lineSpacing: lineSpacing,
            alignment: alignment
        )
        for index in subviews.indices {
            let origin = result.offsets[index]
            subviews[index].place(
                at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y),
                anchor: .topLeading,
                proposal: ProposedViewSize(sizes[index])
            )
        }
    }

    /// Computes the flow arrangement: the top-leading offset of every item and
    /// the total size the layout occupies.
    ///
    /// Items are placed left-to-right; an item wraps to a new line when it
    /// would overflow `availableWidth` (unless it is the first on its line, in
    /// which case it stays and may exceed the width). Each finished line is
    /// then shifted according to `alignment`.
    static func arrange(
        sizes: [CGSize],
        availableWidth: CGFloat,
        spacing: CGFloat,
        lineSpacing: CGFloat,
        alignment: HorizontalAlignment
    ) -> (size: CGSize, offsets: [CGPoint]) {
        guard !sizes.isEmpty else { return (.zero, []) }

        var offsets = [CGPoint](repeating: .zero, count: sizes.count)
        var lineRanges: [(range: Range<Int>, width: CGFloat)] = []

        var lineStart = 0
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0
        var contentWidth: CGFloat = 0

        func closeLine(end: Int) {
            let usedWidth = max(0, x - spacing)
            lineRanges.append((lineStart..<end, usedWidth))
            contentWidth = max(contentWidth, usedWidth)
        }

        for index in sizes.indices {
            let size = sizes[index]
            let isFirstOnLine = index == lineStart
            if !isFirstOnLine && x + size.width > availableWidth {
                closeLine(end: index)
                lineStart = index
                x = 0
                y += lineHeight + lineSpacing
                lineHeight = 0
            }
            offsets[index] = CGPoint(x: x, y: y)
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
        closeLine(end: sizes.count)

        // Apply per-line horizontal alignment against the widest line.
        for (range, width) in lineRanges {
            let shift = alignmentShift(lineWidth: width, contentWidth: contentWidth, alignment: alignment)
            guard shift != 0 else { continue }
            for index in range { offsets[index].x += shift }
        }

        return (CGSize(width: contentWidth, height: y + lineHeight), offsets)
    }

    private static func alignmentShift(
        lineWidth: CGFloat,
        contentWidth: CGFloat,
        alignment: HorizontalAlignment
    ) -> CGFloat {
        switch alignment {
        case .center:   (contentWidth - lineWidth) / 2
        case .trailing: contentWidth - lineWidth
        default:        0 // .leading and any custom alignment
        }
    }
}
