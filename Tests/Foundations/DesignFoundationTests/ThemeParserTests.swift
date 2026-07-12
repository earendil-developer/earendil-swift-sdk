import Testing
import Foundation
import SwiftUI
@testable import DesignFoundation

@Suite("ThemeParser")
struct ThemeParserTests {

    // Loads the raw text of the test fixture from the test target bundle.
    private func loadFixture() throws -> String {
        guard let url = Bundle.module.url(forResource: "test-theme", withExtension: "json") else {
            Issue.record("Missing test-theme.json fixture")
            throw DesignFoundationError.resourceNotFound(name: "test-theme.json")
        }
        return try String(contentsOf: url, encoding: .utf8)
    }

    @Test("Parses the shipped default theme in the library bundle")
    func parsesShippedDefault() throws {
        let collection = try ThemeParser().parseBundledDefault()
        #expect(collection.id == "default")
        #expect(collection.light != nil)
        #expect(collection.dark != nil)
        #expect(collection.defaultTheme.colorScheme == .light)
    }

    @Test("Parses the test fixture")
    func parsesTestFixture() throws {
        let json = try loadFixture()
        let collection = try ThemeParser().parse(jsonString: json)
        #expect(collection.name == "Test")
        #expect(collection.light != nil)
        #expect(collection.dark != nil)
        #expect(collection.supportsDarkMode)
    }

    @Test("Auto-selects theme by ColorScheme")
    func selectsByColorScheme() throws {
        let json = try loadFixture()
        let collection = try ThemeParser().parse(jsonString: json)
        #expect(collection.theme(for: .light).colorScheme == .light)
        #expect(collection.theme(for: .dark).colorScheme == .dark)
    }

    @Test("Light-only theme falls back to light when dark is requested")
    func fallsBackWhenDarkMissing() throws {
        let json = try loadFixture()
        let dropped = json.replacingOccurrences(
            of: "\"dark\":",
            with: "\"_dark_disabled\":"
        )
        let collection = try ThemeParser().parse(jsonString: dropped)
        #expect(collection.dark == nil)
        #expect(collection.supportsDarkMode == false)
        #expect(collection.theme(for: .dark).colorScheme == .light)
    }

    @Test("Exposes strongly-typed spacing tokens")
    func spacingTokens() throws {
        let json = try loadFixture()
        let theme = try ThemeParser().parse(jsonString: json).defaultTheme
        #expect(theme.spacing.none == 0)
        #expect(theme.spacing.md == 16)
        #expect(theme.spacing.xxl == 48)
    }

    @Test("Exposes brand colors as roles")
    func brandColors() throws {
        let json = try loadFixture()
        let theme = try ThemeParser().parse(jsonString: json).defaultTheme
        #expect(theme.colors.brand.solid.hex == "#0066FF")
        #expect(theme.colors.brand.onSolid.hex == "#FFFFFF")
    }

    @Test("Feedback ships a full role set per state")
    func feedbackRoles() throws {
        let json = try loadFixture()
        let theme = try ThemeParser().parse(jsonString: json).defaultTheme
        #expect(theme.colors.feedback.error.solid.hex == "#EF4444")
        #expect(theme.colors.feedback.error.subtle.hex == "#FEE2E2")
        #expect(theme.colors.feedback.error.strong.hex == "#7F1D1D")
    }

    @Test("Typography styles resolve to fonts and weight variants")
    func typographyResolvesFont() throws {
        let json = try loadFixture()
        let theme = try ThemeParser().parse(jsonString: json).defaultTheme
        _ = theme.typography.body.medium.font
        _ = theme.typography.headline.semibold.font
        _ = theme.typography.body.font
        #expect(theme.typography.body.size == 17)
        #expect(theme.typography.body.defaultWeight == .regular)
    }

    @Test("Elevation exposes surface tint for dark-mode brightening")
    func elevationSurfaceTint() throws {
        let collection = try ThemeParser().parseBundledDefault()
        // Dark elevation ships a surface tint; light does not.
        let dark = collection.dark!
        #expect(dark.elevation.md.surfaceTint != nil)
        #expect(dark.elevation.md.surfaceTintOpacity > 0)
        #expect(dark.elevation.xl.surfaceTintOpacity > dark.elevation.sm.surfaceTintOpacity)
        // Light theme leaves tint nil by default.
        #expect(collection.light!.elevation.md.surfaceTint == nil)
    }

    @Test("Alias cycle detection surfaces an invalidValue error")
    func aliasCycleDetected() throws {
        let cyclic = """
        {
          "schemaVersion": 1,
          "id": "cyclic",
          "name": "Cyclic",
          "primitives": {
            "a": "{b}",
            "b": "{a}"
          },
          "variants": {
            "light": {
              "colors": {
                "brand":    { "subtle": "{a}", "moderate": "#000000", "strong": "#000000", "solid": "#000000", "onSolid": "#000000" },
                "neutral":  { "0": "#000000" },
                "feedback": {
                  "success": { "subtle": "#000000", "moderate": "#000000", "strong": "#000000", "solid": "#000000", "onSolid": "#000000" },
                  "warning": { "subtle": "#000000", "moderate": "#000000", "strong": "#000000", "solid": "#000000", "onSolid": "#000000" },
                  "error":   { "subtle": "#000000", "moderate": "#000000", "strong": "#000000", "solid": "#000000", "onSolid": "#000000" },
                  "info":    { "subtle": "#000000", "moderate": "#000000", "strong": "#000000", "solid": "#000000", "onSolid": "#000000" }
                },
                "surface":  { "primary": "#000000", "secondary": "#000000", "tertiary": "#000000", "inverse": "#000000" },
                "text":     { "primary": "#000000", "secondary": "#000000", "tertiary": "#000000", "inverse": "#000000", "link": "#000000" },
                "border":   { "primary": "#000000", "secondary": "#000000", "focus": "#000000" }
              }
            }
          }
        }
        """
        #expect {
            try ThemeParser().parse(jsonString: cyclic)
        } throws: { error in
            guard let err = error as? DesignFoundationError,
                  case .invalidValue(_, let reason) = err else { return false }
            return reason.contains("cycle")
        }
    }

    @Test("File-level metadata (description, previewSwatches) is exposed")
    func fileMetadata() throws {
        let collection = try ThemeParser().parseBundledDefault()
        #expect(collection.description != nil)
        #expect(!collection.previewSwatches.isEmpty)
        #expect(collection.previewSwatches.first?.hex == "#0066FF")
    }

    @Test("Missing variants key raises invalidJSON")
    func missingVariantsKey() {
        let payload = #"{ "schemaVersion": 1, "id": "x", "name": "X" }"#
        #expect(throws: DesignFoundationError.self) {
            try ThemeParser().parse(jsonString: payload)
        }
    }

    @Test("Invalid hex is surfaced with the offending value")
    func invalidHex() throws {
        let json = try loadFixture()
        let broken = json.replacingOccurrences(
            of: "\"solid\":    \"#0066FF\"",
            with: "\"solid\":    \"not-a-color\""
        )
        #expect {
            try ThemeParser().parse(jsonString: broken)
        } throws: { error in
            guard let err = error as? DesignFoundationError,
                  case .invalidColor(let value, _) = err else { return false }
            return value == "not-a-color"
        }
    }

    @Test("Resolves DTCG-style {alias} references from primitives")
    func resolvesAliases() throws {
        let json = try loadFixture()
        // Inject a primitives block, then rewrite the light brand.solid to reference it.
        let withPrimitives = json.replacingOccurrences(
            of: "\"name\": \"Test\",",
            with: """
            "name": "Test",
              "primitives": {
                "colors": { "brand-500": "#123456", "white": "#FFFFFF" }
              },
            """
        ).replacingOccurrences(
            of: "\"solid\":    \"#0066FF\"",
            with: "\"solid\":    \"{colors.brand-500}\""
        )
        let theme = try ThemeParser().parse(jsonString: withPrimitives).defaultTheme
        #expect(theme.colors.brand.solid.hex == "#123456")
    }

    @Test("Unknown alias surfaces an invalidValue error")
    func unknownAliasFails() throws {
        let json = try loadFixture()
        let broken = json.replacingOccurrences(
            of: "\"solid\":    \"#0066FF\"",
            with: "\"solid\":    \"{colors.does-not-exist}\""
        )
        #expect {
            try ThemeParser().parse(jsonString: broken)
        } throws: { error in
            guard let err = error as? DesignFoundationError,
                  case .invalidValue = err else { return false }
            return true
        }
    }

    @Test("Omitted keys fall back to the section default rather than failing")
    func omittedKeysFallBack() throws {
        let json = try loadFixture()
        // Remove the "md" spacing key: the parse must still succeed and resolve
        // `md` to the SpacingTokens default.
        let trimmed = json.replacingOccurrences(of: "\"md\": 16, ", with: "")
        let theme = try ThemeParser().parse(jsonString: trimmed).defaultTheme
        #expect(theme.spacing.md == SpacingTokens.default.md)
    }

    @Test("A token section can be decoded from its own JSON fragment")
    func perSectionDecoding() throws {
        let fragment = Data(#"{ "xl": 40, "wide": 200 }"#.utf8)
        let spacing = try SpacingTokens(json: fragment)
        #expect(spacing.xl == 40)                       // provided key wins
        #expect(spacing.md == SpacingTokens.default.md) // omitted key falls back
        #expect(spacing["wide"] == 200)                 // extra key lands in custom
    }
}
