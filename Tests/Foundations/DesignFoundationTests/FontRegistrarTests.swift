import Foundation
import Testing
@testable import DesignFoundation

@Suite("FontRegistrar")
struct FontRegistrarTests {

    @Test("invalid font data fails cleanly without a PostScript name")
    func invalidDataFails() {
        let result = FontRegistrar.register(fontData: Data([0x00, 0x01, 0x02]))
        #expect(result.postScriptName == nil)
        #expect(result.isUsable == false)
        if case .failed = result.outcome {} else {
            Issue.record("expected .failed, got \(result.outcome)")
        }
    }

    @Test("a bundle with no font resources registers nothing")
    func emptyBundleRegistersNothing() {
        // The test bundle ships JSON theme fixtures, no fonts.
        let results = FontRegistrar.registerFonts(inBundle: .module)
        #expect(results.isEmpty)
    }
}
