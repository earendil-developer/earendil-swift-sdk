import Foundation

/// Performs sanity checks on a parsed ``DesignThemeCollection``. Called
/// automatically by ``ThemeParser`` — clients rarely need to invoke it
/// themselves, but it is public so custom pipelines (e.g. Figma sync scripts)
/// can reuse the same rules.
public struct ThemeValidator: Sendable {

    public init() {}

    public func validate(_ collection: DesignThemeCollection) throws {
        guard collection.light != nil || collection.dark != nil else {
            throw DesignFoundationError.missingToken(path: "variants")
        }
        if let light = collection.light {
            try validate(light, id: "\(collection.id).light")
        }
        if let dark = collection.dark {
            try validate(dark, id: "\(collection.id).dark")
        }
    }

    public func validate(_ theme: DesignTheme, id: String) throws {
        // Neutral palette must contain something.
        if theme.colors.neutral.palette.isEmpty {
            throw DesignFoundationError.invalidValue(
                path: "\(id).colors.neutral",
                reason: "Neutral palette must contain at least one step."
            )
        }

        // Radii `full` must be strictly non-negative and larger than `xl`.
        if theme.radii.full <= theme.radii.xl {
            throw DesignFoundationError.invalidValue(
                path: "\(id).radii.full",
                reason: "'full' radius must be greater than 'xl'."
            )
        }

        // Spacing scale must be non-negative.
        let spacings: [(String, CGFloat)] = [
            ("none", theme.spacing.none), ("xxs", theme.spacing.xxs), ("xs", theme.spacing.xs),
            ("sm", theme.spacing.sm), ("md", theme.spacing.md), ("lg", theme.spacing.lg),
            ("xl", theme.spacing.xl), ("xxl", theme.spacing.xxl)
        ]
        for (name, value) in spacings where value < 0 {
            throw DesignFoundationError.invalidValue(
                path: "\(id).spacing.\(name)",
                reason: "Spacing values must be non-negative."
            )
        }

        // Typography sizes must be positive.
        let styles: [(String, TypographyStyle)] = [
            ("titleLarge", theme.typography.titleLarge),
            ("title", theme.typography.title),
            ("headline", theme.typography.headline),
            ("body", theme.typography.body),
            ("callout", theme.typography.callout),
            ("subheadline", theme.typography.subheadline),
            ("footnote", theme.typography.footnote),
            ("caption", theme.typography.caption),
            ("label", theme.typography.label)
        ]
        for (name, style) in styles where style.size <= 0 {
            throw DesignFoundationError.invalidValue(
                path: "\(id).typography.styles.\(name).size",
                reason: "Font size must be positive."
            )
        }

        // Motion durations must be non-negative.
        let durations: [(String, Double)] = [
            ("instant", theme.motion.durations.instant),
            ("fast", theme.motion.durations.fast),
            ("standard", theme.motion.durations.standard),
            ("slow", theme.motion.durations.slow)
        ]
        for (name, value) in durations where value < 0 {
            throw DesignFoundationError.invalidValue(
                path: "\(id).motion.durations.\(name)",
                reason: "Duration must be non-negative."
            )
        }
    }
}
