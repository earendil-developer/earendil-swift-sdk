import Foundation

/// Requires a string to match a regular expression **in its entirety**.
///
/// The pattern is stored as text and compiled on demand, which keeps the rule
/// `Sendable`. A pattern that fails to compile is treated as a failed match, so
/// a typo surfaces as a validation failure rather than a crash.
///
/// ```swift
/// Regex("^[a-z0-9_]+$", code: "slug", message: "Lowercase, digits and underscores only")
/// ```
public struct Regex: Validator {

    private let pattern: String
    private let code: String
    private let message: LocalizedStringResource

    /// - Parameters:
    ///   - pattern: The regular expression the whole string must match.
    ///   - code: The ``ValidationFailure/code`` reported on mismatch.
    ///   - message: The localized ``ValidationFailure/message`` reported on
    ///     mismatch — supply a resource pointing at your app bundle.
    public init(_ pattern: String, code: String, message: LocalizedStringResource) {
        self.pattern = pattern
        self.code = code
        self.message = message
    }

    public func validate(_ value: String) -> ValidationResult {
        let matches = (try? Swift.Regex(pattern)).map { value.wholeMatch(of: $0) != nil } ?? false
        return matches
            ? .valid
            : .invalid([ValidationFailure(code: code, message: message)])
    }
}
