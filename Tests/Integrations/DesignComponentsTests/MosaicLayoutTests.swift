import SwiftUI
import Testing
@testable import DesignComponents

@Suite("MosaicLayoutStrategy")
struct MosaicLayoutTests {

    // MARK: Column width

    @Test("column width divides the remaining space after inter-column gaps")
    func columnWidthAccountsForSpacing() {
        // 320 − 2×10 gaps = 300, over 3 columns = 100 each.
        #expect(MosaicLayoutStrategy.columnWidth(availableWidth: 320, columns: 3, spacing: 10) == 100)
    }

    @Test("a column count below 1 is treated as a single column")
    func columnWidthClampsColumns() {
        #expect(MosaicLayoutStrategy.columnWidth(availableWidth: 200, columns: 0, spacing: 10) == 200)
    }

    // MARK: Arrangement

    @Test("no items produces zero size and no offsets")
    func emptyIsZero() {
        let result = MosaicLayoutStrategy.arrange(
            heights: [], columns: 3, columnWidth: 100, spacing: 10, lineSpacing: 8
        )
        #expect(result.size == .zero)
        #expect(result.offsets.isEmpty)
    }

    @Test("each item lands in the shortest column, balancing the layout")
    func fillsShortestColumn() {
        // Two columns; heights 50, 30, 20, 40.
        let result = MosaicLayoutStrategy.arrange(
            heights: [50, 30, 20, 40], columns: 2, columnWidth: 100, spacing: 10, lineSpacing: 8
        )
        #expect(result.offsets == [
            CGPoint(x: 0, y: 0),      // col 0
            CGPoint(x: 110, y: 0),    // col 1 (shorter)
            CGPoint(x: 110, y: 38),   // col 1 stays shortest (30 < 50)
            CGPoint(x: 0, y: 58),     // col 0 now shortest (50 < 58)
        ])
        // Tallest column: 50 + 8 + 40 = 98; other: 30 + 8 + 20 = 58.
        #expect(result.size == CGSize(width: 210, height: 98))
    }

    @Test("ties break toward the leading column")
    func tiesFillLeftToRight() {
        let result = MosaicLayoutStrategy.arrange(
            heights: [40, 40], columns: 2, columnWidth: 100, spacing: 10, lineSpacing: 8
        )
        #expect(result.offsets == [CGPoint(x: 0, y: 0), CGPoint(x: 110, y: 0)])
    }
}
