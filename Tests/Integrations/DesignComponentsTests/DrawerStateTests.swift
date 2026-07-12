import SwiftUI
import Testing
@testable import DesignComponents

@Suite("Drawer edge geometry")
struct DrawerEdgeTests {

    @Test("axis is horizontal for leading/trailing, vertical for top/bottom")
    func axisPerEdge() {
        #expect(Edge.leading.drawerAxis == .horizontal)
        #expect(Edge.trailing.drawerAxis == .horizontal)
        #expect(Edge.top.drawerAxis == .vertical)
        #expect(Edge.bottom.drawerAxis == .vertical)
    }

    @Test("a positive along-axis pan opens leading/top and closes trailing/bottom")
    func revealComponentSign() {
        let right = CGSize(width: 50, height: 0)
        let down = CGSize(width: 0, height: 50)
        #expect(Edge.leading.revealComponent(right) == 50)   // swipe right opens leading
        #expect(Edge.trailing.revealComponent(right) == -50) // swipe right closes trailing
        #expect(Edge.top.revealComponent(down) == 50)        // swipe down opens top
        #expect(Edge.bottom.revealComponent(down) == -50)    // swipe down closes bottom
    }

    @Test("content is pushed away from the anchored edge")
    func contentTranslationDirection() {
        #expect(Edge.leading.contentTranslation(reveal: 30) == CGSize(width: 30, height: 0))
        #expect(Edge.trailing.contentTranslation(reveal: 30) == CGSize(width: -30, height: 0))
        #expect(Edge.top.contentTranslation(reveal: 30) == CGSize(width: 0, height: 30))
        #expect(Edge.bottom.contentTranslation(reveal: 30) == CGSize(width: 0, height: -30))
    }

    @Test("cross-axis swipes are rejected")
    func alongAxisRejection() {
        let mostlyVertical = CGSize(width: 10, height: 40)
        #expect(!Edge.leading.isAlongAxis(mostlyVertical))
        #expect(Edge.top.isAlongAxis(mostlyVertical))
    }
}

@Suite("DrawerTransition")
struct DrawerTransitionTests {

    private let transition = DrawerTransition(extent: 200)

    @Test("dragging offset is clamped to 0...extent")
    func draggingClamps() {
        #expect(transition.draggingOffset(from: .closed, translation: -50) == 0)
        #expect(transition.draggingOffset(from: .closed, translation: 120) == 120)
        #expect(transition.draggingOffset(from: .open, translation: 100) == 200)
    }

    @Test("settling past the half-extent threshold opens, otherwise closes")
    func settling() {
        #expect(transition.settled(offset: 90, velocity: 0) == .closed)  // < 100
        #expect(transition.settled(offset: 110, velocity: 0) == .open)   // > 100
    }

    @Test("end velocity projects the decision (a flick opens from below threshold)")
    func velocityProjection() {
        // offset 60 + 300/5 = 120 > 100 → open despite starting below threshold.
        #expect(transition.settled(offset: 60, velocity: 300) == .open)
        // offset 140 − 300/5 = 80 < 100 → closes despite starting above.
        #expect(transition.settled(offset: 140, velocity: -300) == .closed)
    }
}
