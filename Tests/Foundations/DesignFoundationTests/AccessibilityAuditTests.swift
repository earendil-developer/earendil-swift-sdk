import Testing
import Foundation
@testable import DesignFoundation

@Suite("Contrast ratio")
struct ContrastRatioTests {

    @Test("Black on white is the maximum 21:1")
    func blackOnWhite() {
        let ratio = ColorToken.hex("#000000").contrastRatio(against: .hex("#FFFFFF"))
        #expect(abs(ratio - 21) < 0.01)
    }

    @Test("A color against itself is 1:1")
    func identical() {
        let ratio = ColorToken.hex("#3B82F6").contrastRatio(against: .hex("#3B82F6"))
        #expect(abs(ratio - 1) < 0.001)
    }

    @Test("Ratio is order-independent")
    func symmetric() {
        let a = ColorToken.hex("#111827"), b = ColorToken.hex("#F9FAFB")
        #expect(abs(a.contrastRatio(against: b) - b.contrastRatio(against: a)) < 0.0001)
    }

    @Test("The WCAG boundary gray #767676 clears 4.5:1 on white")
    func boundaryGray() {
        let ratio = ColorToken.hex("#767676").contrastRatio(against: .hex("#FFFFFF"))
        #expect(ratio >= 4.5)
        #expect(ratio < 4.6)
    }
}

@Suite("AccessibilityAudit")
struct AccessibilityAuditTests {

    @Test("AAA level requires 7:1")
    func aaaThreshold() {
        #expect(AccessibilityAudit(level: .aaa).minimumRatio == 7)
        #expect(AccessibilityAudit(level: .aa).minimumRatio == 4.5)
    }

    @Test("A high-contrast brand produces no brand issues")
    func passingBrand() {
        let colors = ColorTokens.default.accented(
            brand: .hex(subtle: "#E8F0FE", moderate: "#AECBFA", strong: "#0B3D91", solid: "#0B57D0", onSolid: "#FFFFFF"),
            link: .hex("#0B57D0")
        )
        let theme = DesignTheme(id: "t", name: "T", colors: colors)
        let brandIssues = AccessibilityAudit().audit(theme).filter { $0.path.hasPrefix("colors.brand") }
        #expect(brandIssues.isEmpty)
    }

    @Test("White-on-yellow brand fill is flagged")
    func failingBrandFill() {
        let colors = ColorTokens.default.accented(
            brand: .hex(subtle: "#FFFDE7", moderate: "#FFF59D", strong: "#F9A825", solid: "#FFEB3B", onSolid: "#FFFFFF"),
            link: .hex("#FFEB3B")
        )
        let theme = DesignTheme(id: "t", name: "T", colors: colors)
        let issues = AccessibilityAudit().audit(theme)
        #expect(issues.contains { $0.path == "colors.brand.onSolid on solid" })
    }

    @Test("Text equal to its surface is flagged as ~1:1")
    func textOnMatchingSurface() {
        // Force text.primary to equal surface.primary by decoding an override.
        let colors = try! ColorTokens(json: Data(#"""
        { "text": { "primary": "#FFFFFF" }, "surface": { "primary": "#FFFFFF" } }
        """#.utf8))
        let theme = DesignTheme(id: "t", name: "T", colors: colors)
        let issue = AccessibilityAudit().audit(theme).first { $0.path == "colors.text.primary on surface.primary" }
        #expect(issue != nil)
        #expect(abs((issue?.ratio ?? 0) - 1) < 0.001)
    }
}
