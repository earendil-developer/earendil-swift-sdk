import Foundation
import Testing
@testable import ValidationFoundation

@Suite("Collection / Bool / Date / String validators (Tier 2)")
struct TypedValidatorsTests {

    @Test("collection presence and count")
    func collections() {
        #expect(NotEmptyCollection<[Int]>().isValid([1]))
        #expect(!NotEmptyCollection<[Int]>().isValid([]))
        #expect(CountRange<[Int]>(1...3).isValid([1, 2]))
        #expect(CountRange<[Int]>(1...3).validate([1, 2, 3, 4]).failures.map(\.code) == ["count_range"])
    }

    @Test("Each applies a rule to every element and aggregates failures")
    func each() {
        let allValidEmails = Each<String> {
            NotEmpty()
            Email()
        }
        #expect(allValidEmails.isValid(["a@b.co", "c@d.co"]))
        // Two bad elements → two email failures.
        #expect(allValidEmails.validate(["a@b.co", "bad", "worse"]).failures.map(\.code)
            == ["email", "email"])
    }

    @Test("IsTrue gates a boolean")
    func isTrue() {
        #expect(IsTrue().isValid(true))
        #expect(IsTrue().validate(false).failures.map(\.code) == ["is_true"])
    }

    @Test("date past / future / age")
    func dates() {
        let past = Date(timeIntervalSinceNow: -1000)
        let future = Date(timeIntervalSinceNow: 1000)
        #expect(InPast().isValid(past))
        #expect(!InPast().isValid(future))
        #expect(InFuture().isValid(future))
        #expect(!InFuture().isValid(past))

        let twentyYearsAgo = Calendar.current.date(byAdding: .year, value: -20, to: .now)!
        let tenYearsAgo = Calendar.current.date(byAdding: .year, value: -10, to: .now)!
        #expect(MinimumAge(18).isValid(twentyYearsAgo))
        #expect(MinimumAge(18).validate(tenYearsAgo).failures.map(\.code) == ["minimum_age"])
    }

    @Test("affix and substring rules")
    func affixes() {
        #expect(HasPrefix("+").isValid("+33123"))
        #expect(!HasPrefix("+").isValid("33123"))
        #expect(HasSuffix(".png").isValid("logo.png"))
        #expect(!HasSuffix(".png").isValid("logo.jpg"))
        #expect(Contains("@").isValid("a@b"))
        #expect(!Contains("@").isValid("ab"))
    }

    @Test("IsURL accepts well-formed URLs, rejects the rest")
    func url() {
        #expect(IsURL().isValid("https://padam.io"))
        #expect(IsURL().isValid("https://sub.padam.io/path?q=1"))
        #expect(!IsURL().isValid("padam.io"))          // no scheme
        #expect(!IsURL().isValid("not a url"))
    }
}
