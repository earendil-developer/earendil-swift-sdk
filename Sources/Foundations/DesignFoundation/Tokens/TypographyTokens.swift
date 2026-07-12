import SwiftUI
import CoreGraphics

/// A fully resolved typography instance — family, size, weight, line height
/// and letter spacing — that can be materialised into a `SwiftUI.Font`.
public struct TypographyToken: Sendable, Hashable {
    public let family: String
    public let size: CGFloat
    public let weight: Font.Weight
    public let lineHeight: CGFloat
    public let letterSpacing: CGFloat

    public init(family: String, size: CGFloat, weight: Font.Weight, lineHeight: CGFloat, letterSpacing: CGFloat) {
        self.family = family
        self.size = size
        self.weight = weight
        self.lineHeight = lineHeight
        self.letterSpacing = letterSpacing
    }

    /// The SwiftUI `Font` representation of the token. Recognised sentinel
    /// families produce system fonts with the appropriate design:
    /// `"system"`, `"system-serif"`, `"system-mono"` / `"system-monospaced"`,
    /// `"system-rounded"`. Any other family name is treated as a registered
    /// custom font.
    public var font: Font {
        switch family.lowercased() {
        case "", "system", "system-default":
            return .system(size: size, weight: weight)
        case "system-serif":
            return .system(size: size, weight: weight, design: .serif)
        case "system-mono", "system-monospaced":
            return .system(size: size, weight: weight, design: .monospaced)
        case "system-rounded":
            return .system(size: size, weight: weight, design: .rounded)
        default:
            return Font.custom(family, size: size).weight(weight)
        }
    }
}

/// A typography *style* (e.g. `body`, `headline`) with a default weight and
/// convenience accessors for the standard SwiftUI weight ladder. Each accessor
/// returns a fully resolved `TypographyToken`.
public struct TypographyStyle: Sendable, Hashable {
    public let family: String
    public let size: CGFloat
    public let lineHeight: CGFloat
    public let letterSpacing: CGFloat
    public let defaultWeight: Font.Weight

    public init(family: String, size: CGFloat, lineHeight: CGFloat, letterSpacing: CGFloat, defaultWeight: Font.Weight) {
        self.family = family
        self.size = size
        self.lineHeight = lineHeight
        self.letterSpacing = letterSpacing
        self.defaultWeight = defaultWeight
    }

    public func weight(_ weight: Font.Weight) -> TypographyToken {
        TypographyToken(family: family, size: size, weight: weight, lineHeight: lineHeight, letterSpacing: letterSpacing)
    }

    public var ultraLight: TypographyToken { weight(.ultraLight) }
    public var thin: TypographyToken { weight(.thin) }
    public var light: TypographyToken { weight(.light) }
    public var regular: TypographyToken { weight(.regular) }
    public var medium: TypographyToken { weight(.medium) }
    public var semibold: TypographyToken { weight(.semibold) }
    public var bold: TypographyToken { weight(.bold) }
    public var heavy: TypographyToken { weight(.heavy) }
    public var black: TypographyToken { weight(.black) }

    /// The default token for this style, using `defaultWeight`.
    public var token: TypographyToken { weight(defaultWeight) }
    /// Shorthand for `token.font` — allows `theme.typography.body.font`.
    public var font: Font { token.font }
}

/// All typography styles exposed by a theme.
public struct TypographyTokens: Sendable, DesignTokenSection {
    public let families: [String: String]
    public let titleLarge: TypographyStyle
    public let title: TypographyStyle
    public let headline: TypographyStyle
    public let body: TypographyStyle
    public let callout: TypographyStyle
    public let subheadline: TypographyStyle
    public let footnote: TypographyStyle
    public let caption: TypographyStyle
    public let label: TypographyStyle
    public let custom: [String: TypographyStyle]

    public init(
        families: [String: String],
        titleLarge: TypographyStyle,
        title: TypographyStyle,
        headline: TypographyStyle,
        body: TypographyStyle,
        callout: TypographyStyle,
        subheadline: TypographyStyle,
        footnote: TypographyStyle,
        caption: TypographyStyle,
        label: TypographyStyle,
        custom: [String: TypographyStyle] = [:]
    ) {
        self.families = families
        self.titleLarge = titleLarge
        self.title = title
        self.headline = headline
        self.body = body
        self.callout = callout
        self.subheadline = subheadline
        self.footnote = footnote
        self.caption = caption
        self.label = label
        self.custom = custom
    }

    /// Look up a custom (non-standard) style by name.
    public subscript(styleName: String) -> TypographyStyle? { custom[styleName] }

    // MARK: Decoding

    private enum CodingKeys: String, CodingKey {
        case families, styles
    }

    /// The raw shape of a single typography style in JSON.
    private struct RawStyle: Decodable {
        let family: String?
        let size: CGFloat
        let weight: String?
        let lineHeight: CGFloat?
        let letterSpacing: CGFloat?
    }

    private static let namedStyleKeys: Set<String> = [
        "titleLarge", "title", "headline", "body", "callout",
        "subheadline", "footnote", "caption", "label"
    ]

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let d = Self.default

        let families = try container.decodeIfPresent([String: String].self, forKey: .families) ?? d.families
        let rawStyles = try container.decodeIfPresent([String: RawStyle].self, forKey: .styles) ?? [:]

        func resolve(_ key: String, or fallback: TypographyStyle) -> TypographyStyle {
            guard let raw = rawStyles[key] else { return fallback }
            return Self.build(raw, families: families)
        }

        var custom: [String: TypographyStyle] = [:]
        for (key, raw) in rawStyles where !Self.namedStyleKeys.contains(key) {
            custom[key] = Self.build(raw, families: families)
        }

        self.init(
            families: families,
            titleLarge:  resolve("titleLarge",  or: d.titleLarge),
            title:       resolve("title",       or: d.title),
            headline:    resolve("headline",    or: d.headline),
            body:        resolve("body",        or: d.body),
            callout:     resolve("callout",     or: d.callout),
            subheadline: resolve("subheadline", or: d.subheadline),
            footnote:    resolve("footnote",    or: d.footnote),
            caption:     resolve("caption",     or: d.caption),
            label:       resolve("label",       or: d.label),
            custom: custom
        )
    }

    private static func build(_ raw: RawStyle, families: [String: String]) -> TypographyStyle {
        let requested = raw.family ?? "system"
        let resolvedFamily = families[requested] ?? requested
        return TypographyStyle(
            family: resolvedFamily,
            size: raw.size,
            lineHeight: raw.lineHeight ?? raw.size * 1.2,
            letterSpacing: raw.letterSpacing ?? 0,
            defaultWeight: .designToken(raw.weight)
        )
    }

    public static let `default`: TypographyTokens = {
        func style(_ size: CGFloat, _ weight: Font.Weight, _ line: CGFloat, _ letter: CGFloat = 0) -> TypographyStyle {
            TypographyStyle(family: "system", size: size, lineHeight: line, letterSpacing: letter, defaultWeight: weight)
        }
        return TypographyTokens(
            families: ["sans": "system", "serif": "system-serif", "mono": "system-mono"],
            titleLarge: style(34, .bold, 41, 0.4),
            title: style(28, .bold, 34),
            headline: style(17, .semibold, 22),
            body: style(17, .regular, 22),
            callout: style(16, .regular, 21),
            subheadline: style(15, .regular, 20),
            footnote: style(13, .regular, 18),
            caption: style(12, .regular, 16),
            label: style(13, .medium, 18)
        )
    }()
}
