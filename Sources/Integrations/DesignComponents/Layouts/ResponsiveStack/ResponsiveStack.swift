//
//  ResponsiveStack.swift
//  DesignComponents
//
//  A stack that lays its content out horizontally when there is room and
//  falls back to a vertical arrangement when the row no longer fits.
//

import SwiftUI
import DesignFoundation

/// A container that arranges its content in a row while it fits the available
/// width, and in a column once it no longer does.
///
/// The switch is **automatic and content-driven**: the stack measures the row's
/// ideal width and drops to a column as soon as that width exceeds what the
/// parent offers — there is no breakpoint to guess.
///
/// It sizes to its content — there is no greedy `GeometryReader` — because both
/// the measurement and the axis decision happen against the *proposed* width
/// inside a custom ``SwiftUI/Layout``, and the content is evaluated only once
/// (unlike `ViewThatFits`). Inter-item spacing defaults to ``SpacingTokens/md``.
///
/// ```swift
/// ResponsiveStack {
///     Sidebar()
///     Detail()
/// }
/// // Room for the row: [ Sidebar | Detail ]
/// // Too narrow:         Sidebar
/// //                     Detail
/// ```
public struct ResponsiveStack<Content: View>: View {

    private let spacing: CGFloat?
    private let rowAlignment: VerticalAlignment
    private let columnAlignment: HorizontalAlignment
    @ViewBuilder private let content: () -> Content

    @Environment(\.designTheme) private var theme

    /// Creates a responsive stack.
    ///
    /// - Parameters:
    ///   - spacing: The gap between items. Defaults to ``SpacingTokens/md``.
    ///   - rowAlignment: Vertical alignment used while in the horizontal
    ///     arrangement. Defaults to `.center`.
    ///   - columnAlignment: Horizontal alignment used while in the vertical
    ///     arrangement. Defaults to `.center`.
    public init(
        spacing: CGFloat? = nil,
        rowAlignment: VerticalAlignment = .center,
        columnAlignment: HorizontalAlignment = .center,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.spacing = spacing
        self.rowAlignment = rowAlignment
        self.columnAlignment = columnAlignment
        self.content = content
    }

    public var body: some View {
        let resolvedSpacing = spacing ?? theme.spacing.md
        ResponsiveStackLayout(
            row: HStackLayout(alignment: rowAlignment, spacing: resolvedSpacing),
            column: VStackLayout(alignment: columnAlignment, spacing: resolvedSpacing)
        ) {
            content()
        }
    }
}

/// The layout backing ``ResponsiveStack``. It contributes only the axis
/// decision and delegates all sizing/placement math to the native
/// `HStackLayout` / `VStackLayout`, so behaviour matches a plain stack exactly.
struct ResponsiveStackLayout: Layout {

    var row: HStackLayout
    var column: VStackLayout

    struct Cache {
        var row: HStackLayout.Cache
        var column: VStackLayout.Cache
    }

    // The concrete stack types don't surface the `Layout` requirements as
    // members, so every delegation goes through a generic helper where the
    // protocol witnesses resolve correctly.

    func makeCache(subviews: Subviews) -> Cache {
        Cache(
            row: Self.makeCache(row, subviews),
            column: Self.makeCache(column, subviews)
        )
    }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        Self.updateCache(row, &cache.row, subviews)
        Self.updateCache(column, &cache.column, subviews)
    }

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout Cache
    ) -> CGSize {
        switch axis(for: proposal, subviews: subviews, cache: &cache) {
        case .horizontal:
            Self.sizeThatFits(row, proposal, subviews, &cache.row)
        case .vertical:
            Self.sizeThatFits(column, proposal, subviews, &cache.column)
        }
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout Cache
    ) {
        switch axis(for: proposal, subviews: subviews, cache: &cache) {
        case .horizontal:
            Self.placeSubviews(row, bounds, proposal, subviews, &cache.row)
        case .vertical:
            Self.placeSubviews(column, bounds, proposal, subviews, &cache.column)
        }
    }

    /// Resolves the axis for a proposal by comparing the available width with
    /// the row's own ideal width.
    private func axis(
        for proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout Cache
    ) -> Axis {
        let minimumRowWidth = Self.sizeThatFits(row, .unspecified, subviews, &cache.row).width
        return Self.resolvedAxis(availableWidth: proposal.width, minimumRowWidth: minimumRowWidth)
    }

    private static func makeCache<L: Layout>(_ layout: L, _ subviews: Subviews) -> L.Cache
    where L.Subviews == Subviews {
        layout.makeCache(subviews: subviews)
    }

    private static func updateCache<L: Layout>(_ layout: L, _ cache: inout L.Cache, _ subviews: Subviews)
    where L.Subviews == Subviews {
        layout.updateCache(&cache, subviews: subviews)
    }

    private static func sizeThatFits<L: Layout>(
        _ layout: L, _ proposal: ProposedViewSize, _ subviews: Subviews, _ cache: inout L.Cache
    ) -> CGSize where L.Subviews == Subviews {
        layout.sizeThatFits(proposal: proposal, subviews: subviews, cache: &cache)
    }

    private static func placeSubviews<L: Layout>(
        _ layout: L, _ bounds: CGRect, _ proposal: ProposedViewSize, _ subviews: Subviews, _ cache: inout L.Cache
    ) where L.Subviews == Subviews {
        layout.placeSubviews(in: bounds, proposal: proposal, subviews: subviews, cache: &cache)
    }

    /// The arrangement axis for a given proposed width.
    ///
    /// `minimumRowWidth` is the row's measured ideal width. When the available
    /// width falls below it, the stack drops to a column.
    ///
    /// An unknown (`nil`) or unbounded (`.infinity`) proposal — as offered by,
    /// say, a horizontally scrollable parent — falls back to `.horizontal`
    /// rather than collapsing into a column.
    static func resolvedAxis(availableWidth: CGFloat?, minimumRowWidth: CGFloat) -> Axis {
        guard let width = availableWidth, width.isFinite else { return .horizontal }
        return width < minimumRowWidth ? .vertical : .horizontal
    }
}
