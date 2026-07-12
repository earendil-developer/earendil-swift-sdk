//
//  MosaicLayout.swift
//  DesignComponents
//
//  A masonry ("mosaic") layout: fixed columns, variable item heights, each
//  item dropped into the currently shortest column to minimise gaps.
//

import SwiftUI
import DesignFoundation

/// A masonry container that packs variable-height items into a fixed number of
/// equal-width columns — the Pinterest-style mosaic.
///
/// Items keep their natural height (measured against the computed column width)
/// and each one is placed into whichever column is currently shortest, so the
/// columns stay balanced and gaps are minimised. Like the other layouts here it
/// is a thin ``SwiftUI/Layout`` that sizes to its content and measures each
/// item once.
///
/// A mosaic needs a bounded width (place it in a vertical `ScrollView`, not a
/// horizontal one). Column *count* is explicit — it's the defining parameter of
/// a mosaic — while column *width* is derived automatically. Spacing defaults to
/// ``SpacingTokens/md`` on both axes.
///
/// ```swift
/// ScrollView {
///     MosaicLayout(columns: 3) {
///         ForEach(photos) { PhotoCard($0) }
///     }
/// }
/// ```
public struct MosaicLayout<Content: View>: View {

    private let columns: Int
    private let spacing: CGFloat?
    private let lineSpacing: CGFloat?
    @ViewBuilder private let content: () -> Content

    @Environment(\.designTheme) private var theme

    /// Creates a mosaic layout.
    ///
    /// - Parameters:
    ///   - columns: The number of columns. Values below 1 are treated as 1.
    ///     Defaults to `2`.
    ///   - spacing: Horizontal gap between columns. Defaults to
    ///     ``SpacingTokens/md``.
    ///   - lineSpacing: Vertical gap between stacked items. Defaults to
    ///     `spacing`.
    public init(
        columns: Int = 2,
        spacing: CGFloat? = nil,
        lineSpacing: CGFloat? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.columns = columns
        self.spacing = spacing
        self.lineSpacing = lineSpacing
        self.content = content
    }

    public var body: some View {
        let resolvedSpacing = spacing ?? theme.spacing.md
        MosaicLayoutStrategy(
            columns: max(1, columns),
            spacing: resolvedSpacing,
            lineSpacing: lineSpacing ?? resolvedSpacing
        ) {
            content()
        }
    }
}

/// The layout backing ``MosaicLayout``. Placement math lives in the pure,
/// testable ``arrange(heights:columns:columnWidth:spacing:lineSpacing:)`` and
/// ``columnWidth(availableWidth:columns:spacing:)``.
struct MosaicLayoutStrategy: Layout {

    var columns: Int
    var spacing: CGFloat
    var lineSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let colWidth = Self.columnWidth(availableWidth: boundedWidth(proposal.width), columns: columns, spacing: spacing)
        let heights = itemHeights(subviews, columnWidth: colWidth)
        return Self.arrange(
            heights: heights,
            columns: columns,
            columnWidth: colWidth,
            spacing: spacing,
            lineSpacing: lineSpacing
        ).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let colWidth = Self.columnWidth(availableWidth: bounds.width, columns: columns, spacing: spacing)
        let heights = itemHeights(subviews, columnWidth: colWidth)
        let result = Self.arrange(
            heights: heights,
            columns: columns,
            columnWidth: colWidth,
            spacing: spacing,
            lineSpacing: lineSpacing
        )
        for index in subviews.indices {
            let origin = result.offsets[index]
            subviews[index].place(
                at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: colWidth, height: heights[index])
            )
        }
    }

    /// Measures each item's natural height when constrained to `columnWidth`.
    private func itemHeights(_ subviews: Subviews, columnWidth: CGFloat) -> [CGFloat] {
        subviews.map { $0.sizeThatFits(ProposedViewSize(width: columnWidth, height: nil)).height }
    }

    /// A mosaic needs a finite width; unbounded proposals collapse to `0`.
    private func boundedWidth(_ width: CGFloat?) -> CGFloat {
        guard let width, width.isFinite else { return 0 }
        return width
    }

    /// The width of a single column for a given available width.
    static func columnWidth(availableWidth: CGFloat, columns: Int, spacing: CGFloat) -> CGFloat {
        let count = max(1, columns)
        let totalSpacing = spacing * CGFloat(count - 1)
        return max(0, (availableWidth - totalSpacing) / CGFloat(count))
    }

    /// Computes the top-leading offset of every item and the total size.
    ///
    /// Each item is dropped into the shortest column (ties break toward the
    /// leading column), which keeps the columns balanced.
    static func arrange(
        heights: [CGFloat],
        columns: Int,
        columnWidth: CGFloat,
        spacing: CGFloat,
        lineSpacing: CGFloat
    ) -> (size: CGSize, offsets: [CGPoint]) {
        let count = max(1, columns)
        guard !heights.isEmpty else { return (.zero, []) }

        var columnBottoms = [CGFloat](repeating: 0, count: count)
        var offsets = [CGPoint]()
        offsets.reserveCapacity(heights.count)

        for height in heights {
            let column = shortestColumn(columnBottoms)
            var y = columnBottoms[column]
            if y > 0 { y += lineSpacing } // gap only between stacked items
            let x = CGFloat(column) * (columnWidth + spacing)
            offsets.append(CGPoint(x: x, y: y))
            columnBottoms[column] = y + height
        }

        let totalWidth = CGFloat(count) * columnWidth + CGFloat(count - 1) * spacing
        let totalHeight = columnBottoms.max() ?? 0
        return (CGSize(width: totalWidth, height: totalHeight), offsets)
    }

    /// Index of the shortest column; ties resolve to the lowest index so equal
    /// columns fill left-to-right.
    private static func shortestColumn(_ bottoms: [CGFloat]) -> Int {
        var best = 0
        for index in bottoms.indices where bottoms[index] < bottoms[best] {
            best = index
        }
        return best
    }
}
