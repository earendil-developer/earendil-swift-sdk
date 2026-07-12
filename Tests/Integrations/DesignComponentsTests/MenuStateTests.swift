import Testing
import CoreGraphics
@testable import DesignComponents

@Suite("MenuState")
struct MenuStateTests {

    private let width: CGFloat = 280

    @Test("closed sits at the origin")
    func closedAtOrigin() {
        #expect(MenuState.closed.offset(width: width) == 0)
        #expect(MenuState.closed.progress(width: width) == 0)
    }

    @Test("open sits at the full width")
    func openAtWidth() {
        #expect(MenuState.open.offset(width: width) == width)
        #expect(MenuState.open.progress(width: width) == 1)
    }

    @Test("dragging carries its own offset and derived progress")
    func draggingCarriesOffset() {
        #expect(MenuState.dragging(offset: 140).offset(width: width) == 140)
        #expect(MenuState.dragging(offset: 140).progress(width: width) == 0.5)
    }

    @Test("progress is safe when width is zero")
    func progressGuardsZeroWidth() {
        #expect(MenuState.open.progress(width: 0) == 0)
        #expect(MenuState.dragging(offset: 100).progress(width: 0) == 0)
    }

    @Test("isOpen only true for the settled open state")
    func isOpenOnlyForSettledOpen() {
        #expect(MenuState.open.isOpen)
        #expect(!MenuState.closed.isOpen)
        // A drag that has traveled the full width is still dragging, not open.
        #expect(!MenuState.dragging(offset: 280).isOpen)
    }
}
