import Testing
@testable import ValidationFoundation

@Suite("Composition & accumulation")
struct ValidationCompositionTests {

    /// The canonical use case: a password rule set.
    private let password = Validation<String> {
        NotEmpty()
        MinLength(8)
        ContainsUppercase()
        ContainsLowercase()
        ContainsDigit()
        ContainsSpecialCharacter()
    }

    @Test("a fully compliant password is valid")
    func passwordValid() {
        #expect(password.isValid("Abcdef1!"))
    }

    @Test("failures accumulate — every broken rule is reported, in order")
    func passwordAccumulates() {
        // "abc": too short, no uppercase, no digit, no special character.
        let failures = password.validate("abc").failures.map(\.code)
        #expect(failures == [
            "min_length",
            "contains_uppercase",
            "contains_digit",
            "contains_special_character"
        ])
    }

    @Test("ValidationResult.& folds valid into valid, concatenates otherwise")
    func resultCombination() {
        #expect((.valid & .valid) == ValidationResult.valid)
        let a = ValidationResult.invalid([ValidationFailure(code: "a", message: "a")])
        let b = ValidationResult.invalid([ValidationFailure(code: "b", message: "b")])
        #expect((a & b).failures.map(\.code) == ["a", "b"])
        #expect((.valid & a).failures.map(\.code) == ["a"])
    }

    @Test("Predicate wraps an arbitrary closure")
    func predicate() {
        let noAdmin = Predicate<String>(code: "no_admin", message: "reserved") {
            !$0.lowercased().contains("admin")
        }
        #expect(noAdmin.isValid("kiefer"))
        #expect(!noAdmin.isValid("adminUser"))
    }

    @Test("AnyOf passes when at least one branch passes, collapses on failure")
    func anyOf() {
        let contact = AnyOf<String>(code: "contact", message: "e-mail or phone") {
            Email()
            Regex(#"^\+[1-9]\d{6,14}$"#, code: "phone", message: "invalid phone")
        }
        #expect(contact.isValid("kiefer@padam.io"))
        #expect(contact.isValid("+33123456789"))
        let failures = contact.validate("nope").failures.map(\.code)
        #expect(failures == ["contact"])   // single summary failure, not both branches
    }

    @Test("builder supports conditional rules")
    func conditionalRules() {
        func make(requireSymbol: Bool) -> Validation<String> {
            Validation<String> {
                MinLength(4)
                if requireSymbol {
                    ContainsSpecialCharacter()
                }
            }
        }
        #expect(make(requireSymbol: false).isValid("abcd"))
        #expect(!make(requireSymbol: true).isValid("abcd"))
        #expect(make(requireSymbol: true).isValid("abc!"))
    }

    @Test("a Validation composes inside another builder")
    func nestedComposition() {
        let base = Validation<String> {
            NotEmpty()
            MinLength(3)
        }
        let username = Validation<String> {
            base
            NoWhitespace()
        }
        #expect(username.isValid("kiefer"))
        #expect(!username.isValid("ab"))          // fails base's MinLength
        #expect(!username.isValid("has space"))   // fails NoWhitespace
    }
}
