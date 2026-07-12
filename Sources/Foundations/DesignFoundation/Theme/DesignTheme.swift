import SwiftUI

/// The color scheme a theme is designed for. Used by
/// ``DesignThemeCollection`` to auto-select an appropriate theme for a given
/// `SwiftUI.ColorScheme`.
public enum ThemeColorScheme: String, Sendable, Hashable, Codable {
    case light
    case dark
    case unspecified
}

/// A fully resolved, strongly-typed representation of a design theme.
///
/// `DesignTheme` is the primary type client apps interact with: it aggregates
/// every token category and can be injected into the SwiftUI environment via
/// ``SwiftUI/View/designTheme(_:)``.
///
/// Every token section defaults to its own baked-in `.default`, so a theme can
/// be built (or decoded) with only the sections a client actually customises —
/// anything omitted resolves to a sensible baseline rather than failing.
public struct DesignTheme: Sendable, Identifiable, Decodable {
    public let id: String
    public let name: String
    public let colorScheme: ThemeColorScheme
    public let isHighContrast: Bool

    public let colors: ColorTokens
    public let typography: TypographyTokens
    public let spacing: SpacingTokens
    public let radii: RadiusTokens
    public let elevation: ElevationTokens
    public let borders: BorderTokens
    public let motion: MotionTokens
    public let icons: IconTokens
    public let layout: LayoutTokens
    public let zIndex: ZIndexTokens

    public init(
        id: String,
        name: String,
        colorScheme: ThemeColorScheme = .unspecified,
        isHighContrast: Bool = false,
        colors: ColorTokens = .default,
        typography: TypographyTokens = .default,
        spacing: SpacingTokens = .default,
        radii: RadiusTokens = .default,
        elevation: ElevationTokens = .default,
        borders: BorderTokens = .default,
        motion: MotionTokens = .default,
        icons: IconTokens = .default,
        layout: LayoutTokens = .default,
        zIndex: ZIndexTokens = .default
    ) {
        self.id = id
        self.name = name
        self.colorScheme = colorScheme
        self.isHighContrast = isHighContrast
        self.colors = colors
        self.typography = typography
        self.spacing = spacing
        self.radii = radii
        self.elevation = elevation
        self.borders = borders
        self.motion = motion
        self.icons = icons
        self.layout = layout
        self.zIndex = zIndex
    }

    // MARK: Decoding

    /// A theme *variant* in JSON carries only its token sections plus
    /// `highContrast`. Identity (`id`, `name`, `colorScheme`) lives at the file
    /// envelope and is stamped in afterwards via ``stamping(id:name:colorScheme:)``.
    private enum CodingKeys: String, CodingKey {
        case highContrast, colors, typography, spacing, radii, elevation,
             borders, motion, icons, layout, zIndex
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: "",
            name: "",
            colorScheme: .unspecified,
            isHighContrast: try container.decodeIfPresent(Bool.self, forKey: .highContrast) ?? false,
            colors: try container.decodeIfPresent(ColorTokens.self, forKey: .colors) ?? .default,
            typography: try container.decodeIfPresent(TypographyTokens.self, forKey: .typography) ?? .default,
            spacing: try container.decodeIfPresent(SpacingTokens.self, forKey: .spacing) ?? .default,
            radii: try container.decodeIfPresent(RadiusTokens.self, forKey: .radii) ?? .default,
            elevation: try container.decodeIfPresent(ElevationTokens.self, forKey: .elevation) ?? .default,
            borders: try container.decodeIfPresent(BorderTokens.self, forKey: .borders) ?? .default,
            motion: try container.decodeIfPresent(MotionTokens.self, forKey: .motion) ?? .default,
            icons: try container.decodeIfPresent(IconTokens.self, forKey: .icons) ?? .default,
            layout: try container.decodeIfPresent(LayoutTokens.self, forKey: .layout) ?? .default,
            zIndex: try container.decodeIfPresent(ZIndexTokens.self, forKey: .zIndex) ?? .default
        )
    }

    /// Returns a copy stamped with envelope-level identity. Used by
    /// ``ThemeParser`` to attach `id` / `name` / `colorScheme` to a decoded
    /// variant.
    func stamping(id: String, name: String, colorScheme: ThemeColorScheme) -> DesignTheme {
        DesignTheme(
            id: id, name: name, colorScheme: colorScheme, isHighContrast: isHighContrast,
            colors: colors, typography: typography, spacing: spacing, radii: radii,
            elevation: elevation, borders: borders, motion: motion, icons: icons,
            layout: layout, zIndex: zIndex
        )
    }
}
