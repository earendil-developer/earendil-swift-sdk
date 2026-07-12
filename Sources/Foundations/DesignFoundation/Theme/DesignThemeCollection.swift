import SwiftUI

/// A parsed theme file: a single design theme with optional `light` and `dark`
/// color-scheme variants. Produced by ``ThemeParser``.
///
/// At least one variant must be present. Clients whose brand doesn't ship a
/// dark mode simply omit the `dark` key in JSON — no wrapper ceremony needed.
public struct DesignThemeCollection: Sendable {
    /// Stable identifier for this theme family (e.g. `"aura"`).
    public let id: String
    /// Display name for this theme family (e.g. `"Aura"`).
    public let name: String
    /// Free-form description shown in tooling. `nil` when the JSON omits it.
    public let description: String?
    /// Compact color swatches used by theme pickers to preview a theme's
    /// identity without rendering it fully.
    public let previewSwatches: [ColorToken]
    /// Light-mode variant, when the file defines one.
    public let light: DesignTheme?
    /// Dark-mode variant, when the file defines one.
    public let dark: DesignTheme?

    public init(
        id: String,
        name: String,
        description: String? = nil,
        previewSwatches: [ColorToken] = [],
        light: DesignTheme?,
        dark: DesignTheme?
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.previewSwatches = previewSwatches
        self.light = light
        self.dark = dark
    }

    /// `true` when both light and dark variants are defined.
    public var supportsDarkMode: Bool { dark != nil }

    /// Preferred default variant: light > dark > hard-coded fallback.
    public var defaultTheme: DesignTheme {
        light ?? dark ?? .fallback
    }

    /// Select the appropriate variant for a `SwiftUI.ColorScheme`. Falls back
    /// to the other variant when the requested one is missing (e.g. a light-
    /// only theme requested in dark mode still returns its light variant).
    public func theme(for colorScheme: ColorScheme, highContrast: Bool = false) -> DesignTheme {
        switch colorScheme {
        case .dark:  return dark ?? light ?? .fallback
        default:     return light ?? dark ?? .fallback
        }
    }
}
