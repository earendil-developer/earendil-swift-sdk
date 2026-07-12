import SwiftUI

/// Stroke style for a border. SwiftUI does not natively support dashed / dotted
/// strokes on rectangular views, so clients typically translate this to a
/// `StrokeStyle` when drawing themselves.
public enum BorderStyle: String, Sendable, Hashable, Codable {
    case solid
    case dashed
    case dotted
}

/// Border tokens: widths, default color and drawing style.
public struct BorderTokens: Sendable, Hashable, DesignTokenSection {
    public struct Widths: Sendable, Hashable {
        public let none: CGFloat
        public let hairline: CGFloat
        public let thin: CGFloat
        public let medium: CGFloat
        public let thick: CGFloat
        public let custom: [String: CGFloat]

        public init(none: CGFloat, hairline: CGFloat, thin: CGFloat, medium: CGFloat, thick: CGFloat, custom: [String: CGFloat] = [:]) {
            self.none = none
            self.hairline = hairline
            self.thin = thin
            self.medium = medium
            self.thick = thick
            self.custom = custom
        }

        public subscript(name: String) -> CGFloat? { custom[name] }

        static let knownKeys: Set<String> = ["none", "hairline", "thin", "medium", "thick"]

        static func from(_ dict: [String: CGFloat], fallback: Widths) -> Widths {
            Widths(
                none:     dict.value("none",     or: fallback.none),
                hairline: dict.value("hairline", or: fallback.hairline),
                thin:     dict.value("thin",     or: fallback.thin),
                medium:   dict.value("medium",   or: fallback.medium),
                thick:    dict.value("thick",    or: fallback.thick),
                custom: dict.customKeys(excluding: knownKeys)
            )
        }
    }

    public let widths: Widths
    public let style: BorderStyle
    public let defaultColor: Color

    public init(widths: Widths, style: BorderStyle, defaultColor: Color) {
        self.widths = widths
        self.style = style
        self.defaultColor = defaultColor
    }

    // MARK: Decoding

    private enum CodingKeys: String, CodingKey {
        case widths, style, defaultColor
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let d = Self.default
        let rawWidths = try container.decodeIfPresent([String: CGFloat].self, forKey: .widths) ?? [:]
        let color = try container.decodeIfPresent(ColorToken.self, forKey: .defaultColor)?.color ?? d.defaultColor
        self.init(
            widths: Widths.from(rawWidths, fallback: d.widths),
            style: try container.decodeIfPresent(BorderStyle.self, forKey: .style) ?? d.style,
            defaultColor: color
        )
    }

    public static let `default` = BorderTokens(
        widths: .init(none: 0, hairline: 0.5, thin: 1, medium: 2, thick: 4),
        style: .solid,
        defaultColor: Color(hex: "#E5E7EB") ?? .gray
    )
}
