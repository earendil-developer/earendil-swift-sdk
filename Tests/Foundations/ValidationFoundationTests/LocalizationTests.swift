import Foundation
import Testing
@testable import ValidationFoundation

/// Localization tests.
///
/// - Important: `swift test` (SwiftPM CLI) copies `Validation.xcstrings` into
///   the resource bundle **verbatim** — it does not compile it to a `.loctable`.
///   At runtime Foundation therefore can't find the catalog entry and falls back
///   to each resource's explicit `defaultValue` (the English copy + arguments) —
///   never the bare `code` key. These tests assert exactly that fallback.
///
///   Full catalog resolution — the French translations and plural selection —
///   is delivered by **Xcode/Tuist builds**, which compile the catalog via
///   `xcstringstool`. That path is exercised by the app target, not here.
@Suite("Localization")
struct LocalizationTests {

    /// Resolve a failure's message to a `String` using the current locale.
    private func resolved(_ failure: ValidationFailure?) -> String? {
        failure.map { String(localized: $0.message) }
    }

    @Test("built-in messages resolve to real copy, not a raw key")
    func messagesResolve() {
        let failure = ContainsDigit().validate("abc").failures.first
        #expect(resolved(failure) == "Must contain a digit")
    }

    @Test("interpolated messages substitute their argument")
    func interpolatedArgument() {
        let failure = MinLength(8).validate("abc").failures.first
        #expect(resolved(failure) == "Must be at least 8 characters")
    }

    @Test("length-range message carries both bounds")
    func rangeArguments() {
        let failure = LengthRange(3...20).validate("ab").failures.first
        #expect(resolved(failure) == "Must be between 3 and 20 characters")
    }

    @Test("code stays locale-independent and stable")
    func codeIsStable() {
        #expect(Email().validate("nope").failures.map(\.code) == ["email"])
    }
}
