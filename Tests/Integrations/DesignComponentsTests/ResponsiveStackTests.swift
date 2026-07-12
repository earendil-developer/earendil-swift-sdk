import SwiftUI
import Testing
@testable import DesignComponents

@Suite("ResponsiveStackLayout.resolvedAxis")
struct ResponsiveStackTests {

    // MARK: Fit boundary
    //
    // `minimumRowWidth` is the width the row needs — a fixed breakpoint in
    // manual mode, or the row's measured ideal width in automatic mode. The
    // comparison is identical either way.

    @Test("a width below what the row needs arranges vertically")
    func belowMinimumIsVertical() {
        #expect(ResponsiveStackLayout.resolvedAxis(availableWidth: 399, minimumRowWidth: 400) == .vertical)
    }

    @Test("a width exactly meeting what the row needs arranges horizontally")
    func atMinimumIsHorizontal() {
        #expect(ResponsiveStackLayout.resolvedAxis(availableWidth: 400, minimumRowWidth: 400) == .horizontal)
    }

    @Test("a width above what the row needs arranges horizontally")
    func aboveMinimumIsHorizontal() {
        #expect(ResponsiveStackLayout.resolvedAxis(availableWidth: 401, minimumRowWidth: 400) == .horizontal)
    }

    // MARK: Degenerate proposals fall back to horizontal

    @Test("an unknown (nil) width falls back to horizontal")
    func nilWidthIsHorizontal() {
        #expect(ResponsiveStackLayout.resolvedAxis(availableWidth: nil, minimumRowWidth: 400) == .horizontal)
    }

    @Test("an unbounded (infinite) width falls back to horizontal")
    func infiniteWidthIsHorizontal() {
        #expect(ResponsiveStackLayout.resolvedAxis(availableWidth: .infinity, minimumRowWidth: 400) == .horizontal)
    }
}
