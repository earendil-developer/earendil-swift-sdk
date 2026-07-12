import Testing
import CoreGraphics
@testable import DesignComponents

@Suite("MenuTransition")
struct MenuTransitionTests {

    private let width: CGFloat = 280
    private var transition: MenuTransition { MenuTransition(width: width) }

    // MARK: - Dragging

    @Test("dragging from closed adds translation")
    func draggingFromClosed() {
        #expect(transition.draggingOffset(from: .closed, translation: 100) == 100)
    }

    @Test("dragging clamps below zero")
    func draggingClampsBelow() {
        #expect(transition.draggingOffset(from: .closed, translation: -50) == 0)
    }

    @Test("dragging clamps above width")
    func draggingClampsAbove() {
        #expect(transition.draggingOffset(from: .closed, translation: 400) == width)
    }

    @Test("dragging from open subtracts as translation goes negative")
    func draggingFromOpen() {
        #expect(transition.draggingOffset(from: .open, translation: -100) == 180)
    }

    @Test("dragging from open clamps to width when overshooting")
    func draggingFromOpenClampsAbove() {
        #expect(transition.draggingOffset(from: .open, translation: 100) == width)
    }

    // MARK: - Settling

    @Test("settles closed when below half-width without velocity")
    func settleClosedBelowThreshold() {
        #expect(transition.settled(offset: 100, velocity: 0) == .closed)
    }

    @Test("settles open when above half-width without velocity")
    func settleOpenAboveThreshold() {
        #expect(transition.settled(offset: 200, velocity: 0) == .open)
    }

    @Test("strong close velocity flips the settled state to closed")
    func settleVelocityFlipsClose() {
        // 200 + (-1000 / 5) = 0, below the 140 threshold.
        #expect(transition.settled(offset: 200, velocity: -1000) == .closed)
    }

    @Test("strong open velocity flips the settled state to open")
    func settleVelocityFlipsOpen() {
        // 100 + 500 / 5 = 200, above the 140 threshold.
        #expect(transition.settled(offset: 100, velocity: 500) == .open)
    }

    @Test("exactly at threshold with no velocity settles closed")
    func settleAtThresholdClosed() {
        // Strict `>` in the implementation: threshold itself does not open.
        #expect(transition.settled(offset: width / 2, velocity: 0) == .closed)
    }
}
