import Testing
import SwiftUI
@testable import DesignFoundation

@Suite("DesignTheme fallback")
struct DesignThemeFallbackTests {

    @Test("Fallback theme is fully populated")
    func fallbackShape() {
        let t = DesignTheme.fallback
        #expect(t.id == "fallback")
        #expect(t.colors.brand.solid.hex == "#0066FF")
        #expect(t.spacing.md == 16)
        #expect(t.radii.full > t.radii.xl)
        #expect(t.typography.body.size == 17)
        #expect(t.zIndex.modal > t.zIndex.dropdown)
    }

    @Test("Neutral palette lookup returns nil for missing steps")
    func neutralSubscript() {
        let t = DesignTheme.fallback
        #expect(t.colors.neutral[500] != nil)
        #expect(t.colors.neutral[42] == nil)
    }
}

@Suite("ThemeValidator")
struct ThemeValidatorTests {

    @Test("Collection with no variants is invalid")
    func rejectsEmpty() {
        let empty = DesignThemeCollection(id: "empty", name: "Empty", light: nil, dark: nil)
        #expect(throws: DesignFoundationError.self) {
            try ThemeValidator().validate(empty)
        }
    }

    @Test("Collection with at least one variant validates")
    func acceptsSingleVariant() throws {
        let lightOnly = DesignThemeCollection(id: "solo", name: "Solo", light: .fallback, dark: nil)
        try ThemeValidator().validate(lightOnly)
    }
}
