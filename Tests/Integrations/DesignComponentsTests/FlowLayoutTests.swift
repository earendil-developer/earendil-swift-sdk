import SwiftUI
import Testing
@testable import DesignComponents

@Suite("FlowLayoutStrategy.arrange")
struct FlowLayoutTests {

    private let box = CGSize(width: 100, height: 20)

    private func arrange(
        _ count: Int,
        width: CGFloat,
        alignment: HorizontalAlignment = .leading
    ) -> (size: CGSize, offsets: [CGPoint]) {
        FlowLayoutStrategy.arrange(
            sizes: Array(repeating: box, count: count),
            availableWidth: width,
            spacing: 10,
            lineSpacing: 8,
            alignment: alignment
        )
    }

    // MARK: Empty

    @Test("no items produces zero size and no offsets")
    func emptyIsZero() {
        let result = arrange(0, width: 300)
        #expect(result.size == .zero)
        #expect(result.offsets.isEmpty)
    }

    // MARK: Single line

    @Test("items that fit stay on one line")
    func fitsOnOneLine() {
        let result = arrange(3, width: 400)
        #expect(result.offsets == [CGPoint(x: 0, y: 0), CGPoint(x: 110, y: 0), CGPoint(x: 220, y: 0)])
        #expect(result.size == CGSize(width: 320, height: 20))
    }

    // MARK: Wrapping

    @Test("an item that would overflow wraps to the next line")
    func wrapsWhenOverflowing() {
        let result = arrange(3, width: 250)
        #expect(result.offsets == [CGPoint(x: 0, y: 0), CGPoint(x: 110, y: 0), CGPoint(x: 0, y: 28)])
        // Widest line is 210 (two boxes + spacing); height spans two 20pt lines
        // plus the 8pt line gap.
        #expect(result.size == CGSize(width: 210, height: 48))
    }

    @Test("a single item wider than the container still occupies its own line")
    func oversizedItemDoesNotWrapAlone() {
        let wide = FlowLayoutStrategy.arrange(
            sizes: [CGSize(width: 500, height: 20)],
            availableWidth: 100,
            spacing: 10,
            lineSpacing: 8,
            alignment: .leading
        )
        #expect(wide.offsets == [CGPoint(x: 0, y: 0)])
        #expect(wide.size == CGSize(width: 500, height: 20))
    }

    // MARK: Alignment (relative to the widest line)

    @Test("center alignment shifts shorter lines toward the middle")
    func centerAlignsShortLines() {
        let result = arrange(3, width: 250, alignment: .center)
        // Second line (one 100pt box) centered under the 210pt widest line.
        #expect(result.offsets[2] == CGPoint(x: 55, y: 28))
    }

    @Test("trailing alignment pushes shorter lines to the edge")
    func trailingAlignsShortLines() {
        let result = arrange(3, width: 250, alignment: .trailing)
        #expect(result.offsets[2] == CGPoint(x: 110, y: 28))
    }
}
