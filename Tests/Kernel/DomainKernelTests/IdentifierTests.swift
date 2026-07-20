import Foundation
import Testing
@testable import DomainKernel

@Suite("Identifier")
struct IdentifierTests {

    private enum Athlete {}
    private enum Workout {}

    @Test("two identifiers with the same raw value are equal")
    func equality() {
        let a = Identifier<Athlete>(rawValue: "42")
        let b = Identifier<Athlete>(rawValue: "42")
        #expect(a == b)
    }

    @Test("unique() mints distinct identifiers")
    func uniqueness() {
        let a = Identifier<Athlete>.unique()
        let b = Identifier<Athlete>.unique()
        #expect(a != b)
    }

    @Test("encodes as a bare string, no wrapper object")
    func encodesAsSingleValue() throws {
        let id = Identifier<Athlete>(rawValue: "abc-123")
        let data = try JSONEncoder().encode(id)
        #expect(String(data: data, encoding: .utf8) == "\"abc-123\"")
    }

    @Test("round-trips through Codable")
    func codableRoundTrip() throws {
        let id = Identifier<Workout>.unique()
        let data = try JSONEncoder().encode(id)
        let decoded = try JSONDecoder().decode(Identifier<Workout>.self, from: data)
        #expect(decoded == id)
    }

    @Test("description is the raw value")
    func description() {
        #expect(Identifier<Athlete>(rawValue: "x").description == "x")
    }
}
