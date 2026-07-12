import Foundation

/// Inverts another rule: passes exactly when the wrapped rule fails.
///
/// Negation flips the meaning, so the wrapped rule's own failure no longer
/// describes the problem — you must supply the `code` and `message` for the
/// *positive* expectation:
///
/// ```swift
/// // Forbid the substring "admin":
/// Not(Contains("admin"), code: "no_admin", message: "Must not contain “admin”")
/// ```
public struct Not<Wrapped: Validator>: Validator {

    public typealias Value = Wrapped.Value

    private let rule: Wrapped
    private let code: String
    private let message: LocalizedStringResource

    /// - Parameters:
    ///   - rule: The rule to invert.
    ///   - code: The ``ValidationFailure/code`` reported when the wrapped rule
    ///     (unexpectedly) passes.
    ///   - message: The localized message describing the positive expectation.
    public init(_ rule: Wrapped, code: String, message: LocalizedStringResource) {
        self.rule = rule
        self.code = code
        self.message = message
    }

    public func validate(_ value: Wrapped.Value) -> ValidationResult {
        rule.isValid(value)
            ? .invalid([ValidationFailure(code: code, message: message)])
            : .valid
    }
}
