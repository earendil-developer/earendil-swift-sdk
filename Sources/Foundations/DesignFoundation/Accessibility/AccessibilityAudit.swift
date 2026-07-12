import Foundation

/// A single failing color pairing found by ``AccessibilityAudit`` — a
/// foreground/background combination whose WCAG contrast ratio falls below the
/// required threshold.
public struct AccessibilityIssue: Sendable, Equatable {
    /// Dotted path identifying the pairing (e.g. `"colors.brand.onSolid on solid"`).
    public let path: String
    /// Foreground color hex.
    public let foreground: String
    /// Background color hex.
    public let background: String
    /// The measured contrast ratio (1…21).
    public let ratio: Double
    /// The ratio the pairing was required to meet.
    public let required: Double

    public init(path: String, foreground: String, background: String, ratio: Double, required: Double) {
        self.path = path
        self.foreground = foreground
        self.background = background
        self.ratio = ratio
        self.required = required
    }

    /// A human-readable one-liner, e.g.
    /// `colors.text.link on surface.primary — 3.1:1 (needs 4.5:1)`.
    public var summary: String {
        let got = String(format: "%.1f", ratio)
        let need = String(format: "%.1f", required)
        return "\(path) — \(got):1 (needs \(need):1) [\(foreground) on \(background)]"
    }
}

/// An opt-in accessibility audit that checks the color pairings a theme's
/// roles *promise* against WCAG 2.1 contrast thresholds.
///
/// The audit is deliberately **non-throwing**: a partial or in-progress theme
/// must still load. It returns a report — surface it in CI, log it at parse
/// time, or render it in the debug showcase — rather than failing the parse.
///
/// It checks the contracts baked into the token API:
/// - `ColorRoles`: `strong` on `subtle` (the `rolePairing` contract) and
///   `onSolid` on `solid` (the `solidFill` contract), for brand and every
///   feedback state.
/// - Text: `text.primary` / `text.secondary` / `text.link` on `surface.primary`.
public struct AccessibilityAudit: Sendable {

    /// WCAG conformance level, expressed as the minimum ratio for normal text.
    public enum Level: Sendable {
        /// AA — 4.5:1 for normal text.
        case aa
        /// AAA — 7:1 for normal text.
        case aaa

        var minimumRatio: Double {
            switch self {
            case .aa:  return 4.5
            case .aaa: return 7.0
            }
        }
    }

    /// The minimum contrast ratio a pairing must meet to pass.
    public let minimumRatio: Double

    public init(minimumRatio: Double = 4.5) {
        self.minimumRatio = minimumRatio
    }

    public init(level: Level) {
        self.minimumRatio = level.minimumRatio
    }

    /// Audits a single theme and returns every pairing that fails the threshold.
    /// An empty result means every checked pairing passes.
    public func audit(_ theme: DesignTheme) -> [AccessibilityIssue] {
        var issues: [AccessibilityIssue] = []
        let colors = theme.colors

        checkRoles(colors.brand.roles, named: "colors.brand", into: &issues)
        checkRoles(colors.feedback.success, named: "colors.feedback.success", into: &issues)
        checkRoles(colors.feedback.warning, named: "colors.feedback.warning", into: &issues)
        checkRoles(colors.feedback.error,   named: "colors.feedback.error",   into: &issues)
        checkRoles(colors.feedback.info,    named: "colors.feedback.info",    into: &issues)

        let surface = colors.surface.primary
        check(colors.text.primary,   on: surface, path: "colors.text.primary on surface.primary",   into: &issues)
        check(colors.text.secondary, on: surface, path: "colors.text.secondary on surface.primary", into: &issues)
        check(colors.text.link,      on: surface, path: "colors.text.link on surface.primary",       into: &issues)

        return issues
    }

    /// Audits both variants of a collection. Each issue's path is prefixed with
    /// the variant's color scheme (e.g. `"dark: colors.brand.onSolid on solid"`).
    public func audit(_ collection: DesignThemeCollection) -> [AccessibilityIssue] {
        var issues: [AccessibilityIssue] = []
        if let light = collection.light {
            issues += audit(light).map { prefixed("light", $0) }
        }
        if let dark = collection.dark {
            issues += audit(dark).map { prefixed("dark", $0) }
        }
        return issues
    }

    // MARK: Helpers

    private func checkRoles(_ roles: ColorRoles, named base: String, into issues: inout [AccessibilityIssue]) {
        check(roles.strong,  on: roles.subtle, path: "\(base).strong on subtle", into: &issues)
        check(roles.onSolid, on: roles.solid,  path: "\(base).onSolid on solid", into: &issues)
    }

    private func check(_ foreground: ColorToken, on background: ColorToken, path: String, into issues: inout [AccessibilityIssue]) {
        let ratio = foreground.contrastRatio(against: background)
        guard ratio < minimumRatio else { return }
        issues.append(AccessibilityIssue(
            path: path,
            foreground: foreground.hex,
            background: background.hex,
            ratio: ratio,
            required: minimumRatio
        ))
    }

    private func prefixed(_ variant: String, _ issue: AccessibilityIssue) -> AccessibilityIssue {
        AccessibilityIssue(
            path: "\(variant): \(issue.path)",
            foreground: issue.foreground,
            background: issue.background,
            ratio: issue.ratio,
            required: issue.required
        )
    }
}
