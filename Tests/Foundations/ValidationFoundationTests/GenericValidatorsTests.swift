import Foundation
import Testing
@testable import ValidationFoundation

@Suite("Generic validators (Tier 1)")
struct GenericValidatorsTests {

    @Test("InRange / Min / Max bound Comparable values")
    func comparable() {
        #expect(InRange(0...100).isValid(50))
        #expect(!InRange(0...100).isValid(200))
        #expect(Min(18).isValid(18))
        #expect(!Min(18).isValid(17))
        #expect(Max(5).isValid(5))
        #expect(!Max(5).isValid(6))
    }

    @Test("generic validators compose in a builder over Int")
    func builderOverInt() {
        let percentage = Validation<Int> {
            Min(0)
            Max(100)
        }
        #expect(percentage.isValid(42))
        #expect(percentage.validate(150).failures.map(\.code) == ["max_value"])
        #expect(percentage.validate(-1).failures.map(\.code) == ["min_value"])
    }

    @Test("Matches compares against another value")
    func matches() {
        let password = "hunter2"
        #expect(Matches(password).isValid("hunter2"))
        #expect(!Matches(password).isValid("hunter3"))
        #expect(Matches(password, code: "password_confirmation")
            .validate("x").failures.map(\.code) == ["password_confirmation"])
    }

    @Test("OneOf / NotOneOf gate membership")
    func membership() {
        #expect(OneOf(["EUR", "USD"]).isValid("EUR"))
        #expect(!OneOf(["EUR", "USD"]).isValid("JPY"))
        #expect(NotOneOf(["admin", "root"]).isValid("kiefer"))
        #expect(!NotOneOf(["admin", "root"]).isValid("admin"))
    }

    @Test("Required checks presence, then delegates to nested rules")
    func required() {
        let optionalEmail = Required<String> {
            NotEmpty()
            Email()
        }
        #expect(optionalEmail.validate(nil).failures.map(\.code) == ["required"])
        #expect(optionalEmail.validate("bad").failures.map(\.code) == ["email"])
        #expect(optionalEmail.isValid("kiefer@padam.io"))
        #expect(Required<String>().isValid("anything"))   // presence only
    }

    @Test("Not inverts a rule with its own code")
    func not() {
        let noAdmin = Not(Contains("admin"), code: "no_admin", message: "nope")
        #expect(noAdmin.isValid("kiefer"))
        #expect(noAdmin.validate("xadminx").failures.map(\.code) == ["no_admin"])
    }

    @Test("generic messages resolve with their argument")
    func messages() {
        #expect(String(localized: Min(18).validate(5).failures.first!.message)
            == "Must be at least 18")
        #expect(String(localized: InRange(0...100).validate(200).failures.first!.message)
            == "Must be between 0 and 100")
    }
}
