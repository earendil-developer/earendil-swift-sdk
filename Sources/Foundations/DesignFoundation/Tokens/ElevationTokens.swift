import SwiftUI

/// A single elevation level, expressed as a SwiftUI-compatible drop shadow
/// plus an optional Material-3-style surface tint.
///
/// In light themes, the drop shadow does the heavy lifting. In dark themes a
/// black shadow on a dark surface is invisible, so an additional `surfaceTint`
/// overlay progressively brightens the elevated surface — the mental model is
/// that light travels *through* the elevation. Set `surfaceTintOpacity` to a
/// low value for `sm` and increase it up to `xl` for a natural ladder.
public struct ElevationToken: Sendable, Hashable, Decodable {
    public let color: Color
    public let opacity: Double
    public let radius: CGFloat
    public let offsetX: CGFloat
    public let offsetY: CGFloat
    /// Optional color layered on top of the surface at this elevation. `nil`
    /// means no tint — typical for light themes where the shadow alone is
    /// enough.
    public let surfaceTint: Color?
    /// Opacity of the surface tint overlay. Ignored when `surfaceTint` is nil.
    public let surfaceTintOpacity: Double

    public init(
        color: Color,
        opacity: Double,
        radius: CGFloat,
        offsetX: CGFloat,
        offsetY: CGFloat,
        surfaceTint: Color? = nil,
        surfaceTintOpacity: Double = 0
    ) {
        self.color = color
        self.opacity = opacity
        self.radius = radius
        self.offsetX = offsetX
        self.offsetY = offsetY
        self.surfaceTint = surfaceTint
        self.surfaceTintOpacity = surfaceTintOpacity
    }

    /// The color pre-multiplied by the token's opacity, ready to be passed to
    /// `View.shadow(color:radius:x:y:)`.
    public var shadowColor: Color { color.opacity(opacity) }

    /// Pre-multiplied tint color, or `nil` when no surface tint is defined.
    public var resolvedSurfaceTint: Color? {
        surfaceTint.map { $0.opacity(surfaceTintOpacity) }
    }

    // MARK: Decoding

    private enum CodingKeys: String, CodingKey {
        case color, opacity, radius, x, y, surfaceTint, surfaceTintOpacity
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            color: try container.decodeIfPresent(ColorToken.self, forKey: .color)?.color ?? .black,
            opacity: try container.decodeIfPresent(Double.self, forKey: .opacity) ?? 0.15,
            radius: try container.decodeIfPresent(CGFloat.self, forKey: .radius) ?? 0,
            offsetX: try container.decodeIfPresent(CGFloat.self, forKey: .x) ?? 0,
            offsetY: try container.decodeIfPresent(CGFloat.self, forKey: .y) ?? 0,
            surfaceTint: try container.decodeIfPresent(ColorToken.self, forKey: .surfaceTint)?.color,
            surfaceTintOpacity: try container.decodeIfPresent(Double.self, forKey: .surfaceTintOpacity) ?? 0
        )
    }
}

/// The full elevation ladder for a theme.
public struct ElevationTokens: Sendable, Hashable, DesignTokenSection {
    public let none: ElevationToken
    public let sm: ElevationToken
    public let md: ElevationToken
    public let lg: ElevationToken
    public let xl: ElevationToken
    public let custom: [String: ElevationToken]

    public init(
        none: ElevationToken,
        sm: ElevationToken,
        md: ElevationToken,
        lg: ElevationToken,
        xl: ElevationToken,
        custom: [String: ElevationToken] = [:]
    ) {
        self.none = none
        self.sm = sm
        self.md = md
        self.lg = lg
        self.xl = xl
        self.custom = custom
    }

    public subscript(name: String) -> ElevationToken? { custom[name] }

    // MARK: Decoding

    private static let knownKeys: Set<String> = ["none", "sm", "md", "lg", "xl"]

    public init(from decoder: Decoder) throws {
        let dict = try [String: ElevationToken](from: decoder)
        let d = Self.default
        self.init(
            none: dict.value("none", or: d.none),
            sm:   dict.value("sm",   or: d.sm),
            md:   dict.value("md",   or: d.md),
            lg:   dict.value("lg",   or: d.lg),
            xl:   dict.value("xl",   or: d.xl),
            custom: dict.customKeys(excluding: Self.knownKeys)
        )
    }

    public static let `default` = ElevationTokens(
        none: .init(color: .black, opacity: 0, radius: 0, offsetX: 0, offsetY: 0),
        sm:   .init(color: .black, opacity: 0.05, radius: 2, offsetX: 0, offsetY: 1),
        md:   .init(color: .black, opacity: 0.10, radius: 6, offsetX: 0, offsetY: 2),
        lg:   .init(color: .black, opacity: 0.15, radius: 15, offsetX: 0, offsetY: 8),
        xl:   .init(color: .black, opacity: 0.20, radius: 25, offsetX: 0, offsetY: 20)
    )
}
