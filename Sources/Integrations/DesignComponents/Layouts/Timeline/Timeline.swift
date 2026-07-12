//
//  Timeline.swift
//  DesignComponents
//
//  A rail of events — a dot per entry, connected by a line — laid out along a
//  vertical or horizontal axis, with fully custom item content and markers.
//

import SwiftUI
import DesignFoundation

/// Which edge a vertical timeline's content sits on — naming the **edge the
/// content sits on** (the rail takes the other side) — or `alternate` for a
/// centred zig-zag.
///
/// ```swift
/// Timeline { … }.timelineVerticalArrangement(.leading)   // content on the left (default)
/// Timeline { … }.timelineVerticalArrangement(.trailing)  // content on the right
/// Timeline { … }.timelineVerticalArrangement(.alternate) // zig-zag
/// ```
public enum TimelineVerticalArrangement: Sendable, Hashable { case leading, alternate, trailing }

/// Which edge a horizontal timeline's content sits on — naming the **edge the
/// content sits on** (the rail takes the other side) — or `alternate` for a
/// centred zig-zag.
///
/// ```swift
/// Timeline { … }.timelineHorizontalArrangement(.top)       // content on top (default)
/// Timeline { … }.timelineHorizontalArrangement(.bottom)    // content on the bottom
/// Timeline { … }.timelineHorizontalArrangement(.alternate) // zig-zag
/// ```
public enum TimelineHorizontalArrangement: Sendable, Hashable { case top, alternate, bottom }

/// The resolved cross-axis side the layout code reasons about (content start /
/// end of the cross axis, or centred for the zig-zag).
enum TimelineSide: Sendable, Hashable { case start, end, center }

/// Where the marker sits along the axis, relative to its item's content.
public enum TimelineMarkerAlignment: Sendable, Hashable {
    /// At the start of the content — the top (vertical) or leading edge
    /// (horizontal). The default.
    case start
    /// Centered on the content along the axis.
    case center
}

/// One entry in a ``Timeline``: its content, and an optional custom marker
/// (the node on the rail). When no marker is supplied a themed dot is drawn.
///
/// Built the way `GridRow` cells are — you hand it arbitrary views:
///
/// ```swift
/// TimelineItem { Text("Shipped") }
/// TimelineItem { OrderCard(order) } marker: { Image(systemName: "shippingbox.fill") }
/// TimelineItem(marker: { Circle().fill(.green) }) { Text("Delivered") }
/// ```
public struct TimelineItem {
    // Deferred so a `lazy` timeline only builds the views for on-screen rows —
    // the item array is cheap (just these closures), never a wall of `AnyView`.
    let content: () -> AnyView
    let marker: (() -> AnyView)?
    // Overrides for the connector drawn *after* this item (toward the next).
    var connectorFill: AnyShapeStyle?
    var connectorDash: [CGFloat]?

    public init<Content: View>(@ViewBuilder content: @escaping () -> Content) {
        self.content = { AnyView(content()) }
        self.marker = nil
    }

    public init<Content: View, Marker: View>(
        @ViewBuilder content: @escaping () -> Content,
        @ViewBuilder marker: @escaping () -> Marker
    ) {
        self.content = { AnyView(content()) }
        self.marker = { AnyView(marker()) }
    }

    public init<Marker: View, Content: View>(
        @ViewBuilder marker: @escaping () -> Marker,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.marker = { AnyView(marker()) }
        self.content = { AnyView(content()) }
    }

    /// Styles the rail segment that runs from this item to the next — the way
    /// to build "completed vs. upcoming" progress rails, per-segment colors, or
    /// a dashed gap. Has no effect on the last item (no following segment).
    ///
    /// ```swift
    /// TimelineItem { Text("Shipped") }.connector(.green)          // solid green
    /// TimelineItem { Text("Pending") }.connector(.secondary, dash: [3, 4])
    /// ```
    public func connector<S: ShapeStyle>(_ fill: S, dash: [CGFloat]? = nil) -> TimelineItem {
        var copy = self
        copy.connectorFill = AnyShapeStyle(fill)
        copy.connectorDash = dash
        return copy
    }
}

/// Collects ``TimelineItem`` values — including from `for` loops and `if`s —
/// into the timeline, mirroring SwiftUI's own view builders.
@resultBuilder
public enum TimelineBuilder {
    public static func buildExpression(_ item: TimelineItem) -> [TimelineItem] { [item] }
    public static func buildBlock(_ parts: [TimelineItem]...) -> [TimelineItem] { parts.flatMap { $0 } }
    public static func buildArray(_ parts: [[TimelineItem]]) -> [TimelineItem] { parts.flatMap { $0 } }
    public static func buildOptional(_ part: [TimelineItem]?) -> [TimelineItem] { part ?? [] }
    public static func buildEither(first: [TimelineItem]) -> [TimelineItem] { first }
    public static func buildEither(second: [TimelineItem]) -> [TimelineItem] { second }
}

/// A timeline: a connected rail of markers with custom content beside each node,
/// running vertically or horizontally.
///
/// The rail (the connecting line) and the default dot markers are theme-driven;
/// every item supplies its own content and, optionally, its own marker. It's the
/// ``Grid``-shaped API — declare items in a builder, arrange with `axis` and
/// `alignment` — with no per-item bookkeeping.
///
/// ```swift
/// Timeline {
///     TimelineItem { StepView("Ordered", done: true) }
///     TimelineItem { StepView("Shipped", done: true) }
///     TimelineItem {
///         StepView("Out for delivery")
///     } marker: {
///         Circle().strokeBorder(lineWidth: 2)
///     }
/// }
/// ```
public struct Timeline: View {

    private let spacing: CGFloat?
    private let lazy: Bool
    private let items: [TimelineItem]

    // Axis + content side — set via the `timelineVerticalArrangement(_:)` /
    // `timelineHorizontalArrangement(_:)` modifiers. Default: a vertical rail on
    // the leading edge.
    var axis: Axis = .vertical
    var side: TimelineSide = .end
    // Stable identities for the data-driven path (nil → index-based, for the
    // static builder). Used so `ForEach` diffs and animates rows correctly.
    private let ids: [AnyHashable]?

    // Rail styling — overridable via the chainable `timelineLine…` modifiers.
    var lineWidth: CGFloat = 2
    var lineStyle: AnyShapeStyle? = nil        // nil → theme border.primary
    var lineDash: [CGFloat] = []               // empty → solid
    var lineCap: CGLineCap = .butt
    var markerAlignment: TimelineMarkerAlignment = .start
    var contentSpacing: CGFloat? = nil         // nil → theme.spacing.md

    // Default node styling — used for items without a custom marker.
    var nodeShape: AnyShape = AnyShape(Circle())
    var nodeFill: AnyShapeStyle? = nil         // nil → theme brand.solid
    var nodeSize: CGFloat = 12

    // When true, every item is sized to the largest one along the axis (equal
    // widths for horizontal, equal heights for vertical) — evenly spaced nodes
    // without hand-set frames.
    var uniformItems: Bool = false

    @Environment(\.designTheme) private var theme
    @State private var markerExtents: [Int: CGFloat] = [:]
    @State private var itemExtents: [Int: CGSize] = [:]

    /// Creates a timeline. Defaults to a vertical rail on the leading edge;
    /// change axis/side with ``vertical(_:)`` / ``horizontal(_:)``.
    ///
    /// - Parameters:
    ///   - spacing: Gap between consecutive entries. Defaults to
    ///     ``SpacingTokens/lg``.
    ///   - lazy: When `true`, rows render lazily (`LazyVStack`/`LazyHStack`) —
    ///     use it inside a `ScrollView` for long timelines. Defaults to `false`.
    public init(
        spacing: CGFloat? = nil,
        lazy: Bool = false,
        @TimelineBuilder items: () -> [TimelineItem]
    ) {
        self.init(spacing: spacing, lazy: lazy, items: items(), ids: nil)
    }

    /// Data-driven timeline with a themed default marker per element — the
    /// `List`/`ForEach` shape.
    ///
    /// ```swift
    /// Timeline(events) { event in EventRow(event) }
    /// ```
    public init<Data: RandomAccessCollection, Content: View>(
        _ data: Data,
        spacing: CGFloat? = nil,
        lazy: Bool = false,
        @ViewBuilder content: @escaping (Data.Element) -> Content
    ) where Data.Element: Identifiable {
        self.init(
            spacing: spacing, lazy: lazy,
            items: data.map { element in TimelineItem { content(element) } },
            ids: data.map { AnyHashable($0.id) }
        )
    }

    /// Data-driven timeline with a custom marker per element.
    ///
    /// ```swift
    /// Timeline(events) { event in
    ///     EventRow(event)
    /// } marker: { event in
    ///     Avatar(event.author)
    /// }
    /// ```
    public init<Data: RandomAccessCollection, Content: View, Marker: View>(
        _ data: Data,
        spacing: CGFloat? = nil,
        lazy: Bool = false,
        @ViewBuilder content: @escaping (Data.Element) -> Content,
        @ViewBuilder marker: @escaping (Data.Element) -> Marker
    ) where Data.Element: Identifiable {
        self.init(
            spacing: spacing, lazy: lazy,
            items: data.map { element in
                TimelineItem { content(element) } marker: { marker(element) }
            },
            ids: data.map { AnyHashable($0.id) }
        )
    }

    private init(
        spacing: CGFloat?,
        lazy: Bool,
        items: [TimelineItem],
        ids: [AnyHashable]?
    ) {
        self.spacing = spacing
        self.lazy = lazy
        self.items = items
        self.ids = ids
    }

    public var body: some View {
        let itemSpacing = spacing ?? theme.spacing.lg
        let gap = contentSpacing ?? theme.spacing.md

        switch axis {
        case .vertical:
            if lazy {
                LazyVStack(alignment: .leading, spacing: 0) { verticalRows(itemSpacing, gap) }
            } else {
                VStack(alignment: .leading, spacing: 0) { verticalRows(itemSpacing, gap) }
            }
        case .horizontal:
            let cross: VerticalAlignment = switch side {
            case .start: .bottom   // content on top → align rails (at the bottom)
            case .end: .top        // content below → align rails (at the top)
            case .center: .center
            }
            if lazy {
                LazyHStack(alignment: cross, spacing: 0) { horizontalColumns(itemSpacing, gap) }
            } else {
                HStack(alignment: cross, spacing: 0) { horizontalColumns(itemSpacing, gap) }
            }
        }
    }

    /// A row's stable identity + its index, so `ForEach` can diff on the data's
    /// own id (when data-driven) while the builders still address items by index.
    private struct Row: Identifiable { let id: AnyHashable; let index: Int }

    private var rows: [Row] {
        items.indices.map { Row(id: ids?[$0] ?? AnyHashable($0), index: $0) }
    }

    private func verticalRows(_ itemSpacing: CGFloat, _ gap: CGFloat) -> some View {
        ForEach(rows) { row in
            verticalRow(row.index, itemSpacing: itemSpacing, gap: gap)
        }
    }

    private func horizontalColumns(_ itemSpacing: CGFloat, _ gap: CGFloat) -> some View {
        ForEach(rows) { row in
            horizontalColumn(row.index, itemSpacing: itemSpacing, gap: gap)
        }
    }

    // MARK: Vertical

    @ViewBuilder
    private func verticalRow(_ index: Int, itemSpacing: CGFloat, gap: CGFloat) -> some View {
        let isLast = index == items.count - 1
        let rail = verticalRail(index, isLast: isLast)
        let cross: VerticalAlignment = markerAlignment == .center ? .center : .top

        HStack(alignment: cross, spacing: gap) {
            switch side {
            case .start:
                verticalContent(index, isLast: isLast, align: .trailing, itemSpacing: itemSpacing)
                rail
            case .end:
                rail
                verticalContent(index, isLast: isLast, align: .leading, itemSpacing: itemSpacing)
            case .center:
                // Zig-zag: even items lead (left), odd items trail (right). The
                // empty half is an equal-width spacer so the rail stays centred.
                let onLeading = index.isMultiple(of: 2)
                if onLeading {
                    verticalContent(index, isLast: isLast, align: .trailing, itemSpacing: itemSpacing)
                } else {
                    Color.clear.frame(maxWidth: .infinity)
                }
                rail
                if onLeading {
                    Color.clear.frame(maxWidth: .infinity)
                } else {
                    verticalContent(index, isLast: isLast, align: .leading, itemSpacing: itemSpacing)
                }
            }
        }
    }

    private func verticalContent(_ index: Int, isLast: Bool, align: Alignment, itemSpacing: CGFloat) -> some View {
        measured(index)
            .frame(height: uniformItems ? maxItemHeight : nil)
            .frame(maxWidth: .infinity, alignment: align)
            .padding(.bottom, isLast ? 0 : itemSpacing)
    }

    private func verticalRail(_ index: Int, isLast: Bool) -> some View {
        VStack(spacing: 0) {
            // Top half belongs to the connector from the previous item.
            if markerAlignment == .center {
                verticalSegment(connectorIndex: index - 1)
            }
            marker(for: index)
            // Bottom half is this item's own connector.
            verticalSegment(connectorIndex: isLast ? nil : index)
        }
        .frame(width: lane)   // constant-width lane keeps the rail perfectly straight
    }

    @ViewBuilder
    private func verticalSegment(connectorIndex: Int?) -> some View {
        Group {
            if let connectorIndex, connectorIndex >= 0 {
                RailLine(axis: .vertical)
                    .stroke(connectorFill(connectorIndex), style: connectorStroke(connectorIndex))
            } else {
                Color.clear
            }
        }
        .frame(width: lineWidth)
        .frame(maxHeight: .infinity)
        .accessibilityHidden(true)
    }

    // MARK: Horizontal

    @ViewBuilder
    private func horizontalColumn(_ index: Int, itemSpacing: CGFloat, gap: CGFloat) -> some View {
        let isLast = index == items.count - 1
        let rail = horizontalRail(index, isLast: isLast)
        let cross: HorizontalAlignment = markerAlignment == .center ? .center : .leading

        VStack(alignment: cross, spacing: gap) {
            switch side {
            case .start:
                horizontalContent(index, isLast: isLast, itemSpacing: itemSpacing)
                rail
            case .end:
                rail
                horizontalContent(index, isLast: isLast, itemSpacing: itemSpacing)
            case .center:
                // Zig-zag: even items above the rail, odd below. The vacant side
                // holds a hidden copy of the content so both halves are equal —
                // the rail lands at the column's vertical centre, and the HStack's
                // `.center` alignment then lines every rail up on one axis. (A
                // flexible spacer can't be used here: the cross axis is unbounded
                // in a horizontal layout and would stretch without limit.)
                let content = horizontalContent(index, isLast: isLast, itemSpacing: itemSpacing)
                let onTop = index.isMultiple(of: 2)
                if onTop { content } else { content.hidden() }
                rail
                if onTop { content.hidden() } else { content }
            }
        }
    }

    private func horizontalContent(_ index: Int, isLast: Bool, itemSpacing: CGFloat) -> some View {
        measured(index)
            .frame(width: uniformItems ? maxItemWidth : nil, alignment: .leading)
            .padding(.trailing, isLast ? 0 : itemSpacing)
    }

    /// The item content, with a hidden natural-size probe behind it so
    /// ``uniformItems`` can size every item to the largest. The probe is
    /// `fixedSize`, so it reports the content's intrinsic size and never feeds
    /// back on the uniform frame applied around it.
    @ViewBuilder
    private func measured(_ index: Int) -> some View {
        if uniformItems {
            items[index].content()
                .background(
                    items[index].content()
                        .fixedSize()
                        .hidden()
                        .onGeometryChange(for: CGSize.self) { $0.size } action: { itemExtents[index] = $0 }
                )
        } else {
            items[index].content()
        }
    }

    private var maxItemWidth: CGFloat? { itemExtents.values.map(\.width).max() }
    private var maxItemHeight: CGFloat? { itemExtents.values.map(\.height).max() }

    private func horizontalRail(_ index: Int, isLast: Bool) -> some View {
        HStack(spacing: 0) {
            if markerAlignment == .center {
                horizontalSegment(connectorIndex: index - 1)
            }
            marker(for: index)
            horizontalSegment(connectorIndex: isLast ? nil : index)
        }
        .frame(height: lane)   // constant-height lane keeps the rail perfectly straight
    }

    @ViewBuilder
    private func horizontalSegment(connectorIndex: Int?) -> some View {
        Group {
            if let connectorIndex, connectorIndex >= 0 {
                RailLine(axis: .horizontal)
                    .stroke(connectorFill(connectorIndex), style: connectorStroke(connectorIndex))
            } else {
                Color.clear
            }
        }
        .frame(height: lineWidth)
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }

    /// Fill for the connector that follows item `index` — the item's override,
    /// else the rail's global style.
    private func connectorFill(_ index: Int) -> AnyShapeStyle {
        items[index].connectorFill ?? resolvedLineStyle
    }

    /// Stroke for the connector that follows item `index` — per-item dash if set,
    /// else the global dash. Width and cap stay global.
    private func connectorStroke(_ index: Int) -> StrokeStyle {
        StrokeStyle(lineWidth: lineWidth, lineCap: lineCap, dash: items[index].connectorDash ?? lineDash)
    }

    // MARK: Marker

    /// Every marker sits in a lane as wide (vertical) / tall (horizontal) as the
    /// largest marker, so the rail — centered in that lane — is a straight line
    /// no matter how the markers differ in size. Without this, per-row marker
    /// widths would shift each segment sideways and connectors wouldn't line up.
    private var lane: CGFloat? {
        markerExtents.values.max()
    }

    private func marker(for index: Int) -> some View {
        markerBody(for: index)
            .onGeometryChange(for: CGFloat.self) { proxy in
                axis == .vertical ? proxy.size.width : proxy.size.height
            } action: { markerExtents[index] = $0 }
    }

    @ViewBuilder
    private func markerBody(for index: Int) -> some View {
        if let marker = items[index].marker {
            // A custom marker may carry meaning (a checkmark, a status) — leave
            // it in the accessibility tree; only the default dot is decorative.
            marker()
        } else {
            nodeShape
                .fill(nodeFill ?? AnyShapeStyle(theme.colors.brand.solid.color))
                .frame(width: nodeSize, height: nodeSize)
                .overlay {
                    nodeShape.stroke(theme.colors.surface.primary.color, lineWidth: 2)
                }
                .accessibilityHidden(true)
        }
    }

    private var resolvedLineStyle: AnyShapeStyle {
        lineStyle ?? AnyShapeStyle(theme.colors.border.primary.color)
    }
}

/// The straight connector between two markers — a single line along the axis,
/// stroked with the timeline's rail style.
private struct RailLine: Shape {
    let axis: Axis

    func path(in rect: CGRect) -> Path {
        Path { path in
            switch axis {
            case .vertical:
                path.move(to: CGPoint(x: rect.midX, y: rect.minY))
                path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            case .horizontal:
                path.move(to: CGPoint(x: rect.minX, y: rect.midY))
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            }
        }
    }
}

// MARK: - Layout

public extension Timeline {

    /// Lays the timeline out vertically, with the rail on the given edge — the
    /// `leading` (default) or `trailing` side, or `alternate` for a centred
    /// zig-zag. This is the default axis.
    ///
    /// ```swift
    /// Timeline { … }.timelineVerticalArrangement(.trailing)
    /// Timeline { … }.timelineVerticalArrangement(.alternate)
    /// ```
    func timelineVerticalArrangement(_ arrangement: TimelineVerticalArrangement) -> Timeline {
        var copy = self
        copy.axis = .vertical
        copy.side = switch arrangement {
        case .leading: .start    // content on the leading side
        case .trailing: .end     // content on the trailing side
        case .alternate: .center
        }
        return copy
    }

    /// Lays the timeline out horizontally, with the rail on the given edge — the
    /// `top` (default) or `bottom` side, or `alternate` for a centred zig-zag.
    ///
    /// ```swift
    /// Timeline { … }.timelineHorizontalArrangement(.top)
    /// Timeline { … }.timelineHorizontalArrangement(.alternate)
    /// ```
    func timelineHorizontalArrangement(_ arrangement: TimelineHorizontalArrangement) -> Timeline {
        var copy = self
        copy.axis = .horizontal
        copy.side = switch arrangement {
        case .top: .start        // content on top
        case .bottom: .end       // content on the bottom
        case .alternate: .center
        }
        return copy
    }
}

// MARK: - Rail styling

public extension Timeline {

    /// Sets the thickness of the connecting rail, in points. Defaults to `2`.
    func timelineLineWidth(_ width: CGFloat) -> Timeline {
        var copy = self
        copy.lineWidth = width
        return copy
    }

    /// Sets the rail's fill with any `ShapeStyle` — a color, gradient, or
    /// material. Defaults to the theme's `border.primary`.
    ///
    /// ```swift
    /// Timeline { … }
    ///     .timelineLineStyle(.linearGradient(colors: [.purple, .blue],
    ///                                        startPoint: .top, endPoint: .bottom))
    /// ```
    func timelineLineStyle<S: ShapeStyle>(_ style: S) -> Timeline {
        var copy = self
        copy.lineStyle = AnyShapeStyle(style)
        return copy
    }

    /// Draws the rail as a dashed line. `pattern` is the on/off dash lengths;
    /// `cap` shapes the dash ends (`.round` for pills, `.butt` for hard edges).
    ///
    /// ```swift
    /// Timeline { … }.timelineLineDash([2, 6])   // dotted
    /// ```
    func timelineLineDash(_ pattern: [CGFloat], cap: CGLineCap = .round) -> Timeline {
        var copy = self
        copy.lineDash = pattern
        copy.lineCap = cap
        return copy
    }

    /// Positions the marker along the axis relative to its content — at the
    /// `start` (default) or `center` of the entry.
    func timelineMarkerAlignment(_ alignment: TimelineMarkerAlignment) -> Timeline {
        var copy = self
        copy.markerAlignment = alignment
        return copy
    }

    /// Sets the gap between the rail and the item content, in points. Defaults
    /// to ``SpacingTokens/md``.
    func timelineContentSpacing(_ spacing: CGFloat) -> Timeline {
        var copy = self
        copy.contentSpacing = spacing
        return copy
    }

    /// Sets the shape of the default marker (used for items without a custom
    /// one). Defaults to a `Circle`.
    ///
    /// ```swift
    /// Timeline { … }.timelineNodeShape(.rect(cornerRadius: 3))
    /// ```
    func timelineNodeShape(_ shape: some Shape) -> Timeline {
        var copy = self
        copy.nodeShape = AnyShape(shape)
        return copy
    }

    /// Sets the fill of the default marker with any `ShapeStyle`. Defaults to
    /// the theme's `brand.solid`.
    func timelineNodeFill<S: ShapeStyle>(_ fill: S) -> Timeline {
        var copy = self
        copy.nodeFill = AnyShapeStyle(fill)
        return copy
    }

    /// Sets the diameter of the default marker, in points. Defaults to `12`.
    func timelineNodeSize(_ size: CGFloat) -> Timeline {
        var copy = self
        copy.nodeSize = size
        return copy
    }

    /// Sizes every item to the largest one along the axis — equal widths on a
    /// horizontal timeline, equal heights on a vertical one. Nodes end up evenly
    /// spaced without hand-set frames, which is especially handy horizontally.
    ///
    /// - Note: This measures every item, so combine it with a bounded set — not
    ///   with `lazy` over a very large collection, where only on-screen items are
    ///   measured and the shared size would shift while scrolling.
    func timelineUniformItems(_ enabled: Bool = true) -> Timeline {
        var copy = self
        copy.uniformItems = enabled
        return copy
    }
}
