import Testing
import SwiftUI
@testable import DesignFoundation

@Suite("Color+Hex")
struct ColorHexTests {

    @Test("Parses six-digit hex")
    func parsesSixDigit() {
        #expect(Color(hex: "#FF00AA") != nil)
        #expect(Color(hex: "FF00AA") != nil)
    }

    @Test("Parses eight-digit hex with alpha")
    func parsesEightDigit() {
        #expect(Color(hex: "#FF00AA80") != nil)
    }

    @Test("Parses three- and four-digit shorthand")
    func parsesShorthand() {
        #expect(Color(hex: "#F0A") != nil)
        #expect(Color(hex: "#F0A8") != nil)
    }

    @Test("Rejects malformed hex")
    func rejectsInvalid() {
        #expect(Color(hex: "not-a-color") == nil)
        #expect(Color(hex: "#ZZZZZZ") == nil)
        #expect(Color(hex: "#12345") == nil)
    }
}
