import Testing
@testable import ValidationFoundation

@Suite("String validators")
struct StringValidatorsTests {

    @Test("MinLength counts grapheme clusters, not scalars")
    func minLength() {
        let rule = MinLength(3)
        #expect(rule.isValid("abc"))
        #expect(rule.isValid("👨‍👩‍👧xx"))   // one perceived char + two
        #expect(!rule.isValid("ab"))
        #expect(rule.validate("ab").failures.map(\.code) == ["min_length"])
    }

    @Test("MaxLength rejects overlong strings")
    func maxLength() {
        let rule = MaxLength(4)
        #expect(rule.isValid("four"))
        #expect(!rule.isValid("fives"))
        #expect(rule.validate("fives").failures.map(\.code) == ["max_length"])
    }

    @Test("LengthRange bounds inclusively")
    func lengthRange() {
        let rule = LengthRange(3...5)
        #expect(!rule.isValid("ab"))
        #expect(rule.isValid("abc"))
        #expect(rule.isValid("abcde"))
        #expect(!rule.isValid("abcdef"))
    }

    @Test("Character-class rules")
    func characterClasses() {
        #expect(ContainsUppercase().isValid("aBc"))
        #expect(!ContainsUppercase().isValid("abc"))
        #expect(ContainsLowercase().isValid("ABc"))
        #expect(!ContainsLowercase().isValid("ABC"))
        #expect(ContainsDigit().isValid("ab1"))
        #expect(!ContainsDigit().isValid("abc"))
        #expect(ContainsSpecialCharacter().isValid("ab!"))
        #expect(!ContainsSpecialCharacter().isValid("ab1"))   // digit isn't "special"
    }

    @Test("NotEmpty treats whitespace-only as empty")
    func notEmpty() {
        #expect(NotEmpty().isValid("x"))
        #expect(!NotEmpty().isValid(""))
        #expect(!NotEmpty().isValid("   \n\t"))
    }

    @Test("NoWhitespace forbids any whitespace")
    func noWhitespace() {
        #expect(NoWhitespace().isValid("no_spaces"))
        #expect(!NoWhitespace().isValid("has space"))
    }

    @Test("Regex matches the whole string and survives bad patterns")
    func regex() {
        let slug = Regex("^[a-z0-9_]+$", code: "slug", message: "invalid")
        #expect(slug.isValid("hello_42"))
        #expect(!slug.isValid("Hello"))          // uppercase not allowed
        #expect(!slug.isValid("ab cd"))          // partial match must fail

        let broken = Regex("[", code: "broken", message: "invalid")
        #expect(!broken.isValid("anything"))     // uncompilable → fails, no crash
    }

    @Test("Email accepts sane addresses, rejects common mistakes")
    func email() {
        let rule = Email()
        #expect(rule.isValid("kiefer@padam.io"))
        #expect(rule.isValid("a.b+tag@sub.example.co"))
        #expect(!rule.isValid("no-at-sign"))
        #expect(!rule.isValid("trailing@dot."))
        #expect(!rule.isValid("has space@x.com"))
    }
}
