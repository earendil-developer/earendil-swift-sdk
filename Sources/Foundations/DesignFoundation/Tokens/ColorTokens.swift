import SwiftUI

/// A single resolved color token. Retains the original hex string so it can be
/// serialized back out or inspected by tooling.
public struct ColorToken: Hashable, Sendable {
    public let hex: String
    public let color: Color

    public init(hex: String, color: Color) {
        self.hex = hex
        self.color = color
    }

    /// Convenience for building a token from a hex literal known at compile
    /// time. Falls back to `.clear` for a malformed literal.
    static func hex(_ hex: String) -> ColorToken {
        ColorToken(hex: hex, color: Color(hex: hex) ?? .clear)
    }
}

/// A semantic color that ships five contrast-safe roles. Callers pick the
/// role that matches their intent rather than picking a single hex and
/// hand-tuning contrast at the call site.
///
/// - `subtle`   — background tint (e.g. banner fill)
/// - `moderate` — border / hover background
/// - `strong`   — text on `subtle` (guaranteed readable pairing)
/// - `solid`    — button fill / accent
/// - `onSolid`  — content painted on top of `solid`
public struct ColorRoles: Sendable, Hashable {
    public let subtle: ColorToken
    public let moderate: ColorToken
    public let strong: ColorToken
    public let solid: ColorToken
    public let onSolid: ColorToken

    public init(subtle: ColorToken, moderate: ColorToken, strong: ColorToken, solid: ColorToken, onSolid: ColorToken) {
        self.subtle = subtle
        self.moderate = moderate
        self.strong = strong
        self.solid = solid
        self.onSolid = onSolid
    }

    /// Build a role set from hex literals.
    static func hex(subtle: String, moderate: String, strong: String, solid: String, onSolid: String) -> ColorRoles {
        ColorRoles(
            subtle: .hex(subtle), moderate: .hex(moderate), strong: .hex(strong),
            solid: .hex(solid), onSolid: .hex(onSolid)
        )
    }

    /// Fill any missing role in `dict` from `fallback`.
    static func from(_ dict: [String: ColorToken]?, fallback: ColorRoles) -> ColorRoles {
        guard let dict else { return fallback }
        return ColorRoles(
            subtle:   dict.value("subtle",   or: fallback.subtle),
            moderate: dict.value("moderate", or: fallback.moderate),
            strong:   dict.value("strong",   or: fallback.strong),
            solid:    dict.value("solid",    or: fallback.solid),
            onSolid:  dict.value("onSolid",  or: fallback.onSolid)
        )
    }
}

/// The full color palette exposed by a theme. Grouped semantically so
/// consumers can express intent (e.g. `theme.colors.text.primary`) rather than
/// referencing raw palette steps.
public struct ColorTokens: Sendable, DesignTokenSection {
    public let brand: BrandColors
    public let neutral: NeutralColors
    public let feedback: FeedbackColors
    public let surface: SurfaceColors
    public let text: TextColors
    public let border: BorderColors

    public init(
        brand: BrandColors,
        neutral: NeutralColors,
        feedback: FeedbackColors,
        surface: SurfaceColors,
        text: TextColors,
        border: BorderColors
    ) {
        self.brand = brand
        self.neutral = neutral
        self.feedback = feedback
        self.surface = surface
        self.text = text
        self.border = border
    }

    // MARK: Decoding

    private enum CodingKeys: String, CodingKey {
        case brand, neutral, feedback, surface, text, border
    }

    private static let roleKeys: Set<String> = ["subtle", "moderate", "strong", "solid", "onSolid"]

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let d = Self.default

        // Brand — a full role set plus any extra named brand colors.
        let brand: BrandColors
        if let dict = try container.decodeIfPresent([String: ColorToken].self, forKey: .brand) {
            brand = BrandColors(
                roles: ColorRoles.from(dict, fallback: d.brand.roles),
                custom: dict.customKeys(excluding: Self.roleKeys)
            )
        } else {
            brand = d.brand
        }

        // Neutral — integer-keyed palette.
        let neutral: NeutralColors
        if let dict = try container.decodeIfPresent([String: ColorToken].self, forKey: .neutral) {
            var palette: [Int: ColorToken] = [:]
            for (key, token) in dict {
                guard let step = Int(key) else {
                    throw DesignFoundationError.invalidValue(
                        path: "colors.neutral.\(key)", reason: "Neutral keys must be integers."
                    )
                }
                palette[step] = token
            }
            neutral = NeutralColors(palette: palette.isEmpty ? d.neutral.palette : palette)
        } else {
            neutral = d.neutral
        }

        // Feedback — each state ships a full role set.
        let feedback: FeedbackColors
        if let dict = try container.decodeIfPresent([String: [String: ColorToken]].self, forKey: .feedback) {
            feedback = FeedbackColors(
                success: ColorRoles.from(dict["success"], fallback: d.feedback.success),
                warning: ColorRoles.from(dict["warning"], fallback: d.feedback.warning),
                error:   ColorRoles.from(dict["error"],   fallback: d.feedback.error),
                info:    ColorRoles.from(dict["info"],    fallback: d.feedback.info)
            )
        } else {
            feedback = d.feedback
        }

        // Surface
        let surface: SurfaceColors
        if let dict = try container.decodeIfPresent([String: ColorToken].self, forKey: .surface) {
            let known: Set<String> = ["primary", "secondary", "tertiary", "inverse"]
            surface = SurfaceColors(
                primary:   dict.value("primary",   or: d.surface.primary),
                secondary: dict.value("secondary", or: d.surface.secondary),
                tertiary:  dict.value("tertiary",  or: d.surface.tertiary),
                inverse:   dict.value("inverse",   or: d.surface.inverse),
                custom: dict.customKeys(excluding: known)
            )
        } else {
            surface = d.surface
        }

        // Text
        let text: TextColors
        if let dict = try container.decodeIfPresent([String: ColorToken].self, forKey: .text) {
            let known: Set<String> = ["primary", "secondary", "tertiary", "inverse", "link"]
            text = TextColors(
                primary:   dict.value("primary",   or: d.text.primary),
                secondary: dict.value("secondary", or: d.text.secondary),
                tertiary:  dict.value("tertiary",  or: d.text.tertiary),
                inverse:   dict.value("inverse",   or: d.text.inverse),
                link:      dict.value("link",      or: d.text.link),
                custom: dict.customKeys(excluding: known)
            )
        } else {
            text = d.text
        }

        // Border
        let border: BorderColors
        if let dict = try container.decodeIfPresent([String: ColorToken].self, forKey: .border) {
            let known: Set<String> = ["primary", "secondary", "focus"]
            border = BorderColors(
                primary:   dict.value("primary",   or: d.border.primary),
                secondary: dict.value("secondary", or: d.border.secondary),
                focus:     dict.value("focus",     or: d.border.focus),
                custom: dict.customKeys(excluding: known)
            )
        } else {
            border = d.border
        }

        self.init(brand: brand, neutral: neutral, feedback: feedback, surface: surface, text: text, border: border)
    }
}

// MARK: - Sub-palettes

public extension ColorTokens {
    /// Primary brand color exposed as a full role set. `custom` supports
    /// additional named brand colors declared in the JSON (e.g. `"accent"`,
    /// `"promotional"`, `"auroraGreen"`).
    struct BrandColors: Sendable {
        public let roles: ColorRoles
        public let custom: [String: ColorToken]

        public init(roles: ColorRoles, custom: [String: ColorToken] = [:]) {
            self.roles = roles
            self.custom = custom
        }

        public var subtle:   ColorToken { roles.subtle }
        public var moderate: ColorToken { roles.moderate }
        public var strong:   ColorToken { roles.strong }
        public var solid:    ColorToken { roles.solid }
        public var onSolid:  ColorToken { roles.onSolid }

        public subscript(name: String) -> ColorToken? { custom[name] }
    }

    /// A numeric grayscale palette, keyed by step (0-1000, typically in
    /// increments of 100). Missing steps return `nil`.
    struct NeutralColors: Sendable {
        public let palette: [Int: ColorToken]

        public init(palette: [Int: ColorToken]) {
            self.palette = palette
        }

        public subscript(step: Int) -> ColorToken? { palette[step] }

        public var white: ColorToken? { palette[0] }
        public var black: ColorToken? { palette[1000] }
    }

    /// Feedback colors: each state ships a full role set so an app can pair
    /// dark text (`strong`) on a light background (`subtle`) without hand-
    /// tuning contrast.
    struct FeedbackColors: Sendable {
        public let success: ColorRoles
        public let warning: ColorRoles
        public let error:   ColorRoles
        public let info:    ColorRoles

        public init(success: ColorRoles, warning: ColorRoles, error: ColorRoles, info: ColorRoles) {
            self.success = success
            self.warning = warning
            self.error = error
            self.info = info
        }
    }

    struct SurfaceColors: Sendable {
        public let primary: ColorToken
        public let secondary: ColorToken
        public let tertiary: ColorToken
        public let inverse: ColorToken
        public let custom: [String: ColorToken]

        public init(primary: ColorToken, secondary: ColorToken, tertiary: ColorToken, inverse: ColorToken, custom: [String: ColorToken] = [:]) {
            self.primary = primary
            self.secondary = secondary
            self.tertiary = tertiary
            self.inverse = inverse
            self.custom = custom
        }

        public subscript(name: String) -> ColorToken? { custom[name] }
    }

    struct TextColors: Sendable {
        public let primary: ColorToken
        public let secondary: ColorToken
        public let tertiary: ColorToken
        public let inverse: ColorToken
        public let link: ColorToken
        public let custom: [String: ColorToken]

        public init(primary: ColorToken, secondary: ColorToken, tertiary: ColorToken, inverse: ColorToken, link: ColorToken, custom: [String: ColorToken] = [:]) {
            self.primary = primary
            self.secondary = secondary
            self.tertiary = tertiary
            self.inverse = inverse
            self.link = link
            self.custom = custom
        }

        public subscript(name: String) -> ColorToken? { custom[name] }
    }

    struct BorderColors: Sendable {
        public let primary: ColorToken
        public let secondary: ColorToken
        public let focus: ColorToken
        public let custom: [String: ColorToken]

        public init(primary: ColorToken, secondary: ColorToken, focus: ColorToken, custom: [String: ColorToken] = [:]) {
            self.primary = primary
            self.secondary = secondary
            self.focus = focus
            self.custom = custom
        }

        public subscript(name: String) -> ColorToken? { custom[name] }
    }
}

// MARK: - Defaults & preview variants

public extension ColorTokens {
    /// The baseline palette — a neutral gray scale with a blue accent,
    /// approximating Apple's default light UI.
    static let `default` = ColorTokens(
        brand: BrandColors(roles: .hex(subtle: "#DBEAFE", moderate: "#93C5FD", strong: "#1E3A8A", solid: "#0066FF", onSolid: "#FFFFFF")),
        neutral: NeutralColors(palette: [
            0: .hex("#FFFFFF"), 50: .hex("#F9FAFB"), 100: .hex("#F3F4F6"), 200: .hex("#E5E7EB"),
            300: .hex("#D1D5DB"), 400: .hex("#9CA3AF"), 500: .hex("#6B7280"), 600: .hex("#4B5563"),
            700: .hex("#374151"), 800: .hex("#1F2937"), 900: .hex("#111827"), 1000: .hex("#000000")
        ]),
        feedback: FeedbackColors(
            success: .hex(subtle: "#D1FAE5", moderate: "#86EFAC", strong: "#065F46", solid: "#22C55E", onSolid: "#052E16"),
            warning: .hex(subtle: "#FEF3C7", moderate: "#FDE68A", strong: "#78350F", solid: "#F59E0B", onSolid: "#431407"),
            error:   .hex(subtle: "#FEE2E2", moderate: "#FCA5A5", strong: "#7F1D1D", solid: "#DC2626", onSolid: "#FFFFFF"),
            info:    .hex(subtle: "#DBEAFE", moderate: "#93C5FD", strong: "#1E3A8A", solid: "#2563EB", onSolid: "#FFFFFF")
        ),
        surface: SurfaceColors(primary: .hex("#FFFFFF"), secondary: .hex("#F9FAFB"), tertiary: .hex("#F3F4F6"), inverse: .hex("#111827")),
        text: TextColors(primary: .hex("#111827"), secondary: .hex("#4B5563"), tertiary: .hex("#9CA3AF"), inverse: .hex("#FFFFFF"), link: .hex("#0066FF")),
        border: BorderColors(primary: .hex("#E5E7EB"), secondary: .hex("#D1D5DB"), focus: .hex("#0066FF"))
    )

    /// An indigo accent on the baseline neutral scale — handy for previews.
    static let indigo = ColorTokens.default.accented(
        brand: .hex(subtle: "#E0E7FF", moderate: "#A5B4FC", strong: "#312E81", solid: "#4F46E5", onSolid: "#FFFFFF"),
        link: .hex("#4F46E5")
    )

    /// A forest-green accent on the baseline neutral scale — handy for previews.
    static let forest = ColorTokens.default.accented(
        brand: .hex(subtle: "#DCFCE7", moderate: "#86EFAC", strong: "#14532D", solid: "#16A34A", onSolid: "#FFFFFF"),
        link: .hex("#16A34A")
    )

    /// A dark palette with a violet accent — handy for previewing dark surfaces.
    static let midnight = ColorTokens(
        brand: BrandColors(roles: .hex(subtle: "#312E81", moderate: "#4338CA", strong: "#C7D2FE", solid: "#818CF8", onSolid: "#0B0F14")),
        neutral: NeutralColors(palette: [
            0: .hex("#000000"), 50: .hex("#0B0F14"), 100: .hex("#111827"), 200: .hex("#1F2937"),
            300: .hex("#374151"), 400: .hex("#4B5563"), 500: .hex("#6B7280"), 600: .hex("#9CA3AF"),
            700: .hex("#D1D5DB"), 800: .hex("#E5E7EB"), 900: .hex("#F3F4F6"), 1000: .hex("#FFFFFF")
        ]),
        feedback: FeedbackColors(
            success: .hex(subtle: "#064E3B", moderate: "#065F46", strong: "#6EE7B7", solid: "#34D399", onSolid: "#022C22"),
            warning: .hex(subtle: "#78350F", moderate: "#92400E", strong: "#FCD34D", solid: "#FBBF24", onSolid: "#431407"),
            error:   .hex(subtle: "#7F1D1D", moderate: "#991B1B", strong: "#FCA5A5", solid: "#F87171", onSolid: "#450A0A"),
            info:    .hex(subtle: "#1E3A8A", moderate: "#1E40AF", strong: "#93C5FD", solid: "#60A5FA", onSolid: "#172554")
        ),
        surface: SurfaceColors(primary: .hex("#0B0F14"), secondary: .hex("#111827"), tertiary: .hex("#1F2937"), inverse: .hex("#FFFFFF")),
        text: TextColors(primary: .hex("#F9FAFB"), secondary: .hex("#D1D5DB"), tertiary: .hex("#9CA3AF"), inverse: .hex("#111827"), link: .hex("#818CF8")),
        border: BorderColors(primary: .hex("#374151"), secondary: .hex("#4B5563"), focus: .hex("#818CF8"))
    )

    /// Returns a copy with the brand role set (and matching link / focus)
    /// swapped, keeping every other color. Used to spin up accent variants
    /// without duplicating the whole palette.
    func accented(brand roles: ColorRoles, link: ColorToken) -> ColorTokens {
        ColorTokens(
            brand: BrandColors(roles: roles, custom: brand.custom),
            neutral: neutral,
            feedback: feedback,
            surface: surface,
            text: TextColors(primary: text.primary, secondary: text.secondary, tertiary: text.tertiary, inverse: text.inverse, link: link, custom: text.custom),
            border: BorderColors(primary: border.primary, secondary: border.secondary, focus: link, custom: border.custom)
        )
    }
}
