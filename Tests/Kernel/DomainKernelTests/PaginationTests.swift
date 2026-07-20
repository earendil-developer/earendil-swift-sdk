import Foundation
import Testing
@testable import DomainKernel

@Suite("Pagination")
struct PaginationTests {

    private struct Workout: Hashable, Sendable, Codable {
        let name: String
    }

    @Test("last page carries a nil next cursor")
    func lastPage() {
        let page = Page(items: [Workout(name: "run")], nextCursor: nil)
        #expect(page.nextCursor == nil)
    }

    @Test("cursor encodes as a bare string")
    func cursorEncodesAsSingleValue() throws {
        let cursor = Cursor<Workout>(rawValue: "tok")
        let data = try JSONEncoder().encode(cursor)
        #expect(String(data: data, encoding: .utf8) == "\"tok\"")
    }

    @Test("page round-trips through Codable when its item does")
    func pageCodableRoundTrip() throws {
        let page = Page(items: [Workout(name: "ride")], nextCursor: Cursor(rawValue: "next"))
        let data = try JSONEncoder().encode(page)
        let decoded = try JSONDecoder().decode(Page<Workout>.self, from: data)
        #expect(decoded == page)
    }
}
